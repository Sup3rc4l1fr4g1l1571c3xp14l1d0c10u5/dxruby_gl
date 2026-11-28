# test/unit/test_image_unit.rb - Image API 単体テスト（ウィンドウ不要）
#
# 実行方法:
#   ruby -Ilib test/unit/test_image_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - API 形状（クラス／インスタンスメソッド・別名の存在、[] の arity）
#   - 純 Ruby ヘルパー（_color_to_uint, _uint_to_argb_array）
#   - perlin 系（FFI のみ使用、GL コンテキスト不要）
# ピクセル操作・描画・保存等の GL が必要な検証は
# test/interactive/test_image_interactive.rb（対話テスト）で確認する。
# 詳細は doc/limitation.md §3.2 を参照。
#
# 注意: DXRubyGL の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_IMAGE_LOADED = true
rescue LoadError
  DXRUBY_IMAGE_LOADED = false
end

class TestImageUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_IMAGE_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  # ----------------------------------------------------------
  # クラスメソッドの存在
  # ----------------------------------------------------------

  def test_class_methods_exist
    %i[
      load load_tiles load_to_array loadToArray loadTiles
      create_from_array createFromArray
      load_from_file_in_memory loadFromFileInMemory
      load_from_memory loadFromMemory
      perlin_noise octave_perlin_noise custom_perlin_noise perlin_seed
    ].each do |m|
      assert_respond_to Image, m, "Image.#{m} が定義されていること"
    end
  end

  # ----------------------------------------------------------
  # インスタンスメソッドの存在（doc/Image.md 対応＋別名）
  # ----------------------------------------------------------

  def test_instance_methods_exist
    %i[
      dispose delayed_dispose disposed?
      width height
      box boxFill box_fill
      fill clear line
      triangle triangleFill triangle_fill
      circle circleFill circle_fill
      compare copy_rect copyRect draw
      draw_font drawFont draw_font_ex drawFontEx
      save slice flush set_color_key setColorKey
      slice_tiles slice_to_array sliceToArray sliceTiles
      change_hls changeHLS
      effect_image_font effectImageFont
      dup clone
    ].each do |m|
      assert_respond_to DXRuby::Image.allocate, m, "Image##{m} が定義されていること"
    end
  end

  def test_bracket_arity_is_doc_compatible
    # doc/Image.md では image[x, y] の 2 引数。旧 RowProxy の 1 引数形式は廃止。
    assert_equal 2, Image.instance_method(:[]).arity
    assert_equal 3, Image.instance_method(:[]=).arity
  end

  # ----------------------------------------------------------
  # 純 Ruby ヘルパー: _color_to_uint
  # ----------------------------------------------------------

  def test_color_to_uint_integer_passthrough
    assert_equal 0xFFFF0000, DXRuby._color_to_uint(0xFFFF0000)
    assert_equal 0x00000000, DXRuby._color_to_uint(0x00000000)
  end

  def test_color_to_uint_rgb_array
    # [R, G, B] -> alpha = 255
    assert_equal 0xFFFF0000, DXRuby._color_to_uint([255, 0, 0])
    assert_equal 0xFF00FF00, DXRuby._color_to_uint([0, 255, 0])
  end

  def test_color_to_uint_argb_array
    # [A, R, G, B]
    assert_equal 0x80FF0000, DXRuby._color_to_uint([128, 255, 0, 0])
    assert_equal 0x00000000, DXRuby._color_to_uint([0, 0, 0, 0])
  end

  # ----------------------------------------------------------
  # 純 Ruby ヘルパー: _uint_to_argb_array
  # ----------------------------------------------------------

  def test_uint_to_argb_array
    assert_equal [255, 255, 0, 0], DXRuby::Image._uint_to_argb_array(0xFFFF0000)
    assert_equal [0, 0, 0, 0], DXRuby::Image._uint_to_argb_array(0x00000000)
    assert_equal [128, 1, 2, 3], DXRuby::Image._uint_to_argb_array(0x80010203)
  end

  def test_argb_roundtrip
    [0xFFFF0000, 0x80010203, 0x00000000, 0xFFFFFFFF].each do |uint|
      a, r, g, b = DXRuby::Image._uint_to_argb_array(uint)
      assert_equal uint, DXRuby._color_to_uint([a, r, g, b])
    end
  end

  # ----------------------------------------------------------
  # perlin 系（FFI のみ、GL コンテキスト不要）
  # ----------------------------------------------------------

  def test_perlin_noise_range
    v = Image.perlin_noise(0.5, 0.5, 0.5)
    assert_operator v, :>=, 0.0
    assert_operator v, :<=, 1.0
  end

  def test_octave_perlin_noise_range
    v = Image.octave_perlin_noise(0.5, 0.5, 0.5, 2, 0.5)
    assert_operator v, :>=, 0.0
    assert_operator v, :<=, 1.0
  end

  def test_custom_perlin_noise_range
    v = Image.custom_perlin_noise(0.5, 0.5, 0.5, [[1.0, 1.0], [2.0, 0.5]])
    assert_operator v, :>=, 0.0
    assert_operator v, :<=, 1.0
  end

  def test_perlin_seed_deterministic
    Image.perlin_seed(42)
    a = Image.perlin_noise(0.1, 0.2, 0.3)
    Image.perlin_seed(42)
    b = Image.perlin_noise(0.1, 0.2, 0.3)
    assert_equal a, b
  end

  def test_perlin_seed_returns_nil
    assert_nil Image.perlin_seed(1)
  end
end
