# test/unit/test_blit_unit.rb - Blit API形状 + クリッピング契約テスト（ウィンドウ不要）
#
# 目的: 矩形転送（Image_CopyRect / Image_DrawImageRect）の回帰テスト。
#   GLピクセル結果は test/interactive で目視検証する前提とし、
#   ここでは window-less で検証可能な以下を固定する:
#   - FFIバインディングの存在 (ABIドリフト検出)
#   - Ruby facade のメソッド形状
#   - C++ ClipBlitArgs と同一式のリファレンス実装によるクリッピング契約
#     (image.cpp の ClipBlitArgs と一対一に対応。ピクセル等価は interactive に委ねる)
#
# 実行方法: ruby -Ilib test/unit/test_blit_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_BLIT_LOADED = true
rescue LoadError
  DXRUBY_BLIT_LOADED = false
end

# C++ ClipBlitArgs のリファレンス実装 (image.cpp と同一式)
module BlitContract
  def self.clip(dx, dy, sx, sy, w, h, dst_w, dst_h, src_w, src_h)
    return nil if w <= 0 || h <= 0
    x, y, x1, y1, width, height = dx, dy, sx, sy, w, h
    if x < 0 then x1 -= x; width += x; x = 0 end
    if y < 0 then y1 -= y; height += y; y = 0 end
    if x1 < 0 then x -= x1; width += x1; x1 = 0 end
    if y1 < 0 then y -= y1; height += y1; y1 = 0 end
    width -= (x + width - dst_w) if x + width > dst_w
    height -= (y + height - dst_h) if y + height > dst_h
    width -= (x1 + width - src_w) if x1 + width > src_w
    height -= (y1 + height - src_h) if y1 + height > src_h
    return nil if x >= dst_w || y >= dst_h || x1 >= src_w || y1 >= src_h
    return nil if width <= 0 || height <= 0
    { x: x, y: y, x1: x1, y1: y1, width: width, height: height }
  end
end

class TestBlitUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_BLIT_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  def teardown
    if DXRUBY_BLIT_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  def test_ffi_blit_bindings_exist
    %i[image_copy_rect image_draw_image_rect image_draw_image].each do |fn|
      assert_respond_to DXRubyGL, fn, "DXRubyGL.#{fn} がattachされていること"
    end
  end

  def test_image_blit_shape
    # copy_rect(x, y, image, x1=0, y1=0, width=nil, height=nil): req*3 + opt*4 => -4
    assert_equal(-4, DXRuby::Image.instance_method(:copy_rect).arity)
    assert_equal(-4, DXRuby::Image.instance_method(:draw).arity)
  end

  def test_clip_identity
    c = BlitContract.clip(0, 0, 0, 0, 10, 10, 100, 100, 100, 100)
    assert_equal({ x: 0, y: 0, x1: 0, y1: 0, width: 10, height: 10 }, c)
  end

  def test_clip_negative_dst_offset
    c = BlitContract.clip(-5, -3, 0, 0, 10, 10, 100, 100, 100, 100)
    assert_equal({ x: 0, y: 0, x1: 5, y1: 3, width: 5, height: 7 }, c)
  end

  def test_clip_negative_src_offset
    c = BlitContract.clip(0, 0, -4, -2, 10, 10, 100, 100, 100, 100)
    assert_equal({ x: 4, y: 2, x1: 0, y1: 0, width: 6, height: 8 }, c)
  end

  def test_clip_dst_overflow
    c = BlitContract.clip(95, 95, 0, 0, 10, 10, 100, 100, 100, 100)
    assert_equal({ x: 95, y: 95, x1: 0, y1: 0, width: 5, height: 5 }, c)
  end

  def test_clip_src_overflow
    c = BlitContract.clip(0, 0, 95, 95, 10, 10, 100, 100, 100, 100)
    assert_equal({ x: 0, y: 0, x1: 95, y1: 95, width: 5, height: 5 }, c)
  end

  def test_clip_fully_outside_returns_nil
    assert_nil BlitContract.clip(200, 0, 0, 0, 10, 10, 100, 100, 100, 100)
    assert_nil BlitContract.clip(0, 0, 200, 0, 10, 10, 100, 100, 100, 100)
    assert_nil BlitContract.clip(0, 0, 0, 0, 0, 10, 100, 100, 100, 100)
    assert_nil BlitContract.clip(0, 0, 0, 0, 10, 0, 100, 100, 100, 100)
  end
end
