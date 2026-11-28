# test/unit/test_native_lifetime_unit.rb - ネイティブオブジェクトのGC解放機構テスト（ウィンドウ不要）
#
# 目的: H2 (GC で native オブジェクトが解放されない) 修正の回帰ゲート。
#   DXRuby::NativeLifetime の以下の契約を window-less で固定する:
#   - track したオブジェクトが GC されると解放キューに積まれ、
#     release_pending で指定の *_free が正しいアドレスで呼ばれる
#   - forget 済み / dup したコピーは解放しない (二重解放防止)
#   - retain した参照は描画先キューが空になるまで保持される
#   - shutdown! 以降はネイティブ解放しない
#   実際の GL オブジェクトの解放は test_lazy_unit.rb (rake test:all) で確認する。
#
# 実行方法: ruby -Ilib test/unit/test_native_lifetime_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_LIFETIME_LOADED = true
rescue LoadError
  DXRUBY_LIFETIME_LOADED = false
end

class TestNativeLifetimeUnit < Minitest::Test
  # FFI ポインタを持つだけのダミー所有者
  class FakeOwner
    include DXRuby::NativeLifetime::SharedCopy if DXRUBY_LIFETIME_LOADED
    attr_reader :ptr

    def initialize(addr)
      @ptr = FFI::Pointer.new(addr)
    end
  end

  NL = DXRUBY_LIFETIME_LOADED ? DXRuby::NativeLifetime : nil

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_LIFETIME_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    @freed = []
    @originals = []
    freed = @freed
    DXRubyGL.define_singleton_method(:fake_free) { |p| freed << p.address; nil }
    NL.release_pending # 他テストの残りを捨てる (fake_free 以外は積まれない前提)
    @freed.clear
  end

  def teardown
    return unless DXRUBY_LIFETIME_LOADED
    @originals.reverse_each { |obj, name, orig| obj.define_singleton_method(name, orig) }
    NL.instance_variable_set(:@enabled, true)
    NL.release_pending
    DXRubyGL.singleton_class.send(:remove_method, :fake_free) if DXRubyGL.respond_to?(:fake_free)
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  # --- bindings ---

  def test_ffi_lifetime_bindings_exist
    %i[
      image_free rendertarget_free font_free sprite_free shader_core_free
      rendertarget_pending_count window_pending_count debug_live_count
    ].each do |fn|
      assert_respond_to DXRubyGL, fn, "DXRubyGL.#{fn} がattachされていること"
    end
    assert_equal(-1, DXRubyGL.debug_live_count(99), '範囲外 kind は -1')
    DXRuby::NativeLifetime::LIVE_KINDS.each_key do |kind|
      assert_operator NL.live_count(kind), :>=, 0
    end
  end

  # --- finalizer -> deferred release ---

  def test_finalizer_enqueues_and_release_calls_free_with_address
    fin = NL.send(:_finalizer, :fake_free, [0x1230], NL.instance_variable_get(:@queue))
    fin.call
    fin.call # 2回目は no-op (cell がクリア済み)
    assert_equal 1, NL.pending_count
    assert_equal 1, NL.release_pending
    assert_equal [0x1230], @freed
    assert_equal 0, NL.pending_count
  end

  def test_gc_of_tracked_objects_enqueues_release
    n = 100
    # 別スレッドで生成して保守的スタック走査に掴まれにくくする
    Thread.new { n.times { |i| NL.track(FakeOwner.new(0x10000 + i * 16), :fake_free) } }.join
    3.times { GC.start(full_mark: true, immediate_sweep: true) }
    NL.release_pending
    # 他テストのダミー所有者が同時に回収されることがあるため範囲で数える
    mine = @freed.select { |a| a >= 0x10000 && a < 0x10000 + n * 16 }
    assert_operator mine.size, :>, n / 2, 'GC された所有者の大半が解放されること'
    assert_equal @freed.uniq.size, @freed.size, '同じアドレスを二重に解放しないこと'
  end

  def test_track_is_idempotent
    o = FakeOwner.new(0x2000)
    NL.track(o, :fake_free)
    cell = o.instance_variable_get(:@_native_cell)
    NL.track(o, :fake_free)
    assert_same cell, o.instance_variable_get(:@_native_cell)
  end

  def test_null_pointer_is_not_tracked
    o = FakeOwner.new(0)
    NL.track(o, :fake_free)
    assert_nil o.instance_variable_get(:@_native_cell)
  end

  def test_forget_makes_finalizer_noop
    o = FakeOwner.new(0x3000)
    NL.track(o, :fake_free)
    cell = o.instance_variable_get(:@_native_cell)
    NL.forget(o)
    NL.send(:_finalizer, :fake_free, cell, NL.instance_variable_get(:@queue)).call
    assert_equal 0, NL.release_pending
    assert_empty @freed
  end

  def test_shared_copy_never_frees_and_keeps_owner
    orig = FakeOwner.new(0x4000)
    NL.track(orig, :fake_free)
    copy = orig.dup
    assert_same orig, copy.instance_variable_get(:@_native_owner)
    Thread.new { 50.times { orig.dup } }.join
    3.times { GC.start(full_mark: true, immediate_sweep: true) }
    NL.release_pending
    refute_includes @freed, 0x4000, 'コピーの GC で元のポインタを解放しないこと'
    assert_same orig.ptr, copy.ptr
  end

  def test_shutdown_disables_release
    NL.send(:_finalizer, :fake_free, [0x5000], NL.instance_variable_get(:@queue)).call
    NL.shutdown! # 積まれていた分は解放してから無効化
    assert_equal [0x5000], @freed
    refute NL.enabled?
    NL.send(:_finalizer, :fake_free, [0x5010], NL.instance_variable_get(:@queue)).call
    assert_equal 0, NL.release_pending
    assert_equal [0x5000], @freed
  end

  # --- keep-alive for queued pictures ---

  def test_retain_holds_until_rendertarget_queue_drained
    pending = 2
    stub(DXRubyGL, :rendertarget_pending_count) { |_p| pending }
    stub(DXRubyGL, :rendertarget_is_disposed) { |_p| 0 }
    rt = DXRuby::RenderTarget.allocate
    rt.instance_variable_set(:@ptr, FFI::Pointer.new(0x6000))
    src = Object.new
    NL.retain(rt, src, nil)
    refs = rt.instance_variable_get(:@_queued_refs)
    assert_equal [src], refs.keys, 'nil は保持しない'
    NL.release_queued_refs
    assert rt.instance_variable_get(:@_queued_refs), 'キューが残っている間は保持'
    pending = 0
    NL.release_queued_refs
    assert_nil rt.instance_variable_get(:@_queued_refs), 'キューが空になったら解放'
  end

  def test_retain_released_when_rendertarget_disposed
    stub(DXRubyGL, :rendertarget_pending_count) { |_p| 5 }
    stub(DXRubyGL, :rendertarget_is_disposed) { |_p| 1 }
    rt = DXRuby::RenderTarget.allocate
    rt.instance_variable_set(:@ptr, FFI::Pointer.new(0x6100))
    NL.retain(rt, Object.new)
    NL.release_queued_refs
    assert_nil rt.instance_variable_get(:@_queued_refs)
  end

  def test_retain_on_window_uses_window_queue
    pending = 1
    stub(DXRubyGL, :window_pending_count) { pending }
    saved = DXRuby::Window.instance_variable_get(:@_queued_refs)
    begin
      DXRuby::Window.instance_variable_set(:@_queued_refs, nil)
      NL.retain(DXRuby::Window, :a, :a, :b)
      assert_equal %i[a b], DXRuby::Window.instance_variable_get(:@_queued_refs).keys
      NL.release_queued_refs
      refute_nil DXRuby::Window.instance_variable_get(:@_queued_refs)
      pending = 0
      NL.release_queued_refs
      assert_nil DXRuby::Window.instance_variable_get(:@_queued_refs)
    ensure
      DXRuby::Window.instance_variable_set(:@_queued_refs, saved)
    end
  end

  # --- wiring (shape) ---

  def test_classes_with_shared_pointer_copy_semantics
    [DXRuby::RenderTarget, DXRuby::Font, DXRuby::Shader::Core].each do |k|
      assert_includes k.ancestors, DXRuby::NativeLifetime::SharedCopy, "#{k} は SharedCopy を include"
    end
    # Image / Sprite は initialize_copy で実体を複製する (SharedCopy ではない)。
    # Sprite は dispose がネイティブを即 delete するため、共有するとコピーが
    # 解放済みポインタを持つことになる (test_sprite_unit の dup テスト参照)
    [DXRuby::Image, DXRuby::Sprite].each do |k|
      refute_includes k.ancestors, DXRuby::NativeLifetime::SharedCopy
    end
  end

  def test_shader_texture_values_lists_only_textures
    core = DXRuby::Shader::Core.allocate
    core.instance_variable_set(:@param_types, { 'tex' => :texture, 'f' => :float, 'u' => :texture })
    stub(DXRubyGL, :shader_core_is_disposed) { |_p| 0 }
    shader = DXRuby::Shader.allocate
    img = DXRuby::Image.allocate
    shader.instance_variable_set(:@core, core)
    shader.instance_variable_set(:@params, { 'tex' => img, 'f' => 1.0, 'u' => nil })
    assert_equal [img], shader._texture_values
    assert_equal [shader, core, img], NL.shader_refs(shader)
  end

  private

  def stub(obj, name, &blk)
    @originals << [obj, name, obj.method(name)]
    obj.define_singleton_method(name, &blk)
  end
end
