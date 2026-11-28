# test/unit/test_string_encoding_unit.rb - FFI文字列のUTF-8正規化テスト（ウィンドウ不要）
#
# 目的: 文字列エンコーディングの扱い（UTF-8 への統一）の回帰テスト。
#   - DXRuby._to_utf8 の変換規則
#   - テキスト・フォント名・キャプション・ダイアログ・ファイルパスを受け取る
#     全 API が、Shift_JIS (Windows-31J) 等の文字列を UTF-8 にして FFI に渡すこと
#     (ネイティブ呼び出しはスタブに差し替えて引数を検証する)
#   - 日本語パス (Windows-31J 文字列で指定) での実ファイル入出力
#     (Font.install / Sound / SoundEffect。Image は test_lazy_unit.rb)
#
# 実行方法: ruby -Ilib test/unit/test_string_encoding_unit.rb (rake test に自動収録)

require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_ENC_LOADED = true
rescue LoadError
  DXRUBY_ENC_LOADED = false
end

module EncodingTestHelper
  SJIS = Encoding::Windows_31J
  JA = "日本語テキスト"            # UTF-8 (ソースエンコーディング)
  JA_SJIS = JA.encode(SJIS)

  def assert_utf8_text(expected_utf8, actual)
    assert_kind_of String, actual
    assert_includes [Encoding::UTF_8, Encoding::US_ASCII], actual.encoding,
      "FFI に渡す文字列は UTF-8 (実際: #{actual.encoding})"
    assert_equal expected_utf8.b, actual.b, 'バイト列が UTF-8 表現であること'
  end
end

class TestToUtf8Unit < Minitest::Test
  include EncodingTestHelper

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_ENC_LOADED
  end

  def test_utf8_and_ascii_are_returned_as_is
    s = +"abc日本"
    assert_same s, DXRuby._to_utf8(s)
    a = "abc".encode(Encoding::US_ASCII)
    assert_same a, DXRuby._to_utf8(a)
  end

  def test_legacy_japanese_encodings_are_transcoded
    [SJIS, Encoding::Shift_JIS, Encoding::EUC_JP, Encoding::UTF_16LE].each do |enc|
      src = JA.encode(enc)
      out = DXRuby._to_utf8(src)
      assert_utf8_text JA, out
      assert_equal enc, src.encoding, '元の文字列は変更しない'
    end
  end

  def test_binary_is_taken_as_utf8_bytes
    bin = JA.b
    out = DXRuby._to_utf8(bin)
    assert_equal Encoding::UTF_8, out.encoding
    assert_equal JA, out
    assert_equal Encoding::ASCII_8BIT, bin.encoding, '元の文字列は変更しない'
  end

  def test_non_string_is_converted_with_to_s
    assert_equal "abc", DXRuby._to_utf8(:abc)
    assert_equal "12", DXRuby._to_utf8(12)
  end

  def test_unconvertible_bytes_raise
    bad = "\x81".dup.force_encoding(SJIS) # 2バイト文字の途中で終わる
    assert_raises(EncodingError) { DXRuby._to_utf8(bad) }
  end
end

# ----------------------------------------------------------
# API -> FFI 経路 (スタブで引数を記録)
# ----------------------------------------------------------

