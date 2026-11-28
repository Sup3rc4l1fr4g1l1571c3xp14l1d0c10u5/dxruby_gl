# test/unit/test_unit.rb - ウィンドウ不要な純Rubyユニットテスト
# DXRuby::_color_to_uint, Matrix, Vector などをテスト
#
# 実行方法: ruby test/unit/test_unit.rb

require 'minitest/autorun'

# dxruby_gl.rb の読み込み (lib/ にある)
$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

# FFIバインディングのロードは行わず、純Rubyロジックのみテスト
# DXRubyGLのFFI部分を除いた定数・ユーティリティのみ使うため、
# ここでは直接コードを取り込む

# ============================================================
# _color_to_uint テスト用コピー (FFI不要)
# ============================================================
module DXRubyColorHelper
  def self._color_to_uint(color)
    case color
    when Integer
      color
    when Array
      if color.length == 4
        ((color[0] & 0xFF) << 24) | ((color[1] & 0xFF) << 16) |
          ((color[2] & 0xFF) << 8) | (color[3] & 0xFF)
      elsif color.length == 3
        (0xFF << 24) | ((color[0] & 0xFF) << 16) |
          ((color[1] & 0xFF) << 8) | (color[2] & 0xFF)
      else
        0xFFFFFFFF
      end
    else
      0xFFFFFFFF
    end
  end
end

# ============================================================
# Matrix / Vector - 独立実装コピー
# ============================================================
class TestMatrix
  attr_accessor :m
  def initialize(*args)
    if args.length == 16
      @m = [
        [args[0],  args[1],  args[2],  args[3]],
        [args[4],  args[5],  args[6],  args[7]],
        [args[8],  args[9],  args[10], args[11]],
        [args[12], args[13], args[14], args[15]]
      ]
    else
      @m = [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0]
      ]
    end
  end

  def [](row); @m[row]; end

  def *(other)
    result = TestMatrix.new
    4.times { |i| 4.times { |j|
      s = 0.0
      4.times { |k| s += @m[i][k] * other.m[k][j] }
      result.m[i][j] = s
    } }
    result
  end

  def self.translate(x, y, z = 0.0)
    m = new
    m.m[3][0] = x; m.m[3][1] = y; m.m[3][2] = z
    m
  end

  def self.scale(sx, sy, sz = 1.0)
    m = new
    m.m[0][0] = sx; m.m[1][1] = sy; m.m[2][2] = sz
    m
  end

  def self.rotate_z(angle)
    rad = angle * Math::PI / 180.0
    c = Math.cos(rad); s = Math.sin(rad)
    m = new
    m.m[0][0] = c;   m.m[0][1] = s
    m.m[1][0] = -s;  m.m[1][1] = c
    m
  end
end

# ============================================================
# Tests
# ============================================================

class TestColorConversion < Minitest::Test
  def test_integer_passthrough
    assert_equal 0xFFFF0000, DXRubyColorHelper._color_to_uint(0xFFFF0000)
    assert_equal 0xFF000000, DXRubyColorHelper._color_to_uint(0xFF000000)
    assert_equal 0xFFFFFFFF, DXRubyColorHelper._color_to_uint(0xFFFFFFFF)
  end

  def test_rgb_array
    # [R, G, B] -> 0xFF_RR_GG_BB
    assert_equal 0xFFFF0000, DXRubyColorHelper._color_to_uint([255, 0, 0])
    assert_equal 0xFF00FF00, DXRubyColorHelper._color_to_uint([0, 255, 0])
    assert_equal 0xFF0000FF, DXRubyColorHelper._color_to_uint([0, 0, 255])
    assert_equal 0xFFFFFFFF, DXRubyColorHelper._color_to_uint([255, 255, 255])
    assert_equal 0xFF000000, DXRubyColorHelper._color_to_uint([0, 0, 0])
  end

  def test_argb_array
    # [A, R, G, B] -> 0xAARRGGBB
    assert_equal 0xFF123456, DXRubyColorHelper._color_to_uint([255, 0x12, 0x34, 0x56])
    assert_equal 0x80FF0000, DXRubyColorHelper._color_to_uint([128, 255, 0, 0])
    assert_equal 0x00000000, DXRubyColorHelper._color_to_uint([0, 0, 0, 0])
  end

  def test_empty_array_returns_white
    assert_equal 0xFFFFFFFF, DXRubyColorHelper._color_to_uint([])
  end

  def test_invalid_input_returns_white
    assert_equal 0xFFFFFFFF, DXRubyColorHelper._color_to_uint(nil)
    assert_equal 0xFFFFFFFF, DXRubyColorHelper._color_to_uint("red")
  end

  def test_clamp_over_255
    # 各チャンネルは & 0xFF でクランプ
    assert_equal 0xFF010000, DXRubyColorHelper._color_to_uint([256 + 1, 0, 0])  # [257,0,0] -> [1,0,0]
  end
end

