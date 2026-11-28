# test/unit/test_sound_unit.rb - Sound API 単体テスト（ウィンドウ不要）
#
# 実行方法:
#   ruby -Ilib test/unit/test_sound_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - 定数（TYPE_MIDI/TYPE_WAV、WAVE_* の値。オリジナル DXRuby 互換）
#   - API 形状（doc/Sound.md のクラス／インスタンスメソッドと別名、
#     廃止済み拡張 volume=/loop= が存在しないこと）
#   - 引数バリデーション（オーディオ装置なしでも検証できるもの）
#   - 既定値・設定値の保持・取得、別名、再生・停止、同時再生
#   - load_from_memory（WAV/MIDI/不正入力）
#   - MIDI 実音再生（ロード成功・既定 loop_count=-1・再生/停止・重ね再生、
#     不正バイトは DXRubyError。合成には同梱 SoundFont を使用）
#   - dispose/disposed?（二重 dispose・dispose 後使用の例外）
#   - SoundEffect の disposed?・ロード失敗例外
# 再生音の聴覚確認は test/interactive/test_sound_interactive.rb（対話テスト、
# --auto で自動チェックのみ実行可）で行う。
# 詳細は doc/limitation.md §6 を参照。
#
# 注意: DXRubyGL の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。
# miniaudio の初期化に音声装置が必要なため、装置なし環境では
# オブジェクトを使うテストをスキップする（形状・引数系は実行する）。

require 'minitest/autorun'
require 'tmpdir'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_SOUND_LOADED = true
rescue LoadError
  DXRUBY_SOUND_LOADED = false
end

if DXRUBY_SOUND_LOADED
  begin
    DXRUBY_SOUND_AUDIO_OK = (DXRubyGL.audio_init != 0)
  rescue => _e
    DXRUBY_SOUND_AUDIO_OK = false
  end
  # 音声素材はリポジトリ直下の resources/（git 管理外）。無ければ該当テストはスキップ
  RESOURCES_DIR = File.expand_path(File.join(__dir__, '..', '..', 'resources'))
  SOUND_WAV_PATH = File.join(RESOURCES_DIR, 'maou_se_system49.wav')
  SOUND_OGG_PATH = File.join(RESOURCES_DIR, 'maou_game_battle21.ogg')
else
  DXRUBY_SOUND_AUDIO_OK = false
end

Minitest.after_run do
  if defined?(DXRubyGL)
    begin
      DXRubyGL.audio_shutdown
    rescue => _e
      # 終了時クリーンアップの失敗は無視
    end
  end
end

class TestSoundUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_SOUND_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  def teardown
    if DXRUBY_SOUND_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  def need_audio
    skip '音声装置が利用できません (miniaudio 初期化失敗)' unless DXRUBY_SOUND_AUDIO_OK
    skip "音声ファイルがありません (#{SOUND_WAV_PATH})" unless File.exist?(SOUND_WAV_PATH)
  end

  def need_audio_midi
    skip '音声装置が利用できません (miniaudio 初期化失敗)' unless DXRUBY_SOUND_AUDIO_OK
    skip "SoundFont がありません (#{Sound.soundfont_path})" unless File.exist?(Sound.soundfont_path)
  end

  # 最小の有効な SMF（format0・1トラック・96tpb・C4 を 0.5 秒）。
  # テスト用にインライン生成する（バイナリ fixture を持たないため）。
  def minimal_mid_bytes
    track = [0x00, 0xC0, 0x00,
             0x00, 0x90, 0x3C, 0x40,
             0x60, 0x80, 0x3C, 0x40,
             0x00, 0xFF, 0x2F, 0x00].pack('C*')
    "MThd\x00\x00\x00\x06\x00\x00\x00\x01\x00\x60".b +
      'MTrk'.b + [track.bytesize].pack('N') + track
  end

  # ----------------------------------------------------------
  # 定数（オリジナル DXRuby の ext/dxruby/sound.c と同値）
  # ----------------------------------------------------------

  def test_type_constants
    assert_equal 0, TYPE_MIDI
    assert_equal 1, TYPE_WAV
    assert_equal 0, DXRuby::TYPE_MIDI
    assert_equal 1, DXRuby::TYPE_WAV
  end

  def test_wave_constants_match_original_order
    # 原典は RECT=0, SIN=1, SAW=2, TRI=3（calcwave の case に対応）
    assert_equal 0, WAVE_RECT
    assert_equal 1, WAVE_SIN
    assert_equal 2, WAVE_SAW
    assert_equal 3, WAVE_TRI
  end

  # ----------------------------------------------------------
  # API 形状（doc/Sound.md）
  # ----------------------------------------------------------

  def test_class_methods_exist
    %i[new load_from_memory loadFromMemory].each do |m|
      assert_respond_to Sound, m, "Sound.#{m} が定義されていること"
    end
  end

  def test_instance_methods_exist
    %i[
      dispose disposed?
      play stop
      set_volume setVolume
      pan pan=
      frequency frequency=
      start start=
      loop_start loop_start= loopStart=
      loop_end loop_end= loopEnd=
      loop_count loop_count= loopCount=
    ].each do |m|
      assert_respond_to Sound.allocate, m, "Sound##{m} が定義されていること"
    end
  end

  def test_removed_extensions_do_not_exist
    # doc 厳密化で廃止（doc/limitation.md §6.6）
    refute_respond_to Sound.allocate, :volume=, 'Sound#volume= は廃止されていること'
    refute_respond_to Sound.allocate, :volume, 'Sound#volume は廃止されていること'
    refute_respond_to Sound.allocate, :loop=, 'Sound#loop= は廃止されていること'
  end

  def test_soundeffect_disposed_shape
    assert_respond_to SoundEffect.allocate, :disposed?, 'SoundEffect#disposed? が定義されていること'
    assert_respond_to SoundEffect.allocate, :dispose, 'SoundEffect#dispose が定義されていること'
  end

  # ----------------------------------------------------------
  # 引数バリデーション（オーディオ装置なしでも検証可能）
  # ----------------------------------------------------------

  def test_new_requires_string
    assert_raises(TypeError) { Sound.new(123) }
    assert_raises(TypeError) { Sound.new(nil) }
  end

  def test_load_from_memory_argument_validation
    assert_raises(TypeError) { Sound.load_from_memory(123, TYPE_WAV) }
    assert_raises(TypeError) { Sound.load_from_memory('data', 'wav') }
    assert_raises(ArgumentError) { Sound.load_from_memory('data', 99) }
    assert_raises(ArgumentError) { Sound.load_from_memory('data', -1) }
  end

  def test_fresh_native_object_is_disposed
    # Load 前のネイティブオブジェクトは disposed 扱い。
    # 全メソッドが DXRubyError になる（装置なしでも検証可能）。
    ptr = DXRubyGL.sound_new
    assert_equal 1, DXRubyGL.sound_is_disposed(ptr)
    obj = Sound.allocate
    obj.instance_variable_set(:@ptr, ptr)
    assert_equal true, obj.disposed?
    assert_raises(DXRuby::DXRubyError) { obj.play }
    assert_raises(DXRuby::DXRubyError) { obj.stop }
    assert_raises(DXRuby::DXRubyError) { obj.set_volume(100) }
    assert_raises(DXRuby::DXRubyError) { obj.pan }
    assert_raises(DXRuby::DXRubyError) { obj.pan = 0 }
    assert_raises(DXRuby::DXRubyError) { obj.frequency }
    assert_raises(DXRuby::DXRubyError) { obj.frequency = 44100 }
    assert_raises(DXRuby::DXRubyError) { obj.start = 0 }
    assert_raises(DXRuby::DXRubyError) { obj.loop_start = 0 }
    assert_raises(DXRuby::DXRubyError) { obj.loop_end = 0 }
    assert_raises(DXRuby::DXRubyError) { obj.loop_count = 1 }
    assert_raises(DXRuby::DXRubyError) { obj.dispose }
    # playing? は拡張。disposed 時は例外でなく false（装置なしでも検証可能）。
    assert_equal false, obj.playing?
  end

  # ----------------------------------------------------------
  # 以下は音声装置＋リソースが必要
  # ----------------------------------------------------------

  def test_new_defaults
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    assert_equal false, s.disposed?
    assert_equal 0, s.pan
    assert s.frequency > 0, '既定周波数は音源のサンプルレートであること'
    assert_equal 1, s.loop_count
    assert_equal 0, s.start
    assert_equal 0, s.loop_start
    assert_equal 0, s.loop_end
    s.dispose
  end

  def test_new_missing_file_raises
    need_audio
    assert_raises(DXRuby::DXRubyError) do
      Sound.new(File.join(RESOURCES_DIR, 'no_such_file_xyz.wav'))
    end
  end

  def test_new_mid_missing_file_raises
    need_audio
    assert_raises(DXRuby::DXRubyError) do
      Sound.new(File.join(RESOURCES_DIR, 'no_such_file_xyz.mid'))
    end
  end

  def test_set_volume_and_alias
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    assert_same s, s.set_volume(200)
    assert_same s, s.set_volume(200, 0)
    assert_same s, s.setVolume(100)
    # 0-255 に丸められる（ネイティブの保持値で確認）
    s.set_volume(300)
    assert_equal 255, DXRubyGL.sound_get_volume(s.ptr)
    s.set_volume(-5)
    assert_equal 0, DXRubyGL.sound_get_volume(s.ptr)
    assert_raises(TypeError) { s.set_volume('loud') }
    assert_raises(TypeError) { s.set_volume(100, 'fast') }
    s.dispose
  end

  def test_pan_roundtrip_and_clamp
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    s.pan = -5000
    assert_equal(-5000, s.pan)
    s.pan = 10000
    assert_equal 10000, s.pan
    s.pan = 20000
    assert_equal 10000, s.pan
    s.pan = -20000
    assert_equal(-10000, s.pan)
    assert_raises(TypeError) { s.pan = 0.5 }
    s.dispose
  end

  def test_frequency_roundtrip
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    s.frequency = 48000
    assert_equal 48000, s.frequency
    assert_raises(TypeError) { s.frequency = 44.1 }
    assert_raises(DXRuby::DXRubyError) { s.frequency = 0 }
    assert_raises(DXRuby::DXRubyError) { s.frequency = -44100 }
    s.dispose
  end

  def test_start_and_loop_points
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    s.start = 100
    assert_equal 100, s.start
    s.loop_start = 10
    assert_equal 10, s.loop_start
    s.loopStart = 20
    assert_equal 20, s.loop_start
    s.loop_end = 5000
    assert_equal 5000, s.loop_end
    s.loopEnd = 6000
    assert_equal 6000, s.loop_end
    assert_raises(TypeError) { s.start = 'x' }
    assert_raises(TypeError) { s.loop_start = 1.5 }
    assert_raises(TypeError) { s.loop_end = nil }
    s.dispose
  end

  def test_loop_count_and_alias
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    s.loop_count = -1
    assert_equal(-1, s.loop_count)
    s.loopCount = 1
    assert_equal 1, s.loop_count
    assert_raises(TypeError) { s.loop_count = 'many' }
    s.dispose
  end

  def test_play_stop_playing
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    assert_same s, s.play
    sleep 0.3
    assert_equal true, s.playing?
    assert_same s, s.stop
    sleep 0.2
    assert_equal false, s.playing?
    s.dispose
  end

  def test_polyphonic_play
    need_audio
    # 同時にいくつでも再生できる（doc/Sound.md）。重ねても例外にならず、
    # stop で全声が止まること。
    s = Sound.new(SOUND_WAV_PATH)
    s.play
    s.play
    s.play
    sleep 0.3
    assert_equal true, s.playing?
    s.stop
    sleep 0.2
    assert_equal false, s.playing?
    s.dispose
  end

  def test_load_from_memory_wav
    need_audio
    bytes = File.binread(SOUND_WAV_PATH)
    m = Sound.load_from_memory(bytes, TYPE_WAV)
    assert_equal false, m.disposed?
    assert_equal 1, m.loop_count
    m.play
    sleep 0.3
    assert_equal true, m.playing?
    m.stop
    m.dispose
    assert_equal true, m.disposed?
  end

  def test_load_from_memory_alias
    need_audio
    bytes = File.binread(SOUND_WAV_PATH)
    m = Sound.loadFromMemory(bytes, TYPE_WAV)
    assert_equal false, m.disposed?
    m.dispose
  end

  def test_load_from_memory_garbage_raises
    need_audio
    assert_raises(DXRuby::DXRubyError) do
      Sound.load_from_memory('this is not audio data', TYPE_WAV)
    end
  end

  def test_midi_audible_from_file
    need_audio_midi
    Dir.mktmpdir do |dir|
      mid = File.join(dir, 'song.mid')
      File.binwrite(mid, minimal_mid_bytes)
      s = Sound.new(mid)
      assert_equal false, s.disposed?
      assert_equal(-1, s.loop_count, 'MIDI の既定 loop_count は無限（-1）であること')
      # 実音合成：再生→発声中→停止の状態遷移
      s.play
      assert_equal true, s.playing?
      s.stop
      assert_equal false, s.playing?
      # 設定系は保持・取得できること
      s.set_volume(200)
      s.pan = 3000
      assert_equal 3000, s.pan
      s.frequency = 44100
      assert_equal 44100, s.frequency
      s.dispose
    end
  end

  def test_midi_audible_from_memory
    need_audio_midi
    s = Sound.load_from_memory(minimal_mid_bytes, TYPE_MIDI)
    assert_equal false, s.disposed?
    assert_equal(-1, s.loop_count)
    s.loop_count = 1
    s.play
    sleep 0.3
    assert_equal true, s.playing?
    s.stop
    s.dispose
  end

  def test_midi_from_memory_garbage_raises
    need_audio_midi
    # 本家 (DirectMusic) 同様、不正な MIDI バイトはロード失敗する
    assert_raises(DXRuby::DXRubyError) do
      Sound.load_from_memory('dummy-midi-bytes', TYPE_MIDI)
    end
  end

  # 再生中の MIDI にも frequency= が効くこと（wav と同じく再生の速さが変わる）。
  # 最小 SMF は音 0.5 秒＋余韻 2 秒。8 倍速にすれば 1 秒以内に鳴り終わる。
  def test_midi_frequency_change_applies_to_playing_voice
    need_audio_midi
    s = Sound.load_from_memory(minimal_mid_bytes, TYPE_MIDI)
    s.loop_count = 1
    base = s.frequency
    s.play
    sleep 1.0
    assert_equal true, s.playing?, '等速では 1 秒後もまだ鳴っている（約 2.5 秒の曲）'
    s.stop
    s.play
    s.frequency = base * 8
    assert_equal base * 8, s.frequency
    sleep 1.0
    assert_equal false, s.playing?, '再生中に 8 倍速にすると 1 秒以内に鳴り終わる'
    s.dispose
  end

  def test_midi_polyphonic_play
    need_audio_midi
    Dir.mktmpdir do |dir|
      mid = File.join(dir, 'song.mid')
      File.binwrite(mid, minimal_mid_bytes)
      s = Sound.new(mid)
      s.loop_count = 1
      s.play
      s.play
      s.play
      sleep 0.3
      assert_equal true, s.playing?
      s.stop
      sleep 0.2
      assert_equal false, s.playing?
      s.dispose
    end
  end

  def test_dispose_behavior
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    assert_same s, s.dispose
    assert_equal true, s.disposed?
    assert_raises(DXRuby::DXRubyError) { s.dispose }
    assert_raises(DXRuby::DXRubyError) { s.play }
    assert_raises(DXRuby::DXRubyError) { s.stop }
    assert_raises(DXRuby::DXRubyError) { s.set_volume(100) }
    assert_raises(DXRuby::DXRubyError) { s.pan }
    assert_raises(DXRuby::DXRubyError) { s.frequency = 44100 }
    assert_raises(DXRuby::DXRubyError) { s.loop_count }
    # playing? は disposed 時も例外でなく false
    assert_equal false, s.playing?
  end

  def test_soundeffect_load_and_dispose
    need_audio
    se = SoundEffect.new(SOUND_WAV_PATH)
    assert_equal false, se.disposed?
    assert_same se, se.dispose
    assert_equal true, se.disposed?
    assert_raises(DXRuby::DXRubyError) { se.dispose }
  end

  def test_soundeffect_missing_file_raises
    need_audio
    assert_raises(DXRuby::DXRubyError) do
      SoundEffect.new(File.join(RESOURCES_DIR, 'no_such_file_xyz.wav'))
    end
  end

  # ----------------------------------------------------------
  # dispose 後の操作（命令は送出、playing? は false 維持）
  # 生成ベースのため音声装置なしでも実行できる。
  # ----------------------------------------------------------

  def test_soundeffect_disposed_strictness
    se = SoundEffect.new(500) { [440, 255] }
    se.dispose
    assert_equal true, se.disposed?
    assert_raises(DXRuby::DXRubyError) { se.volume }
    assert_raises(DXRuby::DXRubyError) { se.volume = 100 }
    assert_raises(DXRuby::DXRubyError) { se.pan }
    assert_raises(DXRuby::DXRubyError) { se.pan = 0 }
    assert_raises(DXRuby::DXRubyError) { se.frequency }
    assert_raises(DXRuby::DXRubyError) { se.frequency = 44100 }
    assert_raises(DXRuby::DXRubyError) { se.play }
    assert_raises(DXRuby::DXRubyError) { se.dispose }
    err = assert_raises(DXRuby::DXRubyError) { se.to_a }
    assert_match(/disposed SoundEffect/, err.message)
    # playing? は disposed 時も例外でなく false
    assert_equal false, se.playing?
  end

  def test_sound_disposed_message
    need_audio
    s = Sound.new(SOUND_WAV_PATH)
    s.dispose
    err = assert_raises(DXRuby::DXRubyError) { s.play }
    assert_match(/disposed Sound/, err.message)
    assert_equal false, s.playing?
  end

  # ----------------------------------------------------------
  # SoundEffect 波形生成（doc/SoundEffect.md）
  # 生成・合成・保存・配列化はオーディオ装置なしでも検証可能。
  # ----------------------------------------------------------

  def test_soundeffect_generate_length_and_calls
    calls = 0
    se = SoundEffect.new(500) { calls += 1; [440, 255] }
    assert_equal false, se.disposed?
    assert_equal 22050, se.to_a.length
    # 原典スケジュール：0番目＋44100/1000=44毎 → ceil(22050/44)=502回
    assert_equal 502, calls
    se.dispose
  end

  def test_soundeffect_generate_rect_content
    se = SoundEffect.new(500) { [440, 255] }
    a = se.to_a
    assert a.all? { |v| v >= -1.0 && v <= 1.0 }, 'to_a は -1.0..1.0 の範囲であること'
    assert a.any? { |v| v > 0 }, '矩形波は正の値を含むこと'
    assert a.any? { |v| v < 0 }, '矩形波は負の値を含むこと'
    assert_in_delta 32640.0 / 32767, a.map(&:abs).max, 1e-9
    se.dispose
  end

  def test_soundeffect_generate_sin_peak
    se = SoundEffect.new(500, WAVE_SIN) { [440, 255] }
    assert_in_delta 32640.0 / 32767, se.to_a.map(&:abs).max, 0.02
    se.dispose
  end

  def test_soundeffect_add_mixes_and_returns_self
    se = SoundEffect.new(200, WAVE_RECT) { [440, 100] }
    base = se.to_a.map(&:abs).max
    assert_same se, se.add(WAVE_RECT) { [440, 100] }
    assert_in_delta base * 2, se.to_a.map(&:abs).max, 1e-9
    se.dispose
  end

  def test_soundeffect_add_default_is_rect
    a = SoundEffect.new(100, WAVE_SIN) { [440, 100] }
    b = SoundEffect.new(100, WAVE_SIN) { [440, 100] }
    a.add { [440, 100] }
    b.add(WAVE_RECT) { [440, 100] }
    assert_equal b.to_a, a.to_a
    a.dispose
    b.dispose
  end

  def test_soundeffect_duty_changes_waveform
    a = SoundEffect.new(100, WAVE_RECT) { [440, 200] }
    b = SoundEffect.new(100, WAVE_RECT) { [440, 200, 0.25] }
    refute_equal a.to_a, b.to_a
    a.dispose
    b.dispose
  end

  def test_soundeffect_save_and_reload_roundtrip
    se = SoundEffect.new(500) { [440, 255] }
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'se_test.wav')
      assert_same se, se.save(path)
      assert_equal 44 + 22050 * 2, File.size(path)
      assert_equal 'RIFF', File.binread(path, 4)
      r = SoundEffect.new(path)
      assert_equal se.to_a, r.to_a
      r.dispose
    end
    se.dispose
  end

  def test_soundeffect_generate_argument_validation
    assert_raises(ArgumentError) { SoundEffect.new }
    assert_raises(TypeError) { SoundEffect.new(1.5) { [440, 100] } }
    assert_raises(TypeError) { SoundEffect.new(100, 'sin') { [440, 100] } }
    assert_raises(TypeError) { SoundEffect.new(100, WAVE_SIN, 'hi') { [440, 100] } }
    assert_raises(DXRuby::DXRubyError) { SoundEffect.new(0) { [440, 100] } }
    assert_raises(DXRuby::DXRubyError) { SoundEffect.new(-10) { [440, 100] } }
    assert_raises(DXRuby::DXRubyError) { SoundEffect.new(100, WAVE_RECT, 0) { [440, 100] } }
    assert_raises(LocalJumpError) { SoundEffect.new(100) }
    live = SoundEffect.new(100) { [440, 100] }
    assert_raises(LocalJumpError) { live.add }
    assert_raises(LocalJumpError) { live.add(WAVE_SIN, 500) }
    live.dispose
    assert_raises(TypeError) { SoundEffect.new(10) { 123 } }
    assert_raises(TypeError) { SoundEffect.new(10) { nil } }
    se = SoundEffect.new(50) { [440, 100] }
    assert_raises(TypeError) { se.save(123) }
    assert_raises(TypeError) { se.add(WAVE_RECT, 100) { 'oops' } }
    se.dispose
    assert_raises(DXRuby::DXRubyError) { se.save('x.wav') }
    assert_raises(DXRuby::DXRubyError) { se.to_a }
    assert_raises(DXRuby::DXRubyError) { se.play }
    assert_raises(DXRuby::DXRubyError) { se.stop }
    assert_raises(DXRuby::DXRubyError) { se.add { [440, 100] } }
  end

  def test_soundeffect_play_stop_loop
    need_audio
    se = SoundEffect.new(500) { [440, 200] }
    assert_same se, se.play
    sleep 0.3
    assert_equal true, se.playing?
    assert_same se, se.stop
    sleep 0.2
    assert_equal false, se.playing?
    assert_same se, se.play(true)
    sleep 0.2
    assert_equal true, se.playing?
    se.stop
    se.dispose
  end

  def test_soundeffect_add_on_loaded_file
    need_audio
    a = SoundEffect.new(SOUND_WAV_PATH)
    b = SoundEffect.new(SOUND_WAV_PATH)
    before = a.to_a
    a.add(WAVE_SIN) { [880, 30] }
    refute_equal before, a.to_a
    a.dispose
    b.dispose
  end
end