class TestFfiStringRoutingUnit < Minitest::Test
  include EncodingTestHelper

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_ENC_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    @calls = Hash.new { |h, k| h[k] = [] }
    @originals = []
    calls = @calls
    stub(DXRuby::Window, :_ensure_initialized) { nil }
    # スタブの FFI が返す偽アドレス (0xF000 など) を GC 解放の対象にしない。
    # ファイナライザが残ると、テスト後の GC で解放予約が積まれ、それが処理された
    # 時点で偽アドレスを delete してプロセスが落ちる。
    stub(DXRuby::NativeLifetime, :track) { |obj, _free_fn| obj }
    stub(DXRubyGL, :image_is_disposed) { |_p| 0 }
    stub(DXRubyGL, :rendertarget_is_disposed) { |_p| 0 }
    stub(DXRubyGL, :font_is_disposed) { |_p| 0 }
    %i[
      draw_font draw_font_ex rendertarget_draw_font rendertarget_draw_font_ex
      image_draw_font window_set_caption window_load_icon window_screenshot_ex
      font_load_ex font_install image_save
      sound_load sound_set_soundfont soundeffect_load soundeffect_save
      font_get_width_utf8 font_get_info
    ].each do |fn|
      stub(DXRubyGL, fn) { |*args| calls[fn] << args; 1 }
    end
    %i[window_open_filename window_save_filename window_folder_dialog].each do |fn|
      stub(DXRubyGL, fn) { |*args| calls[fn] << args; 0 } # キャンセル扱い
    end
    stub(DXRubyGL, :image_load) { |*args| calls[:image_load] << args; FFI::Pointer.new(0xF400) }
    stub(DXRubyGL, :font_new) { FFI::Pointer.new(0xF000) }
    stub(DXRubyGL, :font_get_name) { |_p, buf, _n| buf.put_string(0, "stub"); 4 }
    stub(DXRubyGL, :image_create) { |_w, _h| FFI::Pointer.new(0xF100) }
    stub(DXRubyGL, :image_fill) { |*| nil }
    stub(DXRubyGL, :audio_init) { 1 }
    stub(DXRubyGL, :sound_new) { FFI::Pointer.new(0xF200) }
    stub(DXRubyGL, :soundeffect_new) { FFI::Pointer.new(0xF300) }
    stub(DXRubyGL, :soundeffect_is_disposed) { |_p| 0 }
    @font = fake(DXRuby::Font, 0xA100)
    @img = fake(DXRuby::Image, 0xA200)
    @rt = fake(DXRuby::RenderTarget, 0xA300)
  end

  def teardown
    (@originals || []).reverse_each { |obj, name, orig| obj.define_singleton_method(name, orig) }
    return unless DXRUBY_ENC_LOADED
    DXRuby::NativeLifetime.instance_variable_get(:@queue).clear # スタブ所有者の解放予約を捨てる
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  # --- スタブ所有オブジェクトの後始末 ---

  def test_stub_owned_objects_leave_no_release_requests
    queue = DXRuby::NativeLifetime.instance_variable_get(:@queue)
    queue.clear
    Fiber.new do
      30.times do
        DXRuby::Image.new("/tmp/x.png")
        DXRuby::Font.new(16)
      end
    end.resume
    3.times { GC.start(full_mark: true, immediate_sweep: true) }
    assert_equal 0, DXRuby::NativeLifetime.pending_count,
      '偽アドレスの解放予約が積まれないこと'
  end

  # --- text ---

  def test_window_draw_font_text_is_utf8
    DXRuby::Window.draw_font(0, 0, JA_SJIS, @font)
    assert_utf8_text JA, @calls[:draw_font][0][3]
    DXRuby::Window.draw_font_ex(0, 0, "#{JA}\n行".encode(SJIS), @font)
    assert_utf8_text "#{JA}行", @calls[:draw_font_ex][0][3]
  end

  def test_rendertarget_draw_font_text_is_utf8
    @rt.draw_font(0, 0, JA_SJIS, @font)
    assert_utf8_text JA, @calls[:rendertarget_draw_font][0][4]
    @rt.draw_font_ex(0, 0, JA_SJIS, @font)
    assert_utf8_text JA, @calls[:rendertarget_draw_font_ex][0][4]
  end

  def test_image_draw_font_text_is_utf8
    @img.draw_font(0, 0, JA_SJIS, @font)
    assert_utf8_text JA, @calls[:image_draw_font][0][4]
  end

  def test_font_measure_text_is_utf8
    @font.get_width(JA_SJIS)
    assert_utf8_text JA, @calls[:font_get_width_utf8][0][1]
    @font.info(JA_SJIS) rescue nil
    assert_utf8_text JA, @calls[:font_get_info][0][1]
  end

  # --- names / captions / dialogs ---

  def test_font_name_is_utf8
    name = "ＭＳ ゴシック"
    DXRuby::Font.new(16, name.encode(SJIS))
    assert_utf8_text name, @calls[:font_load_ex][0][1]
    DXRuby::Font.new(name.encode(SJIS), 16) # 旧形式
    assert_utf8_text name, @calls[:font_load_ex][1][1]
  end

  def test_window_caption_is_utf8_on_set_and_on_create
    DXRuby::Window.class_variable_set(:@@initialized, true)
    saved = DXRuby::Window.class_variable_get(:@@pending_caption)
    DXRuby::Window.caption = JA_SJIS
    assert_utf8_text JA, @calls[:window_set_caption][0][0]
  ensure
    DXRuby::Window.class_variable_set(:@@initialized, false)
    DXRuby::Window.class_variable_set(:@@pending_caption, saved) if saved
  end

  def test_apply_pending_settings_caption_is_utf8
    src = File.read(File.join(__dir__, '..', '..', 'lib', 'dxruby_gl', 'window.rb'))
    body = src[/def self\._apply_pending_settings!.*?\n    end\n/m]
    assert_match(/window_set_caption\(DXRuby\._to_utf8\(@@pending_caption\)\)/, body)
  end

  def test_dialog_strings_are_utf8
    DXRuby::Window.open_filename([["画像".encode(SJIS), "*.png;*.画".encode(SJIS)]], "開く".encode(SJIS))
    spec, title = @calls[:window_open_filename][0]
    assert_utf8_text "png,画", spec
    assert_utf8_text "開く", title
    DXRuby::Window.save_filename(nil, "保存".encode(SJIS))
    assert_utf8_text "保存", @calls[:window_save_filename][0][1]
    DXRuby::Window.folder_dialog("フォルダ".encode(SJIS), "/tmp/日本".encode(SJIS))
    t, d = @calls[:window_folder_dialog][0]
    assert_utf8_text "フォルダ", t
    assert_utf8_text "/tmp/日本", d
  end

  # --- file paths ---

  def test_file_paths_are_utf8
    path = "/tmp/日本語/画像.png"
    DXRuby::Image.new(path.encode(SJIS))
    DXRuby::Image.new(nil, nil, path.encode(SJIS))
    assert_utf8_text path, @calls[:image_load][0][0]
    assert_utf8_text path, @calls[:image_load][1][0]
    stub(DXRubyGL, :image_is_disposed) { |_p| 0 }
    @img.save(path.encode(SJIS))
    assert_utf8_text path, @calls[:image_save][0][1]
    DXRuby::Window.load_icon(path.encode(SJIS))
    assert_utf8_text path, @calls[:window_load_icon][0][0]
    DXRuby::Window.get_screen_shot(path.encode(SJIS))
    assert_utf8_text path, @calls[:window_screenshot_ex][0][0]
    installed = DXRuby::Font.class_variable_get(:@@installed).dup
    begin
      DXRuby::Font.install("/tmp/日本語/フォント.ttf".encode(SJIS))
      assert_utf8_text "/tmp/日本語/フォント.ttf", @calls[:font_install][0][0]
    ensure
      DXRuby::Font.class_variable_set(:@@installed, installed)
    end
  end

  def test_sound_paths_are_utf8
    path = "/tmp/日本語/音.wav"
    DXRuby::Sound.new(path.encode(SJIS))
    assert_utf8_text path, @calls[:sound_load][0][1]
    se = DXRuby::SoundEffect.new(path.encode(SJIS))
    assert_utf8_text path, @calls[:soundeffect_load][0][1]
    se.save(path.encode(SJIS))
    assert_utf8_text path, @calls[:soundeffect_save][0][1]
    saved = DXRuby::Sound.class_variable_get(:@@soundfont_path)
    begin
      DXRuby::Sound.soundfont_path = "/tmp/日本語/bank.sf2".encode(SJIS)
      DXRuby::Sound._ensure_soundfont!
      assert_utf8_text "/tmp/日本語/bank.sf2", @calls[:sound_set_soundfont].last[0]
    ensure
      DXRuby::Sound.class_variable_set(:@@soundfont_path, saved)
    end
  end

  private

  def stub(obj, name, &blk)
    @originals << [obj, name, obj.method(name)]
    obj.define_singleton_method(name, &blk)
  end

  def fake(klass, addr)
    o = klass.allocate
    o.instance_variable_set(:@ptr, FFI::Pointer.new(addr))
    o
  end
