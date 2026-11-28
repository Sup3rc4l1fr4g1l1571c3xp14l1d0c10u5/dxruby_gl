# test/unit/test_sprite_collision_unit.rb - 多形状衝突判定のテスト（ウィンドウ不要）
#
# 目的:
#   1. 多形状 collision（[[形状], [形状], ...]）の判定結果を固定する
#      （いずれかの形状の組が当たれば衝突。単一形状スプライトでの総当たりと一致）。
#   2. 判定の FFI 呼び出し数を固定する。修正前は 1 ペアごとに衝突形状を
#      ネイティブへ書き換えて復元していた（1 ペアあたり 4 回以上の FFI）。
#      修正後は形状を同期時に1回だけ反映し、判定は 1 ペア 1 回の sprite_collide。
#   3. collision 配列のその場書き換えが判定に反映されること（修正前と同じ）。
#
# 方法: ネイティブ Sprite を実際に生成して判定する（GL コンテキスト不要）。
#   FFI 呼び出し数は DXRubyGL の該当メソッドを数えるラッパに差し替えて測る。
#
# 実行方法: ruby -Ilib test/unit/test_sprite_collision_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_SPRITE_COLLISION_LOADED = true
rescue LoadError
  DXRUBY_SPRITE_COLLISION_LOADED = false
end

