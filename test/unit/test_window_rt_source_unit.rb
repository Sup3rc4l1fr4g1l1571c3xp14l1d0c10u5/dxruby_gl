# test/unit/test_window_rt_source_unit.rb - Window描画のRenderTargetソース経路テスト（ウィンドウ不要）
#
# 目的: Window.draw_ex / draw_morph / draw_tile / draw_scale / draw_rot に
#   RenderTarget を渡したとき、
#   RenderTarget* が Image 専用のネイティブ関数 (draw_image_ex_c / draw_morph /
#   draw_tile) に渡されない（型混同による未定義動作）ことを固定する回帰ゲート。
#
# 方法: ネイティブ呼び出しをすべてスタブに差し替え、どの FFI 関数がどの引数で
#   呼ばれたかを記録して検証する。ウィンドウ・GL コンテキストは生成しない。
#   実描画の結果は test_lazy_unit.rb (rake test:all) のスモークテストで確認する。
#
# 実行方法: ruby -Ilib test/unit/test_window_rt_source_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_WINDOW_RT_LOADED = true
rescue LoadError
  DXRUBY_WINDOW_RT_LOADED = false
end

class TestWindowRtSourceUnit < Minitest::Test
  RT_W = 40
  RT_H = 30

  # Image 専用 / RT 専用の描画関数（記録対象）
  DRAW_FUNCS = %i[
    draw_image_ex_c window_draw_rendertarget_ex
    draw_morph window_draw_morph_rt
    draw_tile
    draw_rendertarget_image
    draw_image_scale draw_image_scale_c draw_image_rot draw_image_rot_c
  ].freeze

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_WINDOW_RT_LOADED
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    @calls = []
    @originals = []
    stub_singleton(DXRuby::Window, :_ensure_initialized) { nil }
    stub_singleton(DXRubyGL, :rendertarget_is_disposed) { |_ptr| 0 }
    stub_singleton(DXRubyGL, :rendertarget_get_width) { |_ptr| RT_W }
    stub_singleton(DXRubyGL, :rendertarget_get_height) { |_ptr| RT_H }
    stub_singleton(DXRubyGL, :image_is_disposed) { |_ptr| 0 }
    stub_singleton(DXRubyGL, :image_get_width) { |_ptr| 16 }
    stub_singleton(DXRubyGL, :image_get_height) { |_ptr| 16 }
    calls = @calls
    DRAW_FUNCS.each do |fn|
      stub_singleton(DXRubyGL, fn) { |*args| calls << [fn, args]; nil }
    end
    @rt = fake(DXRuby::RenderTarget, 0xA000)
    @img = fake(DXRuby::Image, 0xB000)
  end

  def teardown
    (@originals || []).reverse_each do |obj, name, orig|
      obj.define_singleton_method(name, orig)
    end
    if DXRUBY_WINDOW_RT_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  # --- bindings ---

  def test_ffi_window_rt_bindings_exist
    # setup のスタブではなく attach 済みであることを確認する
    %i[window_draw_rendertarget_ex window_draw_morph_rt].each do |fn|
      orig = @originals.find { |_o, n, _m| n == fn }
      assert orig, "DXRubyGL.#{fn} が attach されていること"
      assert_equal DXRubyGL, orig[2].receiver
    end
  end

  # --- draw_ex ---

  def test_draw_ex_rt_routes_to_rendertarget_path
    DXRuby::Window.draw_ex(10, 20, @rt, angle: 45, scale_x: 2, alpha: 128, z: 3)
    assert_equal [:window_draw_rendertarget_ex], called_funcs
    args = @calls[0][1]
    assert_equal [10, 20, @rt.ptr], args[0, 3]
    assert_equal [45.0, 2.0, 1.0], args[3, 3]
    # 中心省略時は RT の中心 (RenderTarget#draw_ex と同じ)
    assert_equal [RT_W / 2.0, RT_H / 2.0], args[6, 2]
    assert_equal [128, 0, 0xFFFFFFFF, 3.0], args[8, 4]
  end

  def test_draw_ex_rt_explicit_center_kept
    DXRuby::Window.draw_ex(0, 0, @rt, center_x: 0, centery: -5)
    args = @calls[0][1]
    assert_equal [0.0, -5.0], args[6, 2]
  end

  def test_draw_ex_image_still_uses_image_path
    DXRuby::Window.draw_ex(1, 2, @img, angle: 10)
    assert_equal [:draw_image_ex_c], called_funcs
    args = @calls[0][1]
    assert_equal @img.ptr, args[2]
    assert_equal [-1.0, -1.0], args[6, 2]
  end

  # --- draw_morph ---

  def test_draw_morph_rt_routes_to_rendertarget_path
    DXRuby::Window.draw_morph(0, 0, 10, 0, 10, 10, 0, 10, @rt, alpha: 200, z: 1)
    assert_equal [:window_draw_morph_rt], called_funcs
    args = @calls[0][1]
    assert_equal @rt.ptr, args[8]
    assert_equal [1, 1, 200, 0, 1.0], args[9, 5]
  end

  def test_draw_morph_image_still_uses_image_path
    DXRuby::Window.draw_morph(0, 0, 10, 0, 10, 10, 0, 10, @img)
    assert_equal [:draw_morph], called_funcs
    assert_equal @img.ptr, @calls[0][1][8]
  end

  # --- draw_scale / draw_rot (RenderTarget の拡縮・回転が無視されないこと) ---

  def test_draw_scale_rt_applies_scale
    DXRuby::Window.draw_scale(10, 20, @rt, 2, 0.5, nil, nil, 4)
    assert_equal [:window_draw_rendertarget_ex], called_funcs
    args = @calls[0][1]
    assert_equal [10, 20, @rt.ptr], args[0, 3]
    assert_equal [0.0, 2.0, 0.5], args[3, 3]
    assert_equal [RT_W / 2.0, RT_H / 2.0], args[6, 2], '中心省略時は RT の中心'
    assert_equal [255, 0, 0xFFFFFFFF, 4.0], args[8, 4]
  end

  def test_draw_scale_rt_explicit_center
    DXRuby::Window.draw_scale(0, 0, @rt, 3, 3, 0, 7)
    assert_equal [3.0, 3.0, 0.0, 7.0], @calls[0][1][4, 4]
  end

  def test_draw_rot_rt_applies_angle
    DXRuby::Window.draw_rot(5, 6, @rt, 90, nil, nil, 2)
    assert_equal [:window_draw_rendertarget_ex], called_funcs
    args = @calls[0][1]
    assert_equal [5, 6, @rt.ptr], args[0, 3]
    assert_equal [90.0, 1.0, 1.0], args[3, 3]
    assert_equal [RT_W / 2.0, RT_H / 2.0], args[6, 2]
    assert_equal 2.0, args[11]
  end

  def test_draw_rot_rt_explicit_center
    DXRuby::Window.draw_rot(0, 0, @rt, 45, 1, 2)
    assert_equal [45.0, 1.0, 1.0, 1.0, 2.0], @calls[0][1][3, 5]
  end

  def test_draw_scale_and_rot_image_unchanged
    DXRuby::Window.draw_scale(0, 0, @img, 2, 2)
    DXRuby::Window.draw_scale(0, 0, @img, 2, 2, 1, 1)
    DXRuby::Window.draw_rot(0, 0, @img, 30)
    DXRuby::Window.draw_rot(0, 0, @img, 30, 1, 1)
    assert_equal %i[draw_image_scale draw_image_scale_c draw_image_rot draw_image_rot_c], called_funcs
  end

  # --- draw_tile ---

  def test_draw_tile_rejects_rendertarget
    assert_raises(TypeError) do
      DXRuby::Window.draw_tile(0, 0, [[0]], [@rt], 0, 0, 1, 1)
    end
    assert_raises(TypeError) do
      DXRuby::Window.draw_tile(0, 0, [[0, 1]], [[@img, @rt]], 0, 0, 2, 1)
    end
    assert_empty @calls, 'ネイティブ描画は呼ばれないこと'
  end

  def test_draw_tile_images_still_draw
    DXRuby::Window.draw_tile(0, 0, [[0, nil]], [@img, nil], 0, 0, 2, 1)
    assert_equal [:draw_tile], called_funcs
  end

  private

  def called_funcs
    @calls.map(&:first)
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