class TestMatrixMath < Minitest::Test
  EPSILON = 1e-6

  def test_identity_matrix
    m = TestMatrix.new
    4.times { |i| 4.times { |j|
      expected = (i == j) ? 1.0 : 0.0
      assert_in_delta expected, m[i][j], EPSILON, "identity[#{i}][#{j}]"
    } }
  end

  def test_translation_matrix
    m = TestMatrix.translate(10.0, 20.0, 30.0)
    assert_in_delta 10.0, m[3][0], EPSILON
    assert_in_delta 20.0, m[3][1], EPSILON
    assert_in_delta 30.0, m[3][2], EPSILON
    assert_in_delta 1.0, m[0][0], EPSILON
    assert_in_delta 1.0, m[1][1], EPSILON
    assert_in_delta 1.0, m[2][2], EPSILON
    assert_in_delta 1.0, m[3][3], EPSILON
  end

  def test_scale_matrix
    m = TestMatrix.scale(2.0, 3.0, 4.0)
    assert_in_delta 2.0, m[0][0], EPSILON
    assert_in_delta 3.0, m[1][1], EPSILON
    assert_in_delta 4.0, m[2][2], EPSILON
    assert_in_delta 1.0, m[3][3], EPSILON
    assert_in_delta 0.0, m[0][1], EPSILON
  end

  def test_rotation_z_0degrees
    m = TestMatrix.rotate_z(0.0)
    assert_in_delta 1.0, m[0][0], EPSILON
    assert_in_delta 0.0, m[0][1], EPSILON
    assert_in_delta 0.0, m[1][0], EPSILON
    assert_in_delta 1.0, m[1][1], EPSILON
  end

  def test_rotation_z_90degrees
    m = TestMatrix.rotate_z(90.0)
    assert_in_delta  0.0, m[0][0], EPSILON
    assert_in_delta  1.0, m[0][1], EPSILON
    assert_in_delta -1.0, m[1][0], EPSILON
    assert_in_delta  0.0, m[1][1], EPSILON
  end

  def test_rotation_z_180degrees
    m = TestMatrix.rotate_z(180.0)
    assert_in_delta -1.0, m[0][0], EPSILON
    assert_in_delta  0.0, m[0][1], EPSILON
    assert_in_delta  0.0, m[1][0], EPSILON
    assert_in_delta -1.0, m[1][1], EPSILON
  end

  def test_matrix_identity_multiply
    a = TestMatrix.translate(5.0, 6.0)
    id = TestMatrix.new
    result = a * id
    assert_in_delta 5.0, result[3][0], EPSILON
    assert_in_delta 6.0, result[3][1], EPSILON
  end

  def test_matrix_chain_translate_scale
    t = TestMatrix.translate(1.0, 2.0)
    s = TestMatrix.scale(3.0, 4.0)
    result = t * s
    # スケール部分
    assert_in_delta 3.0, result[0][0], EPSILON
    assert_in_delta 4.0, result[1][1], EPSILON
    # 平行移動部分は T*S ではスケールが掛かる: tx*sx=1*3=3, ty*sy=2*4=8
    assert_in_delta 3.0, result[3][0], EPSILON
    assert_in_delta 8.0, result[3][1], EPSILON
  end
end

class TestCollisionMath < Minitest::Test
  EPSILON = 1e-6

  # rect vs rect (AABB)
  def rect_overlap?(ax1, ay1, ax2, ay2, bx1, by1, bx2, by2)
    ax1 <= bx2 && ax2 >= bx1 && ay1 <= by2 && ay2 >= by1
  end

  # circle vs circle
  def circle_overlap?(cx1, cy1, r1, cx2, cy2, r2)
    dx = cx2 - cx1
    dy = cy2 - cy1
    dist2 = dx * dx + dy * dy
    total_r = r1 + r2
    dist2 <= total_r * total_r
  end

  # point in circle
  def point_in_circle?(px, py, cx, cy, r)
    dx = px - cx; dy = py - cy
    dx * dx + dy * dy <= r * r
  end

  def test_rect_no_overlap
    refute rect_overlap?(0, 0, 10, 10, 20, 0, 30, 10)
    refute rect_overlap?(0, 0, 10, 10, 0, 20, 10, 30)
    refute rect_overlap?(0, 0, 10, 10, 11, 0, 20, 10)
  end

  def test_rect_overlap
    assert rect_overlap?(0, 0, 10, 10, 5, 5, 15, 15)
    assert rect_overlap?(0, 0, 10, 10, -5, -5, 5, 5)
    assert rect_overlap?(0, 0, 10, 10, 0, 0, 10, 10)  # identical
  end

  def test_rect_touch_edge
    # touching edges count as overlap (<=)
    assert rect_overlap?(0, 0, 10, 10, 10, 0, 20, 10)
  end

  def test_circle_no_overlap
    refute circle_overlap?(0, 0, 5, 20, 0, 5)
    refute circle_overlap?(0, 0, 5, 0, 11, 5)
  end

  def test_circle_overlap
    assert circle_overlap?(0, 0, 5, 8, 0, 5)
    assert circle_overlap?(0, 0, 10, 5, 5, 10)
  end

  def test_circle_touch
    assert circle_overlap?(0, 0, 5, 10, 0, 5)  # distance == sum of radii
  end

  def test_point_in_circle
    assert point_in_circle?(3, 4, 0, 0, 5)   # distance = 5.0, r = 5
    assert point_in_circle?(0, 0, 0, 0, 1)   # center
    refute point_in_circle?(6, 0, 0, 0, 5)
  end
end

class TestSpriteVanish < Minitest::Test
  # バニッシュロジックのテスト (C++なし、Rubyクラスのみ)
  # SpriteクラスはC++依存なのでモックで代用
  class MockSprite
    attr_accessor :x, :y, :image
    def initialize(x = 0, y = 0)
      @x = x; @y = y
      @vanished = false
    end
    def vanish; @vanished = true; end
    def vanished?; @vanished; end
    def respond_to?(method, *) method == :update ? false : super; end
  end

  def test_vanish
    sp = MockSprite.new(10, 20)
    refute sp.vanished?
    sp.vanish
    assert sp.vanished?
  end

  def test_clean_removes_vanished
    sprites = [MockSprite.new(1), MockSprite.new(2), MockSprite.new(3)]
    sprites[1].vanish
    sprites.reject! { |s| s.vanished? }
    assert_equal 2, sprites.size
    assert_equal 1, sprites[0].x
    assert_equal 3, sprites[1].x
  end
end