end

# ----------------------------------------------------------
# 日本語パスでの実ファイル入出力 (ウィンドウ不要の API)
# ----------------------------------------------------------

class TestJapanesePathIoUnit < Minitest::Test
  include EncodingTestHelper

  RESOURCES = File.expand_path(File.join(__dir__, '..', '..', 'resources'))
  WAV = File.join(RESOURCES, 'maou_se_system49.wav')
  MID = File.join(RESOURCES, 'maou_game_boss08.mid')

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_ENC_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    @dir = File.join(Dir.mktmpdir('dxgl'), '日本語フォルダ')
    FileUtils.mkdir_p(@dir)
  end

  def teardown
    FileUtils.rm_rf(File.dirname(@dir)) if @dir
  end

  def ja_path(name)
    File.join(@dir, name).encode(SJIS)
  end

  def test_font_install_from_japanese_path
    src = ['/System/Library/Fonts/Supplemental/Arial.ttf', 'C:/Windows/Fonts/arial.ttf',
           '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'].find { |f| File.exist?(f) }
    skip 'コピー元のフォントファイルがありません' unless src
    name = "実フォント_#{Process.pid}_#{rand(1 << 30)}.ttf"
    FileUtils.cp(src, File.join(@dir, name))
    # 変換前は SJIS バイト列のパスを開けず "Font install error" になっていた
    added = DXRuby::Font.install(ja_path(name))
    assert_equal [name], added.map { |s| s.encode(Encoding::UTF_8) }
  end

  def test_sound_effect_save_and_load_japanese_path
    audio_ok = (DXRubyGL.audio_init != 0 rescue false)
    skip '音声装置が利用できません' unless audio_ok
    se = DXRuby::SoundEffect.new(50, DXRubyGL::WAVE_SIN) { [440, 100] }
    se.save(ja_path('効果音.wav'))
    assert File.exist?(File.join(@dir, '効果音.wav')), 'UTF-8 名でファイルが作られること'
    loaded = DXRuby::SoundEffect.new(ja_path('効果音.wav'))
    assert_operator loaded.to_a.length, :>, 0
    [se, loaded].each(&:dispose)
  end

  def test_sound_load_wav_and_midi_from_japanese_path
    audio_ok = (DXRubyGL.audio_init != 0 rescue false)
    skip '音声装置が利用できません' unless audio_ok
    skip "音声素材がありません (#{RESOURCES})" unless File.exist?(WAV) && File.exist?(MID)
    skip "SoundFont がありません" unless File.exist?(DXRuby::Sound.soundfont_path)
    FileUtils.cp(WAV, File.join(@dir, '効果音.wav'))
    FileUtils.cp(MID, File.join(@dir, '曲.mid'))
    wav = DXRuby::Sound.new(ja_path('効果音.wav'))
    midi = DXRuby::Sound.new(ja_path('曲.mid')) # SoundFont 読込 + MIDI 読込 (ReadFileUtf8 経路)
    refute wav.disposed?
    refute midi.disposed?
    [wav, midi].each(&:dispose)
    assert_raises(DXRuby::DXRubyError) { DXRuby::Sound.new(ja_path('存在しない.mid')) }
  end
end
