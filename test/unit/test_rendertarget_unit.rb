# test/unit/test_rendertarget_unit.rb - RenderTarget API 単体テスト（ウィンドウ不要）
#
# 実行方法:
#   ruby -Ilib test/unit/test_rendertarget_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - API 形状（doc/RenderTarget.md のインスタンスメソッド・別名の存在）
#   - 引数形状（initialize/new の bgcolor 既定値、draw_font の doc 厳密形）
#   - 純 Ruby ヘルパー（_blend_to_int）
#   - Shader API 形状（GL 不要の範囲のみ）
# GL が必要な生成・描画・ピクセル検証は
# test/interactive/test_rendertarget_interactive.rb（対話テスト、--auto で自動実行可）で行う。
# 詳細は doc/limitation.md §8 を参照。
#
# 注意: DXRubyGL の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_RENDERTARGET_LOADED = true
rescue LoadError
  DXRUBY_RENDERTARGET_LOADED = false
end

class TestRenderTargetUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_RENDERTARGET_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  def teardown
    if DXRUBY_RENDERTARGET_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  # ----------------------------------------------------------
  # インスタンスメソッドの存在（doc/RenderTarget.md 対応＋別名）
  # ----------------------------------------------------------

  def test_instance_methods_exist
    %i[
      dispose disposed?
      draw draw_scale draw_rot draw_alpha draw_add draw_sub draw_shader
      draw_ex draw_font draw_font_ex draw_morph draw_tile
      draw_pixel draw_line draw_box draw_box_fill
      draw_circle draw_circle_fill
      update width height
      bgcolor bgcolor=
      min_filter min_filter= mag_filter mag_filter=
      to_image toImage
      discard decide resize
      ox ox= oy oy=
    ].each do |m|
      assert_respond_to DXRuby::RenderTarget.allocate, m, "RenderTarget##{m} が定義されていること"
    end
  end

  def test_camelcase_and_legacy_aliases_exist
    %i[
      drawPixel drawLine drawBox drawBoxFill drawCircle drawCircleFill
      drawAlpha drawAdd drawSub drawShader drawScale drawRot drawEx
      drawFont drawFontEx drawText drawTextEx drawMorph
      drawTile drawTiles draw_tiles
      minFilter magFilter
    ].each do |m|
      assert_respond_to DXRuby::RenderTarget.allocate, m, "RenderTarget##{m} が定義されていること"
    end
  end

  # ----------------------------------------------------------
  # 引数形状
  # ----------------------------------------------------------

  def test_initialize_accepts_bgcolor_default
    # (width, height, bgcolor=[0,0,0,0]) のため -3
    assert_equal(-3, DXRuby::RenderTarget.instance_method(:initialize).arity)
  end

  def test_draw_font_is_doc_strict_form
    # doc: draw_font(x, y, string, font, option={}) の 5 引数
    params = DXRuby::RenderTarget.instance_method(:draw_font).parameters
    assert_equal 5, params.length
    assert_equal [:req, :req, :req, :req, :opt], params.map(&:first)
  end

  def test_draw_font_ex_takes_option_hash
    params = DXRuby::RenderTarget.instance_method(:draw_font_ex).parameters
    assert_equal 5, params.length
  end

  def test_draw_ex_takes_option_hash
    params = DXRuby::RenderTarget.instance_method(:draw_ex).parameters
    assert_equal 4, params.length
  end

  def test_draw_scale_parameter_shape
    # (x, y, image, scale_x, scale_y, center_x=nil, center_y=nil, z=0)
    params = DXRuby::RenderTarget.instance_method(:draw_scale).parameters
    assert_equal 8, params.length
  end

  def test_draw_rot_parameter_shape
    # (x, y, image, angle, center_x=nil, center_y=nil, z=0)
    params = DXRuby::RenderTarget.instance_method(:draw_rot).parameters
    assert_equal 7, params.length
  end

  def test_draw_tile_parameter_shape
    # (base_x, base_y, map, image_array, start_x, start_y, size_x, size_y, z=0)
    params = DXRuby::RenderTarget.instance_method(:draw_tile).parameters
    assert_equal 9, params.length
  end

  def test_draw_morph_parameter_shape
    # (x1..y4, image, option={})
    params = DXRuby::RenderTarget.instance_method(:draw_morph).parameters
    assert_equal 10, params.length
  end

  # ----------------------------------------------------------
  # 内部ヘルパー: blend 変換
  # ----------------------------------------------------------

  def test_blend_to_int_symbols
    rt = DXRuby::RenderTarget
    assert_equal 0, rt._blend_to_int(nil)
    assert_equal 0, rt._blend_to_int(:alpha)
    assert_equal 1, rt._blend_to_int(:none)
    assert_equal 4, rt._blend_to_int(:add)
    assert_equal 5, rt._blend_to_int(:add2)
    assert_equal 6, rt._blend_to_int(:sub)
    assert_equal 7, rt._blend_to_int(:sub2)
  end

  def test_blend_to_int_passthrough_and_unknown
    rt = DXRuby::RenderTarget
    assert_equal 4, rt._blend_to_int(4)
    assert_equal 0, rt._blend_to_int(:unknown_symbol)
    assert_equal 4, rt._blend_to_int('add')
    assert_equal 0, rt._blend_to_int('unknown')
  end

  # ----------------------------------------------------------
  # Shader API 形状（GL 不要の範囲のみ。GL 描画は interactive で検証）
  # ----------------------------------------------------------

  def test_shader_shape
    assert defined?(DXRuby::Shader), 'DXRuby::Shader が定義されていること'
    assert defined?(DXRuby::Shader::Core), 'DXRuby::Shader::Core が定義されていること'
    assert_respond_to DXRuby::Shader.allocate, :technique
    assert_respond_to DXRuby::Shader.allocate, :technique=
    assert_respond_to DXRuby::Shader::Core.allocate, :dispose
    assert_respond_to DXRuby::Shader::Core.allocate, :disposed?
    assert_respond_to DXRuby::Shader::Core.allocate, :param
  end

  def test_shader_new_arg_errors_need_no_gl
    assert_raises(ArgumentError) { DXRuby::Shader.new }
    assert_raises(TypeError) { DXRuby::Shader.new('not-a-core') }
    assert_raises(TypeError) { DXRuby::Shader::Core.new(123) }
    assert_raises(TypeError) { DXRuby::Shader::Core.new('src', 123) }
  end
end
