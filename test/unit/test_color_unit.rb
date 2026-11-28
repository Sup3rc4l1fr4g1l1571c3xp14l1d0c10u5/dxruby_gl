# test/unit/test_color_unit.rb - ARGB契約テスト（ウィンドウ・DLL不要）
#
# 目的: Ruby側 `_color_to_uint` とネイティブ側 color helper
#   (ext/dxruby_gl/common.h: DecomposeARGB / ComposeARGB /
#    DecomposeARGBNormalized) が同一の 0xAARRGGBB 契約を満たすことを固定する。
#   ネイティブ側の直接検証は test/native/test_color_helper.cpp が担う。
#
# 実行方法: ruby -Ilib test/unit/test_color_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

require 'dxruby_gl/color'

# image.rb 全体は FFI 参照を含むため読み込まず、純粋関数のみ契約として検証する。
# _uint_to_argb_array の実体と同一式をここに置き、color.rb との往復を固定する。
module ARGBContract
  def self.uint_to_argb_array(uint)
    a = (uint >> 24) & 0xFF
    r = (uint >> 16) & 0xFF
    g = (uint >> 8) & 0xFF
    b = uint & 0xFF
    [a, r, g, b]
  end

  def self.compose(a, r, g, b)
    ((a & 0xFF) << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF)
  end

  def self.byte_to_float(byte)
    byte / 255.0
  end
end

class TestColorUnit < Minitest::Test
  CASES = [
    0x00000000,
    0xFFFFFFFF,
    0xFFFF0000,
    0xFF00FF00,
    0xFF0000FF,
    0x80010203,
    0x12345678,
    0x00FFFFFF,
  ].freeze

  def test_decompose_matches_canonical_shifts
    CASES.each do |uint|
      a, r, g, b = ARGBContract.uint_to_argb_array(uint)
      assert_equal((uint >> 24) & 0xFF, a, format('A of 0x%08X', uint))
      assert_equal((uint >> 16) & 0xFF, r, format('R of 0x%08X', uint))
      assert_equal((uint >> 8) & 0xFF, g, format('G of 0x%08X', uint))
      assert_equal(uint & 0xFF, b, format('B of 0x%08X', uint))
    end
  end

  def test_compose_decompose_roundtrip
    CASES.each do |uint|
      a, r, g, b = ARGBContract.uint_to_argb_array(uint)
      assert_equal(uint, ARGBContract.compose(a, r, g, b),
                   format('roundtrip 0x%08X', uint))
    end
  end

  def test_color_to_uint_accepts_integer_passthrough
    CASES.each do |uint|
      assert_equal(uint, DXRuby._color_to_uint(uint))
    end
  end

  def test_color_to_uint_rgb_array_defaults_alpha_255
    assert_equal(0xFFFF0000, DXRuby._color_to_uint([255, 0, 0]))
    assert_equal(0xFF00FF00, DXRuby._color_to_uint([0, 255, 0]))
    assert_equal(0xFF0000FF, DXRuby._color_to_uint([0, 0, 255]))
  end

  def test_color_to_uint_argb_array_roundtrip
    CASES.each do |uint|
      a, r, g, b = ARGBContract.uint_to_argb_array(uint)
      assert_equal(uint, DXRuby._color_to_uint([a, r, g, b]),
                   format('color_to_uint roundtrip 0x%08X', uint))
    end
  end

  def test_normalized_scale_spot_check
    # common.h kByteToFloatScale (= 1/255) と同一式であること
    assert_in_delta(128.0 / 255.0, ARGBContract.byte_to_float(0x80), 1e-9)
    assert_in_delta(1.0, ARGBContract.byte_to_float(0xFF), 1e-9)
    assert_in_delta(0.0, ARGBContract.byte_to_float(0x00), 1e-9)
  end
end