class TestSpriteCollisionUnit < Minitest::Test
  SHAPE_FUNCS = %i[
    sprite_set_collision_point sprite_set_collision_circle sprite_set_collision_rect
    sprite_set_collision_triangle sprite_set_collision_default sprite_clear_collision
    sprite_set_collision_shapes
  ].freeze

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_SPRITE_COLLISION_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    @originals = []
    @sprites = []
  end

  def teardown
    (@originals || []).reverse_each do |obj, name, orig|
      obj.define_singleton_method(name, orig)
    end
    (@sprites || []).each { |s| s.dispose unless s.disposed? }
  end

  # --- 多形状の判定結果 ---

  def test_second_shape_hits
    a = sprite(0, 0, [[0, 0, 4, 4], [50, 50, 54, 54]])
    b = sprite(52, 52, [0, 0, 1, 1])
    assert a === b
    assert b === a
    assert_equal [b], a.check([b])
  end

  def test_no_shape_hits
    a = sprite(0, 0, [[0, 0, 4, 4], [50, 50, 54, 54]])
    b = sprite(30, 30, [0, 0, 1, 1])
    refute a === b
    refute b === a
  end

  def test_multi_vs_multi_last_pair_only
    a = sprite(0, 0, [[0, 0, 2, 2], [100, 0, 102, 2], [200, 0, 202, 2]])
    b = sprite(0, 50, [[50, -50, 52, -48], [150, -50, 152, -48], [201, -49, 3]])
    assert a === b
    assert b === a
    b.collision = [[50, -50, 52, -48], [150, -50, 152, -48]]
    refute a === b
  end

  def test_mixed_shape_types
    a = sprite(0, 0, [[0, 0], [40, 40, 5], [80, 0, 90, 0, 85, 10]])
    assert a === sprite(42, 42, [0, 0])           # 円
    assert a === sprite(85, 4, [0, 0])            # 三角形
    assert a === sprite(0, 0, [0, 0, 1, 1])       # 点
    refute a === sprite(60, 60, [0, 0])
  end

  def test_shapes_survive_checks
    a = sprite(0, 0, [[0, 0, 4, 4], [50, 50, 54, 54]])
    first = sprite(1, 1, [0, 0])
    second = sprite(51, 51, [0, 0])
    3.times do
      assert a === first
      assert a === second
      assert second === a
    end
  end

  def test_matches_single_shape_brute_force
    rng = Random.new(20261126)
    shapes = lambda do
      Array.new(rng.rand(1..3)) do
        case rng.rand(4)
        when 0 then [rng.rand(0..30), rng.rand(0..30)]
        when 1 then [rng.rand(0..30), rng.rand(0..30), rng.rand(1..8)]
        when 2
          x, y = rng.rand(0..30), rng.rand(0..30)
          [x, y, x + rng.rand(0..10), y + rng.rand(0..10)]
        else
          x, y = rng.rand(0..30), rng.rand(0..30)
          [x, y, x + rng.rand(1..10), y, x, y + rng.rand(1..10)]
        end
      end
    end
    40.times do |i|
      sa = shapes.call
      sb = shapes.call
      bx, by = rng.rand(-20..20), rng.rand(-20..20)
      expected = sa.any? do |s1|
        sb.any? { |s2| sprite(0, 0, s1) === sprite(bx, by, s2) }
      end
      a = sprite(0, 0, sa)
      b = sprite(bx, by, sb)
      assert_equal expected, a === b, "case #{i}: #{sa.inspect} vs #{sb.inspect} at #{[bx, by]}"
      assert_equal expected, b === a, "case #{i} (reversed)"
    end
  end

  def test_class_check_with_multi_shape
    hits = []
    a = sprite(0, 0, [[0, 0, 4, 4], [50, 50, 54, 54]])
    b = sprite(52, 52, [0, 0, 1, 1])
    c = sprite(30, 30, [0, 0, 1, 1])
    b.define_singleton_method(:hit) { |o| hits << [:b, o] }
    c.define_singleton_method(:hit) { |o| hits << [:c, o] }
    assert Sprite.check(a, [b, c])
    assert_equal [[:b, a]], hits
  end

  # --- collision の変更が反映されること ---

  def test_in_place_mutation_is_picked_up
    a = sprite(0, 0, [0, 0, 4, 4])
    b = sprite(10, 10, [0, 0])
    refute a === b
    a.collision[2] = 20
    a.collision[3] = 20
    assert a === b, 'collision 配列のその場書き換えが反映されること'
  end

  def test_in_place_mutation_of_inner_shape_is_picked_up
    a = sprite(0, 0, [[0, 0, 1, 1], [40, 40, 41, 41]])
    b = sprite(10, 10, [0, 0])
    refute a === b
    a.collision[1][0] = 10
    a.collision[1][1] = 10
    assert a === b
    a.collision << [9, 9, 11, 11]
    a.collision[1][0] = 40
    a.collision[1][1] = 40
    assert a === b, '形状の追加も反映されること'
  end

  def test_collision_reassignment_transitions
    a = sprite(0, 0, [[0, 0, 1, 1], [20, 20, 21, 21]])
    b = sprite(20, 20, [0, 0])
    assert a === b
    a.collision = [0, 0, 1, 1]
    refute a === b
    a.collision = [[0, 0, 1, 1], [20, 20, 21, 21]]
    assert a === b
    a.collision = nil
    refute a === b, '画像も形状も無ければ当たらない'
  end

  def test_direct_set_collision_is_overridden_by_collision_attr
    a = sprite(0, 0, [[0, 0, 1, 1], [20, 20, 21, 21]])
    b = sprite(20, 20, [0, 0])
    a.set_collision(100, 100, 101, 101)
    assert a === b, '判定時は collision 属性の形状を使う（修正前と同じ）'
  end

  def test_invalid_shape_in_multi_raises
    a = sprite(0, 0, [0, 0, 1, 1])
    assert_raises(ArgumentError) { a.collision = [[0, 0, 1, 1], [1, 2, 3, 4, 5]] }
  end

  # --- FFI 呼び出し数 ---

  def test_check_uses_one_ffi_call_per_pair
    list = Array.new(10) do |i|
      sprite(i * 5, 0, [[0, 0, 3, 3], [0, 10, 3, 13], [1, 20, 2]])
    end
    Sprite.check(list) # 形状の初回反映を済ませる
    counts = count_calls(SHAPE_FUNCS + [:sprite_collide])
    Sprite.check(list)
    shape_calls = SHAPE_FUNCS.sum { |f| counts[f] }
    assert_equal 0, shape_calls, "形状の再設定は不要: #{counts.inspect}"
    assert_equal 10 * 9 / 2, counts[:sprite_collide], '1 ペア 1 回'
  end

  def test_triple_equal_uses_one_ffi_call_per_target
    a = sprite(0, 0, [[0, 0, 3, 3], [10, 10, 13, 13]])
    targets = Array.new(5) { |i| sprite(i * 50, 0, [[0, 0, 1, 1], [5, 5, 6, 6]]) }
    a === targets
    counts = count_calls(SHAPE_FUNCS + [:sprite_collide])
    a === targets.reverse
    assert_equal 0, SHAPE_FUNCS.sum { |f| counts[f] }, counts.inspect
    assert_operator counts[:sprite_collide], :<=, targets.size
  end

  private

  def sprite(x, y, collision)
    s = Sprite.new(x, y)
    s.collision = collision
    @sprites << s
    s
  end

  def count_calls(names)
    counts = Hash.new(0)
    names.each do |name|
      orig = DXRubyGL.method(name)
      @originals << [DXRubyGL, name, orig]
      DXRubyGL.define_singleton_method(name) do |*args|
        counts[name] += 1
        orig.call(*args)
      end
    end
    counts
  end
end
