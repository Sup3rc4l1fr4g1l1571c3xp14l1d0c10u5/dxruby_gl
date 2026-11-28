# test/unit/test_blend_unit.rb - Blend集約の回帰テスト（ウィンドウ・DLL不要）
#
# 目的: ブレンド指定の変換（DXRuby::Blend の BLEND_SYMBOLS / _blend_to_int）の回帰テスト。
#   window.rb / render_target.rb / sprite.rb の3重複が
#   DXRuby::Blend に一本化され、振る舞いが同一であることを固定する。
#
# 実行方法: ruby -Ilib test/unit/test_blend_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

require 'dxruby_gl/blend'

class TestBlendUnit < Minitest::Test
  CASES = {
    nil => 0,
    :alpha => 0, 'alpha' => 0,
    :none => 1, 'none' => 1,
    :add => 4, 'add' => 4,
    :add2 => 5, 'add2' => 5,
    :sub => 6, 'sub' => 6,
    :sub2 => 7, 'sub2' => 7,
    :unknown_symbol => 0, 'unknown' => 0,
    4 => 4, 0 => 0,
  }.freeze

  def test_central_table_values
    CASES.each do |input, expected|
      assert_equal(expected, DXRuby::Blend.to_int(input), "Blend.to_int(#{input.inspect})")
    end
  end

  def test_module_function_matches_central
    CASES.each do |input, expected|
      assert_equal(expected, DXRuby._blend_to_int(input), "DXRuby._blend_to_int(#{input.inspect})")
    end
  end

  def test_symbols_table_is_frozen_and_complete
    assert_predicate(DXRuby::Blend::SYMBOLS, :frozen?)
    %i[alpha none add add2 sub sub2].each do |sym|
      assert_includes(DXRuby::Blend::SYMBOLS, sym)
      assert_includes(DXRuby::Blend::SYMBOLS, sym.to_s)
    end
  end
end
