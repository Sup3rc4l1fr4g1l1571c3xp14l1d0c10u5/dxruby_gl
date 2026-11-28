# test/unit/test_circle_unit.rb - Circle描画API形状テスト（ウィンドウ不要）
#
# 目的: 円の描画（Renderer::DrawCircle / DrawCircleFill）の回帰テスト。
#   GLピクセル結果は test/interactive で目視検証する前提とし、
#   ここでは window-less で検証可能な以下を固定する:
#   - FFIバインディングの存在 (ABIドリフト検出)
#   - Ruby facade のメソッド形状 (arity/引数) が変わっていないこと
#
# 実行方法: ruby -Ilib test/unit/test_circle_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_CIRCLE_LOADED = true
rescue LoadError
  DXRUBY_CIRCLE_LOADED = false
end

class TestCircleUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_CIRCLE_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  def teardown
    if DXRUBY_CIRCLE_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  def test_ffi_circle_bindings_exist
    %i[
      draw_circle draw_circle_fill
      image_draw_circle image_draw_circle_fill
      rendertarget_draw_circle rendertarget_draw_circle_fill
    ].each do |fn|
      assert_respond_to DXRubyGL, fn, "DXRubyGL.#{fn} がattachされていること"
    end
  end

  def test_window_circle_shape
    assert_equal(-5, DXRuby::Window.method(:draw_circle).arity)
    assert_equal(-5, DXRuby::Window.method(:draw_circle_fill).arity)
    assert_equal(5, DXRuby::Window.method(:draw_circle).parameters.length)
    assert_equal(5, DXRuby::Window.method(:draw_circle_fill).parameters.length)
  end

  def test_rendertarget_circle_shape
    assert_equal(-5, DXRuby::RenderTarget.instance_method(:draw_circle).arity)
    assert_equal(-5, DXRuby::RenderTarget.instance_method(:draw_circle_fill).arity)
  end

  def test_image_circle_shape
    assert_equal(4, DXRuby::Image.instance_method(:circle).arity)
    assert_equal(4, DXRuby::Image.instance_method(:circle_fill).arity)
  end

  def test_circle_aliases_exist
    assert_respond_to DXRuby::Window, :drawCircle
    assert_respond_to DXRuby::Window, :drawCircleFill
    assert_respond_to DXRuby::RenderTarget.allocate, :drawCircle
    assert_respond_to DXRuby::RenderTarget.allocate, :drawCircleFill
  end
end
