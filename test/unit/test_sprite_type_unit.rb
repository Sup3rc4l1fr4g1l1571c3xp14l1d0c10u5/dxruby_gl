# test/unit/test_sprite_type_unit.rb - Sprite#image / #target の型判定テスト（ウィンドウ不要）
#
# 目的: Sprite の image / target に想定外の型を渡したとき、ネイティブ側で
#   別の型として読まれない（型混同による未定義動作）ことを固定する回帰テスト。
#   修正前は `respond_to?(:ptr)` だけで判定していたため、target に Image を
#   渡すと Image* が RenderTarget* として、image に Font を渡すと Font* が
#   Image* としてネイティブに渡っていた。
#
# 方法: sprite_sync_all / sprite_draw をスタブに差し替え、ネイティブに渡る
#   ポインタを記録して検証する。Sprite 本体はネイティブで生成する
#   （GL コンテキスト不要）。Image / RenderTarget / Font は偽オブジェクト。
#
# 実行方法: ruby -Ilib test/unit/test_sprite_type_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_SPRITE_TYPE_LOADED = true
rescue LoadError
  DXRUBY_SPRITE_TYPE_LOADED = false
end

class TestSpriteTypeUnit < Minitest::Test
  # sprite_sync_all の引数位置
  IMAGE_ARG = 4
  IMAGE_RT_ARG = 5
  TARGET_ARG = 14

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_SPRITE_TYPE_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    @syncs = []
    @draw_calls = []
    @originals = []
    syncs = @syncs
    draws = @draw_calls
    stub_singleton(DXRubyGL, :sprite_sync_all) { |*args| syncs << args; nil }
    stub_singleton(DXRubyGL, :sprite_draw) { |ptr| draws << ptr; nil }
    stub_singleton(DXRubyGL, :rendertarget_is_disposed) { |_ptr| 0 }
    stub_singleton(DXRubyGL, :image_is_disposed) { |_ptr| 0 }
    @img = fake(DXRuby::Image, 0xB000)
    @rt = fake(DXRuby::RenderTarget, 0xA000)
    @font = fake(DXRuby::Font, 0xD000)
  end

  def teardown
    (@originals || []).reverse_each do |obj, name, orig|
      obj.define_singleton_method(name, orig)
    end
    # 偽 RT の keep-alive 登録を外す（後続テストの release_queued_refs 対策）
    @rt&.instance_variable_set(:@_queued_refs, nil)
    if DXRUBY_SPRITE_TYPE_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  # --- 正しい型はこれまでどおり ---

  def test_image_image_goes_to_image_slot
    args = sync_args(Sprite.new(0, 0, @img))
    assert_equal @img.ptr, args[IMAGE_ARG]
    assert_nil args[IMAGE_RT_ARG]
  end

  def test_image_rendertarget_goes_to_rt_slot
    args = sync_args(Sprite.new(0, 0, @rt))
    assert_nil args[IMAGE_ARG]
    assert_equal @rt.ptr, args[IMAGE_RT_ARG]
  end

  def test_target_nil_window_rendertarget
    s = Sprite.new(0, 0, @img)
    [[nil, nil], [DXRuby::Window, nil], [@rt, @rt.ptr]].each do |target, expected|
      s.target = target
      s.sync_to_native
      actual = @syncs.last[TARGET_ARG]
      if expected.nil?
        assert_nil actual, "target=#{target.inspect}"
      else
        assert_equal expected, actual, "target=#{target.inspect}"
      end
    end
  end

  # --- 型混同は TypeError（ネイティブに渡さない） ---

  def test_target_image_raises
    s = Sprite.new(0, 0, @img)
    s.target = @img
    assert_rejected(/target/) { s.sync_to_native }
    assert_rejected(/target/) { s.draw }
    assert_empty @draw_calls
  end

  def test_target_other_object_with_ptr_raises
    s = Sprite.new(0, 0, @img)
    [Sprite.new, @font, Object.new].each do |bad|
      s.target = bad
      assert_rejected(/target/) { s.sync_to_native }
    end
  end

  def test_image_font_raises
    s = Sprite.new(0, 0)
    s.image = @font
    assert_rejected(/image/) { s.sync_to_native }
    assert_rejected(/image/) { s.draw }
    assert_empty @draw_calls
  end

  def test_image_sprite_raises
    s = Sprite.new(0, 0)
    s.image = Sprite.new
    assert_rejected(/image/) { s.sync_to_native }
  end

  def test_constructor_rejects_bad_types
    assert_raises(TypeError) { Sprite.new(0, 0, @font) }
    assert_raises(TypeError) { Sprite.new(image: @font) }
    assert_raises(TypeError) { Sprite.new(target: @img) }
  end

  def test_type_error_leaves_sprite_usable
    s = Sprite.new(0, 0, @img)
    s.target = @img
    assert_raises(TypeError) { s.draw }
    s.target = @rt
    s.draw
    assert_equal 1, @draw_calls.size
    assert_equal @rt.ptr, @syncs.last[TARGET_ARG]
  end

  private

  def sync_args(sprite)
    @syncs.clear
    sprite.sync_to_native
    assert_equal 1, @syncs.size
    @syncs[0]
  end

  def assert_rejected(pattern)
    before = @syncs.size
    err = assert_raises(TypeError) { yield }
    assert_match pattern, err.message
    assert_equal before, @syncs.size, '不正な型はネイティブに同期しないこと'
  end

  def stub_singleton(obj, name, &blk)
    @originals << [obj, name, obj.method(name)]
    obj.define_singleton_method(name, &blk)
  end

  def fake(klass, addr)
    o = klass.allocate
    o.instance_variable_set(:@ptr, FFI::Pointer.new(addr))
    o
  end
end
