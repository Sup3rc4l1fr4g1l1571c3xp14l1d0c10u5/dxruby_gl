# test/unit/test_process_exit_unit.rb - プロセス終了と診断出力のテスト（ウィンドウ不要）
#
# 目的:
#   1. 音声を初期化したまま（audio_shutdown を呼ばずに）終了するプロセスが
#      止まらずに終わること。修正前は音声エンジンの static デストラクタが
#      終了時に ma_engine_uninit を呼び、Windows では既に終了させられた
#      音声スレッドを待ち続けてプロセスが終了しなかった
#      （Window を作らずに Sound / SoundEffect だけを使った場合、
#      および test_string_encoding_unit 実行後に発生）。
#   2. ネイティブの診断メッセージ（パスを含む）が、リダイレクトした
#      標準エラーには UTF-8 のまま出ること（Windows のコンソールでは
#      UTF-16 で書くため文字化けしない。コンソール表示は手動で確認する）。
#
# 方法: 子プロセスの ruby を起動し、制限時間内に終了するか・標準エラーの
#   内容を確かめる。終了しない場合は子プロセスを強制終了して失敗にする。
#   注意: 1 の固まり方は Windows 固有のため、macOS / Linux では修正前でも通る。
#
# 実行方法: ruby -Ilib test/unit/test_process_exit_unit.rb (rake test に自動収録)

require 'minitest/autorun'
require 'rbconfig'
require 'tmpdir'
require 'fileutils'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_EXIT_LOADED = true
rescue LoadError
  DXRUBY_EXIT_LOADED = false
end

