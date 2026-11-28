# test/unit/test_sprite_unit.rb - Sprite API 単体テスト（ウィンドウ不要）
#
# 実行方法:
#   ruby -Ilib test/unit/test_sprite_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - API 形状（doc/Sprite.md のクラス／インスタンスメソッド。shader 含む）
#   - 既定値（本家 Sprite_allocate 相当）
#   - 位置・ハッシュ形式の new、blend シンボル保持、center 既定値
#   - draw/update/vanish の戻り値、vanished? の真偽値
#   - Sprite.update/draw/clean の汎用性（非Sprite・単体・ネスト・nil）
#   - 衝突判定ロジック（矩形・円・点・三角形・多形状。画像なしの純CPU判定）
#   - Sprite.check のコールバック仕様（shot/hit・nil・String・arity・:discard）
#   - collision=nil/[] クリア、collision_enable/vanished 除外
#   - param_hash のキー（新形式。:shader キーあり）
# Image・RenderTarget を使う検証（画像中心・画像矩形・描画パス）は
# test/interactive/test_sprite_interactive.rb（対話テスト、--auto で自動実行可）で行う。
# 詳細は doc/limitation.md §5 を参照。
#
# 注意: DXRubyGL の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_SPRITE_LOADED = true
rescue LoadError
  DXRUBY_SPRITE_LOADED = false
end

# コールバック記録用スプライト
class SpriteCallbackRecorder < Sprite
  attr_reader :shots, :hits
  def initialize(*args)
    super
    @shots = []
    @hits = []
  end
  def shot(o) = @shots << o
  def hit(o) = @hits << o
end

class ZeroAritySprite < Sprite
  attr_reader :n
  def shot = @n = (@n || 0) + 1
  def hit = @n = (@n || 0) + 10
end

class FakeUpdater
  attr_reader :n
  def initialize = @n = 0
  def update = @n += 1
end

class FakeDrawer
  attr_reader :n
  def initialize = @n = 0
  def draw = @n += 1
end

class NoCallbacks
end

class TestSpriteUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_SPRITE_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  def teardown
    if DXRUBY_SPRITE_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  # 衝突矩形つきスプライトのヘルパー（画像なし・純CPU判定）
  def rect_sprite(x, y, shape = [0, 0, 10, 10], klass = Sprite)
    sp = klass.new(x, y)
    sp.collision = shape
    sp
  end

  # ----------------------------------------------------------
  # API 形状（doc/Sprite.md）
  # ----------------------------------------------------------

  def test_class_methods_exist
    %i[new check update draw clean].each do |m|
      assert_respond_to Sprite, m, "Sprite.#{m} が定義されていること"
    end
  end

  def test_instance_methods_exist
    %i[
      draw === check
      x x= y y= z z=
      angle angle=
      scale_x scale_x= scale_y scale_y=
      center_x center_x= center_y center_y=
      alpha alpha= blend blend=
      image image= target target=
      shader shader=
      collision collision=
      collision_enable collision_enable=
      collision_sync collision_sync=
      visible visible=
      vanish vanished?
      param_hash
      offset_sync offset_sync=
      update
    ].each do |m|
      assert_respond_to Sprite.allocate, m, "Sprite##{m} が定義されていること"
    end
  end

  def test_shader_default_nil
    # 本家 Sprite_allocate 相当: vshader 初期値は nil（GL 不要）
    assert_nil Sprite.new.shader
    assert_nil Sprite.allocate.shader
  end

  def test_shader_assignment_keeps_value
    # 本家 Sprite_set_shader 相当: 格納のみ（描画時に検証）
    s = Sprite.new
    assert_equal 123, (s.shader = 123)
    assert_equal 123, s.shader
    assert_nil (s.shader = nil)
  end

  def test_extension_methods_exist
    %i[collide? set_collision set_collision_default dispose].each do |m|
      assert_respond_to Sprite.allocate, m, "拡張 Sprite##{m} が定義されていること"
    end
  end

  # ----------------------------------------------------------
  # 既定値（本家 Sprite_allocate 相当）
  # ----------------------------------------------------------

  def test_defaults
    s = Sprite.new
    assert_equal 0, s.x
    assert_equal 0, s.y
    assert_equal 0, s.z
    assert_nil s.image
    assert_nil s.target
    assert_equal 0, s.angle
    assert_equal 1, s.scale_x
    assert_equal 1, s.scale_y
    assert_nil s.center_x
    assert_nil s.center_y
    assert_equal 255, s.alpha
    assert_nil s.blend
    assert_nil s.shader
    assert_equal true, s.visible
    assert_nil s.collision
    assert_equal true, s.collision_enable
    assert_equal true, s.collision_sync
    assert_equal false, s.offset_sync
    assert_equal false, s.vanished?
  end

  # ----------------------------------------------------------
  # new の形式
  # ----------------------------------------------------------

  def test_new_positional
    s = Sprite.new(10, 20)
    assert_equal 10, s.x
    assert_equal 20, s.y
    assert_nil s.image
  end

  def test_new_positional_nil
    s = Sprite.new(nil, nil)
    assert_equal 0, s.x
    assert_equal 0, s.y
  end

  def test_new_hash
    s = Sprite.new(x: 7, y: 8, z: 1, angle: 30, alpha: 100,
                   visible: false, collision_enable: false,
                   collision: [0, 0, 5, 5])
    assert_equal 7, s.x
    assert_equal 8, s.y
    assert_equal 1, s.z
    assert_equal 30, s.angle
    assert_equal 100, s.alpha
    assert_equal false, s.visible
    assert_equal false, s.collision_enable
    assert_equal [0, 0, 5, 5], s.collision
  end

  def test_subclass_without_super
    klass = Class.new(Sprite) do
      def initialize
        self.x = 3
        self.y = 4
        self.collision = [0, 0, 10, 10]
      end
    end
    a = klass.new
    b = rect_sprite(5, 5)
    assert_equal 3, a.x
    assert(a === b, 'super なしサブクラスでも衝突判定できること')
  end

  # ----------------------------------------------------------
  # blend / center（本家互換）
  # ----------------------------------------------------------

  def test_blend_keeps_symbol
    s = Sprite.new
    s.blend = :add
    assert_equal :add, s.blend
    s.sync_to_native # 例外なく同期できること
    s.blend = 'sub'
    assert_equal 'sub', s.blend
    s.sync_to_native
    s.blend = 4
    assert_equal 4, s.blend
    s.sync_to_native
  end

  def test_center_explicit_and_nil
    s = Sprite.new
    assert_nil s.center_x
    s.center_x = 3
    s.center_y = 4
    assert_equal 3, s.center_x
    assert_equal 4, s.center_y
    s.center_x = nil
    assert_nil s.center_x
  end

  # ----------------------------------------------------------
  # draw / update / vanish の戻り値
  # ----------------------------------------------------------

  def test_draw_returns_self_without_image
    s = Sprite.new
    assert_same s, s.draw
  end

  def test_update_returns_self
    assert_same (s = Sprite.new), s.update
  end

  def test_vanish_returns_self
    s = Sprite.new
    assert_same s, s.vanish
    assert_equal true, s.vanished?
  end

  # ----------------------------------------------------------
  # Sprite.update / draw / clean の汎用性
  # ----------------------------------------------------------

  def test_update_generic
    f = FakeUpdater.new
    v = Sprite.new
    def v.update = @cu = true
    def v.called? = @cu
    assert_nil Sprite.update([f, v, NoCallbacks.new, 123, nil, [f]])
    assert_equal 2, f.n
    assert_equal true, v.called?
  end

  def test_update_skips_vanished
    f = FakeUpdater.new
    van = Sprite.new
    van.vanish
    Sprite.update([f, van])
    assert_equal 1, f.n
  end

  def test_draw_generic
    d = FakeDrawer.new
    assert_nil Sprite.draw(d)
    assert_equal 1, d.n
    d2 = FakeDrawer.new
    Sprite.draw([[d, d2], NoCallbacks.new, nil])
    assert_equal 2, d.n
    assert_equal 1, d2.n
  end

  def test_draw_skips_vanished
    d = FakeDrawer.new
    vd = Sprite.new
    vd.vanish
    Sprite.draw([vd, d])
    assert_equal 1, d.n
  end

  def test_clean
    a = Sprite.new
    b = Sprite.new
    b.vanish
    arr = [a, nil, b, 42]
    assert_nil Sprite.clean(arr)
    assert_equal [a, 42], arr
  end

  def test_clean_nested
    inner = Sprite.new
    nested = [[inner, nil], Sprite.new]
    Sprite.clean(nested)
    assert_equal [[inner], nested[1]], nested
  end

  def test_clean_non_array
    assert_nil Sprite.clean(123)
  end

  # ----------------------------------------------------------
  # === / #check
  # ----------------------------------------------------------

  def test_compare_rect
    a = rect_sprite(0, 0)
    b = rect_sprite(5, 5)
    c = rect_sprite(100, 100)
    assert_equal true, (a === b)
    assert_equal false, (a === c)
  end

  def test_compare_array_and_others
    a = rect_sprite(0, 0)
    b = rect_sprite(5, 5)
    c = rect_sprite(100, 100)
    assert_equal true, (a === [c, b])
    assert_equal false, (a === [c])
    assert_equal false, (a === 123)
    assert_equal false, (a === nil)
  end

  def test_compare_no_callback
    a = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    b = rect_sprite(5, 5, [0, 0, 10, 10], SpriteCallbackRecorder)
    assert_equal true, (a === b)
    assert_empty a.shots
    assert_empty b.hits
  end

  def test_instance_check_pure
    a = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    b = rect_sprite(5, 5, [0, 0, 10, 10], SpriteCallbackRecorder)
    c = rect_sprite(100, 100, [0, 0, 10, 10], SpriteCallbackRecorder)
    assert_equal [b], a.check([b, c])
    assert_empty a.shots
    assert_empty b.hits
    assert_equal [b], a.check(b)
    assert_equal [], a.check([])
  end

  def test_shape_variants
    p1 = rect_sprite(0, 0, [5, 5])
    p2 = rect_sprite(5, 5, [0, 0])
    assert_equal true, (p1 === p2), 'point-point'

    c1 = rect_sprite(0, 0, [0, 0, 10])
    c2 = rect_sprite(15, 0, [0, 0, 10])
    c3 = rect_sprite(100, 100, [0, 0, 5])
    assert_equal true, (c1 === c2), 'circle-circle hit'
    assert_equal false, (c1 === c3), 'circle-circle miss'

    t = rect_sprite(0, 0, [0, 0, 20, 0, 0, 20])
    r = rect_sprite(5, 5, [0, 0, 4, 4])
    assert_equal true, (t === r), 'triangle-rect'
  end

  # 点形状の回帰テスト（広相AABBスキップの検証）。
  # 縮退AABB（min==max）を持つ点が排他的広相で誤棄却されないこと。
  def test_point_collision_regression
    # 同一座標の点同士は衝突する
    assert_equal true, (rect_sprite(0, 0, [5, 5]) === rect_sprite(5, 5, [0, 0])), 'point-point hit'
    assert_equal true, (rect_sprite(0, 0, [5, 5]) === rect_sprite(0, 0, [5, 5])), 'point-point same sprite pos'
    # 離れた点同士は衝突しない
    assert_equal false, (rect_sprite(0, 0, [5, 5]) === rect_sprite(6, 5, [0, 0])), 'point-point miss'
    # 矩形の最小辺上の点は衝突する（狭相 PointVsRect と一致）
    assert_equal true, (rect_sprite(0, 0, [3, 3]) === rect_sprite(0, 0, [3, 3, 10, 10])), 'point on rect min edge'
    # 矩形の包含範囲外（最大辺+1）の点は衝突しない（矩形境界は inclusive）
    assert_equal false, (rect_sprite(0, 0, [11, 3]) === rect_sprite(0, 0, [3, 3, 10, 10])), 'point outside rect'
    # 辺を共有する隣接矩形は衝突する（矩形境界は inclusive、本家 parity）
    assert_equal true, (rect_sprite(0, 0, [0, 0, 10, 10]) === rect_sprite(10, 0, [0, 0, 10, 10])), 'rect-rect edge adjacent'
    # 1px 離れた矩形は衝突しない
    assert_equal false, (rect_sprite(0, 0, [0, 0, 10, 10]) === rect_sprite(11, 0, [0, 0, 10, 10])), 'rect-rect 1px apart'
    # Sprite.check 経路（一括判定も Collide 経由のため同結果）
    assert_equal true, Sprite.check([rect_sprite(0, 0, [5, 5])], [rect_sprite(5, 5, [0, 0])])
  end

  def test_multi_shape_both_sides
    m1 = rect_sprite(0, 0, [[100, 100, 110, 110], [0, 0, 10, 10]])
    m2 = rect_sprite(5, 5)
    assert_equal true, (m1 === m2), 's側第2形状で衝突'

    m5 = rect_sprite(0, 0, [[200, 200, 210, 210]])
    m6 = rect_sprite(0, 0, [[300, 300, 310, 310], [205, 205, 215, 215]])
    assert_equal true, (m5 === m6), 't側第2形状で衝突'
    assert_equal true, Sprite.check([m5], [m6])
  end

  # ----------------------------------------------------------
  # Sprite.check のコールバック仕様
  # ----------------------------------------------------------

  def test_check_roles_and_return
    o1 = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    o2 = rect_sprite(5, 5, [0, 0, 10, 10], SpriteCallbackRecorder)
    far = rect_sprite(200, 200, [0, 0, 10, 10], SpriteCallbackRecorder)
    assert_equal true, Sprite.check([o1], [o2, far])
    assert_equal [o2], o1.shots
    assert_equal [o1], o2.hits
    assert_empty far.hits
    assert_equal false, Sprite.check([o1], [far])
  end

  def test_check_same_array_calls_hit_hit
    q1 = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    q2 = rect_sprite(5, 5, [0, 0, 10, 10], SpriteCallbackRecorder)
    shared = [q1, q2]
    assert_equal true, Sprite.check(shared)
    assert_equal [q2], q1.hits
    assert_equal [q1], q2.hits
    assert_empty q1.shots
    assert_empty q2.shots
  end

  def test_check_same_object_twice
    r1 = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    r2 = rect_sprite(5, 5, [0, 0, 10, 10], SpriteCallbackRecorder)
    arr = [r1, r2]
    Sprite.check(arr, arr)
    assert_includes r1.hits, r2
    assert_empty r1.shots
  end

  def test_check_nil_callbacks
    n1 = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    n2 = rect_sprite(5, 5, [0, 0, 10, 10], SpriteCallbackRecorder)
    assert_equal true, Sprite.check([n1], [n2], nil, nil)
    assert_empty n1.shots
    assert_empty n2.hits
  end

  def test_check_string_callback
    klass = Class.new(Sprite) do
      attr_reader :called
      def on_hit(o) = @called = o
    end
    t1 = rect_sprite(0, 0)
    t2 = klass.new(5, 5)
    t2.collision = [0, 0, 10, 10]
    Sprite.check([t1], [t2], :shot, 'on_hit')
    assert_same t1, t2.called
  end

  def test_check_invalid_callback_type
    t1 = rect_sprite(0, 0)
    t2 = rect_sprite(5, 5)
    assert_raises(TypeError) { Sprite.check([t1], [t2], 123) }
  end

  def test_check_zero_arity_callbacks
    z1 = rect_sprite(0, 0, [0, 0, 10, 10], ZeroAritySprite)
    z2 = rect_sprite(5, 5, [0, 0, 10, 10], ZeroAritySprite)
    Sprite.check([z1], [z2])
    assert_equal 1, z1.n
    assert_equal 10, z2.n
  end

  def test_check_discard
    shooter_class = Class.new(Sprite) do
      attr_reader :shots
      def shot(o)
        (@shots ||= []) << o
        :discard
      end
    end
    ds = shooter_class.new(0, 0)
    ds.collision = [0, 0, 100, 100]
    dt1 = rect_sprite(5, 5)
    dt2 = rect_sprite(6, 6)
    Sprite.check([ds], [dt1, dt2])
    assert_equal [dt1], ds.shots, ':discard で同一オブジェクトを含む以後のペアを抑制'
  end

  def test_check_exclusions
    en = rect_sprite(5, 5, [0, 0, 10, 10], SpriteCallbackRecorder)

    dis = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    dis.collision_enable = false
    assert_equal false, Sprite.check([dis], [en])
    assert_equal false, (dis === en)

    vn = rect_sprite(0, 0, [0, 0, 10, 10], SpriteCallbackRecorder)
    vn.vanish
    assert_equal false, Sprite.check([vn], [en])

    assert_equal false, Sprite.check([en], [42, 'x', nil])
    assert_equal false, Sprite.check([], [])

    bare1 = Sprite.new(0, 0)
    bare2 = Sprite.new(0, 0)
    assert_equal false, (bare1 === bare2)
    assert_equal false, Sprite.check([bare1], [bare2])
  end

  # ----------------------------------------------------------
  # collision= クリア
  # ----------------------------------------------------------

  def test_collision_clear
    cl = rect_sprite(0, 0)
    cl2 = rect_sprite(5, 5)
    assert_equal true, (cl === cl2)
    cl.collision = nil
    assert_nil cl.collision
    assert_equal false, (cl === cl2)
    cl.collision = [0, 0, 10, 10]
    assert_equal true, (cl === cl2)
    cl.collision = []
    assert_equal false, (cl === cl2)
  end

  def test_set_collision_argument_error
    s = Sprite.new
    assert_raises(ArgumentError) { s.set_collision(1) }
    assert_raises(ArgumentError) { s.set_collision(1, 2, 3, 4, 5) }
  end

  # ----------------------------------------------------------
  # param_hash（新形式キー。:shader あり）
  # ----------------------------------------------------------

  def test_param_hash
    h = Sprite.new(1, 2).param_hash
    assert_equal %i[alpha angle blend center_x center_y offset_sync scale_x scale_y shader z].sort,
                 h.keys.sort
    assert_equal 0, h[:z]
    assert_equal 255, h[:alpha]
    assert_nil h[:blend]
    assert_nil h[:center_x]
    assert_equal false, h[:offset_sync]
    assert_nil h[:shader], '既定の :shader は nil であること'
  end

  # ----------------------------------------------------------
  # dup / clone: コピーは独立したネイティブスプライトを持つ
  #   （共有していると、コピーと元が同じネイティブへ状態を書き合い、
  #   元を dispose するとコピーが解放済みメモリを触る）
  # ----------------------------------------------------------

  def test_dup_owns_its_own_native_sprite
    before = DXRuby::NativeLifetime.live_count(:sprite)
    s = Sprite.new(1, 2)
    c = s.dup
    refute_equal s.ptr.address, c.ptr.address, 'コピーは別のネイティブスプライトを持つ'
    assert_equal before + 2, DXRuby::NativeLifetime.live_count(:sprite)
    assert_equal [1, 2], [c.x, c.y]
    [s, c].each(&:dispose)
    assert_equal before, DXRuby::NativeLifetime.live_count(:sprite), '二重解放・解放漏れが無い'
  end

  def test_dup_is_independent_for_collision
    s = Sprite.new(0, 0)
    s.collision = [0, 0, 9, 9]
    c = s.dup
    c.x = 100
    refute s === c, '離れたコピーとは衝突しない（同じネイティブを共有していると自分自身と衝突する）'
    assert_equal false, Sprite.check([s, c])
    t = Sprite.new(100, 0)
    t.collision = [0, 0, 9, 9]
    assert c === t, 'コピーは衝突形状を引き継ぎ、自分の位置で判定される'
    refute s === t, '元の位置はコピーの移動に影響されない'
    c.collision = [0, 0, 1, 1]
    c.x = 0
    c.y = 5
    assert s === Sprite.new(8, 8).tap { |u| u.collision = [0, 0, 1, 1] }, '元の衝突形状はコピーの変更に影響されない'
    [s, c, t].each(&:dispose)
  end

  def test_copy_survives_dispose_of_the_original
    s = Sprite.new(0, 0)
    s.collision = [0, 0, 9, 9]
    c = s.clone
    s.dispose
    refute c.disposed?
    refute c.vanished?
    t = Sprite.new(5, 5)
    t.collision = [0, 0, 9, 9]
    assert c === t, '元を dispose してもコピーは使える'
    c.vanish
    assert c.vanished?
    [c, t].each(&:dispose)
  end

  def test_dup_keeps_vanished_and_disposed_state
    v = Sprite.new(0, 0)
    v.vanish
    assert v.dup.vanished?, 'vanish 済みのコピーは vanish 済み'
    d = Sprite.new(0, 0)
    d.dispose
    before = DXRuby::NativeLifetime.live_count(:sprite)
    dd = d.dup
    assert dd.disposed?, 'dispose 済みのコピーは dispose 済み'
    assert_equal before, DXRuby::NativeLifetime.live_count(:sprite), 'dispose 済みのコピーはネイティブを作らない'
    assert_raises(DXRuby::DXRubyError) { dd.dispose }
    v.dispose
  end

  def test_subclass_dup_keeps_class_and_state
    s = SpriteCallbackRecorder.new(3, 4)
    c = s.dup
    assert_instance_of SpriteCallbackRecorder, c
    refute_equal s.ptr.address, c.ptr.address
    assert_equal [3, 4], [c.x, c.y]
    [s, c].each(&:dispose)
  end
end
