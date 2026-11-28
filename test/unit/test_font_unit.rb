# test/unit/test_font_unit.rb - Font API 単体テスト（ウィンドウ不要）
#
# 実行方法:
#   ruby -Ilib test/unit/test_font_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - API 形状（クラス／インスタンスメソッド・別名、FontInfo の存在）
#   - DXRubyError クラスの定義
#   - ウィンドウ生成前に検出できる引数エラー（個数違い）
#   - Font.install の引数バリデーション（GL コンテキスト不要）
# Font の生成・メトリクス・描画など GL が必要な検証は
# test/interactive/test_font_interactive.rb（対話テスト、--auto で自動実行可）で行う。
# 詳細は doc/limitation.md §4.11 を参照。
#
# 注意: DXRubyGL の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_FONT_LOADED = true
rescue LoadError
  DXRUBY_FONT_LOADED = false
end

class TestFontUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_FONT_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  def teardown
    # 本ファイルのテストでウィンドウが生成されていないこと
    if DXRUBY_FONT_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  # ----------------------------------------------------------
  # エラークラス
  # ----------------------------------------------------------

  def test_dxruby_error_defined
    assert defined?(DXRuby::DXRubyError), 'DXRuby::DXRubyError が定義されていること'
    assert DXRuby::DXRubyError.ancestors.include?(RuntimeError),
           'DXRubyError は RuntimeError の子孫であること'
  end

  # ----------------------------------------------------------
  # クラスメソッドの存在（doc/Font.md）
  # ----------------------------------------------------------

  def test_class_methods_exist
    %i[
      new install default default=
    ].each do |m|
      assert_respond_to Font, m, "Font.#{m} が定義されていること"
    end
  end

  # ----------------------------------------------------------
  # インスタンスメソッドの存在（doc/Font.md 対応＋別名）
  # ----------------------------------------------------------

  def test_instance_methods_exist
    %i[
      dispose disposed?
      get_width getWidth
      size fontname name italic weight auto_fitting info
    ].each do |m|
      assert_respond_to DXRuby::Font.allocate, m, "Font##{m} が定義されていること"
    end
  end

  # ----------------------------------------------------------
  # FontInfo 構造体
  # ----------------------------------------------------------

  def test_font_info_struct
    assert defined?(DXRuby::Font::FontInfo), 'Font::FontInfo が定義されていること'
    expected = %i[
      gm_blackbox_x gm_blackbox_y gm_cellinc_x
      gmpt_glyphorigin_x gmpt_glyphorigin_y
      tm_ascent tm_descent
    ]
    assert_equal expected, DXRuby::Font::FontInfo.members
  end

  # ----------------------------------------------------------
  # 引数個数エラー（ウィンドウ生成前に検出されること）
  # ----------------------------------------------------------

  def test_new_arity
    assert_raises(ArgumentError) { Font.new }
    assert_raises(ArgumentError) { Font.new(24, 'Arial', {}, :extra) }
  end

  # ----------------------------------------------------------
  # Font.install のバリデーション（GL コンテキスト不要）
  # ----------------------------------------------------------

  def test_install_type_error
    assert_raises(TypeError) { Font.install(nil) }
    assert_raises(TypeError) { Font.install(123) }
  end

  def test_install_missing_file
    assert_raises(DXRuby::DXRubyError) do
      Font.install('C:/no_such_font_xyz_12345.ttf')
    end
  end

  def test_install_valid_file_if_available
    path = 'C:/Windows/Fonts/arial.ttf'
    skip 'arial.ttf が存在しない環境ではスキップ' unless File.exist?(path)
    ret = Font.install(path)
    assert_instance_of Array, ret
    # 初回はベース名、重複時は空配列のいずれか
    assert(ret == ['arial.ttf'] || ret == [],
           "install の戻り値は ['arial.ttf'] or [] であること (got #{ret.inspect})")
  end

  def test_install_ttc_if_available
    path = 'C:/Windows/Fonts/YuGothM.ttc'
    skip 'YuGothM.ttc が存在しない環境ではスキップ' unless File.exist?(path)
    ret = Font.install(path)
    assert_instance_of Array, ret
    # 初回はベース名、重複時は空配列のいずれか
    assert(ret == ['YuGothM.ttc'] || ret == [],
           "install の戻り値は ['YuGothM.ttc'] or [] であること (got #{ret.inspect})")
    assert_equal [], Font.install(path), '重複インストールは [] を返すこと'
  end

  def test_install_garbage_file
    require 'tmpdir'
    tmp = File.join(Dir.tmpdir, "dxruby_gl_not_a_font_#{Process.pid}.ttf")
    File.binwrite(tmp, "this is not a font file\x00\x01\x02")
    begin
      assert_raises(DXRuby::DXRubyError) { Font.install(tmp) }
    ensure
      File.delete(tmp) if File.exist?(tmp)
    end
  end

  def test_default_load_ignores_installed_fonts
    skip 'msgothic.ttc が存在しない環境ではスキップ' unless File.exist?('C:/Windows/Fonts/msgothic.ttc')
    skip 'arial.ttf が存在しない環境ではスキップ' unless File.exist?('C:/Windows/Fonts/arial.ttf')
    # FFI 直呼び（ウィンドウ生成なし）。install 済みでも既定は MS PGothic のまま。
    Font.install('C:/Windows/Fonts/arial.ttf')
    ptr = DXRubyGL.font_new
    assert(!ptr.nil? && !ptr.null?, 'font_new が成功すること')
    begin
      assert_equal 1, DXRubyGL.font_load_ex(ptr, '', 24, 0, 400, 0),
                     '既定ロードは成功すること'
      buf = FFI::MemoryPointer.new(:char, 1024)
      DXRubyGL.font_get_name(ptr, buf, 1024)
      assert_equal 'MS PGothic', buf.get_string(0).force_encoding(Encoding::UTF_8),
                     'install 後も既定は MS PGothic であること (DXRuby 互換)'
    ensure
      DXRubyGL.font_dispose(ptr)
    end
    ptr2 = DXRubyGL.font_new
    begin
      assert_equal 2, DXRubyGL.font_load_ex(ptr2, '__no_such_font_xyz__', 24, 0, 400, 0),
                      '未知名はフォールバックすること'
      buf2 = FFI::MemoryPointer.new(:char, 1024)
      DXRubyGL.font_get_name(ptr2, buf2, 1024)
      assert_equal 'MS PGothic', buf2.get_string(0).force_encoding(Encoding::UTF_8),
                     '未知名のフォールバック先は install 済みではなく既定であること'
    ensure
      DXRubyGL.font_dispose(ptr2)
    end
  end
end