class TestProcessExitUnit < Minitest::Test
  LIB = File.expand_path(File.join(__dir__, '..', '..', 'lib'))
  RESOURCES = File.expand_path(File.join(__dir__, '..', '..', 'resources'))
  WAV = File.join(RESOURCES, 'maou_se_system49.wav')
  TIMEOUT = 30

  PRELUDE = <<~RUBY
    require 'dxruby'
    unless DXRubyGL.audio_init != 0
      puts 'NO_AUDIO'
      exit! 0
    end
  RUBY

  PROBE_ONLY_PRELUDE = "require 'dxruby'\n"

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_EXIT_LOADED
    @tmp = Dir.mktmpdir('dxgl_exit')
  end

  def teardown
    FileUtils.rm_rf(@tmp) if @tmp
  end

  # --- 1. 音声を初期化したままの終了 ---

  def test_exit_after_audio_init_without_shutdown
    assert_exits_cleanly('')
  end

  def test_exit_after_sound_play_without_window
    skip "音声素材がありません (#{WAV})" unless File.exist?(WAV)
    assert_exits_cleanly(<<~RUBY)
      s = Sound.new(#{WAV.dump})
      s.play
      sleep 0.2
    RUBY
  end

  def test_exit_after_sound_effect_play_without_window
    assert_exits_cleanly(<<~RUBY)
      SoundEffect.new(100, WAVE_SIN) { [440, 100] }.play
      sleep 0.2
    RUBY
  end

  # --- 1b. 終了時に音声を明示的に止めること ---
  # 止めずに終了すると Windows では終了処理が固まる／異常終了する
  # （rake test:all で status 空の "Command failed" が 2/4 回発生）。
  # minitest はテストを at_exit で実行するため、require 時に登録した
  # at_exit（dxruby_gl.rb）はテストより先に走ってしまう。音声の初期化時に
  # 登録するフックが、テスト後（＝最後）に audio_shutdown を呼ぶこと。

  SHUTDOWN_PROBE = <<~RUBY
    orig = DXRubyGL.method(:audio_shutdown)
    DXRubyGL.define_singleton_method(:audio_shutdown) do
      $stdout.puts 'AUDIO_SHUTDOWN'
      $stdout.flush
      orig.call
    end
  RUBY

  def test_audio_shutdown_runs_after_init_inside_at_exit
    skip '音声装置が利用できません' unless audio_available?
    # minitest と同じ形: require より前に登録した at_exit の中で音声を初期化する
    out, err, status = run_child(SHUTDOWN_PROBE, init: false, pre: <<~RUBY)
      at_exit do
        DXRubyGL.audio_init
        puts 'INIT_IN_AT_EXIT'
      end
    RUBY
    assert status&.success?, "child failed: #{err}"
    lines = out.lines.map(&:chomp)
    assert_equal 'AUDIO_SHUTDOWN', lines.last, "init 後に shutdown されること: #{lines.inspect}"
    assert_operator lines.index('INIT_IN_AT_EXIT'), :<, lines.rindex('AUDIO_SHUTDOWN')
  end

  def test_audio_shutdown_rearmed_after_reinit
    skip '音声装置が利用できません' unless audio_available?
    # test_sound_unit と同じ形: 読込時に初期化し、テスト中に再初期化する
    out, err, status = run_child(SHUTDOWN_PROBE + "DXRubyGL.audio_init\n", init: false, pre: <<~RUBY)
      at_exit do
        DXRubyGL.audio_init
        puts 'REINIT'
      end
    RUBY
    assert status&.success?, "child failed: #{err}"
    lines = out.lines.map(&:chomp)
    assert_equal 'AUDIO_SHUTDOWN', lines.last, "再初期化後も shutdown されること: #{lines.inspect}"
    assert_operator lines.index('REINIT'), :<, lines.rindex('AUDIO_SHUTDOWN')
  end

  # --- 2. 診断出力のエンコーディング ---

  def test_native_path_message_is_utf8_when_redirected
    out, err, status = run_child(<<~RUBY)
      begin
        Sound.new(File.join(#{@tmp.dump}, '日本語フォルダ', '存在しない.mid'))
      rescue DXRuby::DXRubyError
      end
    RUBY
    skip '音声装置が利用できません' if out.include?('NO_AUDIO')
    assert status&.success?, "child failed: #{err}"
    err = err.dup.force_encoding(Encoding::UTF_8)
    assert err.valid_encoding?, "stderr is not valid UTF-8: #{err.b.inspect}"
    assert_includes err, '日本語フォルダ/存在しない.mid' # File.join は Windows でも '/'
  end

  # --- 音声エンジン停止後の Sound / SoundEffect ---
  # audio_shutdown はエンジンを破棄する。再生中のボイスが破棄済みエンジンに
  # 繋がったまま残ると、その後の stop / dispose / playing? が解放済みメモリを
  # 触る。停止時にボイスを先に片付け、以後の操作が安全であること。

  def test_sound_effect_is_safe_after_audio_shutdown
    out, err, status = run_child(<<~RUBY)
      se = SoundEffect.new(500, WAVE_SIN) { [440, 100] }
      se.play(true)
      sleep 0.1
      puts "before=\#{se.playing?}"
      DXRubyGL.audio_shutdown
      puts "after=\#{se.playing?}"
      se.stop
      se.volume = 0.5
      se.play            # エンジン無し: 何もしない
      puts "noengine=\#{se.playing?}"
      DXRubyGL.audio_init
      se.play(true)      # 新しいエンジンでボイスを作り直す
      sleep 0.1
      puts "reinit=\#{se.playing?}"
      se.dispose
      puts 'DONE'
    RUBY
    skip '音声装置が利用できません' if out.include?('NO_AUDIO')
    refute_nil status, "child did not exit within #{TIMEOUT}s. stderr: #{err}"
    assert status.success?, "child exited with #{status.inspect}. stderr: #{err}"
    assert_equal %w[before=true after=false noengine=false reinit=true DONE], out.lines.map(&:chomp)
  end

  def test_sound_is_safe_after_audio_shutdown
    skip "音声素材がありません (#{WAV})" unless File.exist?(WAV)
    out, err, status = run_child(<<~RUBY)
      s = Sound.new(#{WAV.dump})
      s.loop_count = -1
      s.play
      s.play
      sleep 0.1
      puts "before=\#{s.playing?}"
      DXRubyGL.audio_shutdown
      puts "after=\#{s.playing?}"
      s.set_volume(100, 50)
      s.pan = 100
      s.stop
      DXRubyGL.audio_init
      s.play
      sleep 0.1
      puts "reinit=\#{s.playing?}"
      s.dispose
      puts 'DONE'
    RUBY
    skip '音声装置が利用できません' if out.include?('NO_AUDIO')
    refute_nil status, "child did not exit within #{TIMEOUT}s. stderr: #{err}"
    assert status.success?, "child exited with #{status.inspect}. stderr: #{err}"
    assert_equal %w[before=true after=false reinit=true DONE], out.lines.map(&:chomp)
  end

  private

  def assert_exits_cleanly(body)
    out, err, status = run_child(body + "\nputs 'DONE'\n")
    skip '音声装置が利用できません' if out.include?('NO_AUDIO')
    refute_nil status, "child did not exit within #{TIMEOUT}s (hang at exit). stderr: #{err}"
    assert status.success?, "child exited with #{status.inspect}. stderr: #{err}"
    assert_includes out, 'DONE'
  end

  # 子プロセスを起動し [stdout, stderr, status or nil(タイムアウト)] を返す
  # 音声装置が使えるか（別プロセスで1回だけ確認）
  def audio_available?
    return self.class.instance_variable_get(:@audio_ok) if self.class.instance_variable_defined?(:@audio_ok)
    ok = system(RbConfig.ruby, '-I', LIB, '-e', "require 'dxruby'; exit!(DXRubyGL.audio_init != 0 ? 0 : 3)",
                out: File::NULL, err: File::NULL)
    self.class.instance_variable_set(:@audio_ok, ok)
  end

  # init: false は音声の初期化を本文に任せる。pre は require 'dxruby' より
  # 前に置く（minitest/autorun が dxruby より先に at_exit を登録するのと同じ順序）
  def run_child(body, init: true, pre: '')
    script = File.join(@tmp, "child_#{rand(1 << 30)}.rb")
    prelude = init ? PRELUDE : PROBE_ONLY_PRELUDE
    File.write(script, "# frozen_string_literal: false\n" + pre + prelude + body, encoding: 'UTF-8')
    out_path = "#{script}.out"
    err_path = "#{script}.err"
    pid = Process.spawn(RbConfig.ruby, '-I', LIB, script, out: out_path, err: err_path)
    status = nil
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + TIMEOUT
    while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
      _, status = Process.waitpid2(pid, Process::WNOHANG)
      break if status
      sleep 0.1
    end
    unless status
      begin
        Process.kill(:KILL, pid)
        Process.wait(pid)
      rescue StandardError
      end
    end
    [File.binread(out_path), File.binread(err_path), status]
  end
end
