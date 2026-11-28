# test/unit/test_draw_option_nil_unit.rb - 描画オプションの nil 解釈テスト（ウィンドウ不要）
#
# 目的: 描画オプションに nil を渡したときの解釈を Window と RenderTarget で
#   揃える回帰テスト。DXRuby はオプション値が nil のキーを「省略」と
#   同じに扱う (alpha: nil => 255)。修正前の RenderTarget は key? で判定して
#   いたため alpha: nil => 0（透明）、center_x: nil + centerx: 5 => 5 を無視、
#   scale_x: nil => 0.0 になるなど Window と結果が食い違っていた。
#
# 方法: ネイティブ描画関数をスタブに差し替え、FFI に渡ったオプション由来の
#   引数を比較する。ウィンドウ・GL コンテキストは生成しない。
#
# 実行方法: ruby -Ilib test/unit/test_draw_option_nil_unit.rb (rake test に自動収録)

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_DRAW_OPTION_LOADED = true
rescue LoadError
  DXRUBY_DRAW_OPTION_LOADED = false
end

class TestDrawOptionNilUnit < Minitest::Test
  RT_W = 40
  RT_H = 30

  # [関数名, オプション由来引数の範囲]（先頭の座標・ポインタ・文字列は除く）
  WINDOW_FUNCS = {
    draw_image_ex_c: 3..11, window_draw_rendertarget_ex: 3..11,
    draw_font: 4..5, draw_font_ex: 4..11,
    draw_morph: 9..13, window_draw_morph_rt: 9..13,
  }.freeze
  RT_FUNCS = {
    rendertarget_draw_image_ex_c: 4..12, rendertarget_draw_rendertarget_ex: 4..12,
    rendertarget_draw_font: 5..6, rendertarget_draw_font_ex: 5..12,
    rendertarget_draw_morph: 10..14, rendertarget_draw_morph_rt: 10..14,
  }.freeze

  DRAW_EX_NIL = {
    z: nil, angle: nil, scale_x: nil, scale_y: nil, center_x: nil, center_y: nil,
    alpha: nil, blend: nil, color: nil, shader: nil,
  }.freeze
  FONT_EX_NIL = {
    z: nil, color: nil, edge_width: nil, edge_color: nil,
    shadow_x: nil, shadow_y: nil, shadow_color: nil,
  }.freeze
  MORPH_NIL = { z: nil, dividex: nil, dividey: nil, alpha: nil, blend: nil }.freeze
  MORPH = [0, 0, 10, 0, 10, 10, 0, 10].freeze

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_DRAW_OPTION_LOADED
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
    stub_singleton(DXRubyGL, :font_is_disposed) { |_ptr| 0 }
    calls = @calls
    WINDOW_FUNCS.merge(RT_FUNCS).each_key do |fn|
      stub_singleton(DXRubyGL, fn) { |*args| calls << [fn, args]; nil }
    end
    @target = fake(DXRuby::RenderTarget, 0xC000)
    @rt = fake(DXRuby::RenderTarget, 0xA000)
    @img = fake(DXRuby::Image, 0xB000)
    @font = fake(DXRuby::Font, 0xD000)
  end

  def teardown
    (@originals || []).reverse_each do |obj, name, orig|
      obj.define_singleton_method(name, orig)
    end
    # 偽 RT の keep-alive 登録を外す（後続テストの release_queued_refs が
    # 偽ポインタで rendertarget_pending_count を呼ばないように）
    @target&.instance_variable_set(:@_queued_refs, nil)
    if DXRUBY_DRAW_OPTION_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  # --- RenderTarget: nil は省略と同じ ---

  def test_rt_draw_ex_image_nil_options_equal_defaults
    assert_equal rt_args { @target.draw_ex(1, 2, @img) },
                 rt_args { @target.draw_ex(1, 2, @img, DRAW_EX_NIL) }
  end

  def test_rt_draw_ex_rendertarget_nil_options_equal_defaults
    assert_equal rt_args { @target.draw_ex(1, 2, @rt) },
                 rt_args { @target.draw_ex(1, 2, @rt, DRAW_EX_NIL) }
  end

  def test_rt_draw_ex_alpha_nil_is_opaque
    args = rt_args { @target.draw_ex(0, 0, @img, alpha: nil, scale_x: nil) }
    assert_equal 1.0, args[1], 'scale_x: nil => 1.0（0.0 ではない）'
    assert_equal 255, args[5], 'alpha: nil => 255（0 ではない）'
  end

  def test_rt_draw_ex_nil_canonical_key_falls_back_to_alias
    args = rt_args { @target.draw_ex(0, 0, @img, center_x: nil, centerx: 5, scale_y: nil, scaley: 3) }
    assert_equal 5.0, args[3]
    assert_equal 3.0, args[2]
  end

  def test_rt_draw_ex_explicit_values_kept
    args = rt_args do
      @target.draw_ex(0, 0, @img, alpha: 0, angle: 0, scale_x: 0, center_x: 0, center_y: 0, z: -1)
    end
    assert_equal [0.0, 0.0, 1.0, 0.0, 0.0, 0], args[0, 6], '0 は nil ではないので既定値にしない'
    assert_equal(-1.0, args[8])
  end

  def test_rt_draw_font_nil_options_equal_defaults
    assert_equal rt_args { @target.draw_font(0, 0, 'a', @font) },
                 rt_args { @target.draw_font(0, 0, 'a', @font, z: nil, color: nil) }
  end

  def test_rt_draw_font_ex_nil_options_equal_defaults
    assert_equal rt_args { @target.draw_font_ex(0, 0, 'a', @font) },
                 rt_args { @target.draw_font_ex(0, 0, 'a', @font, FONT_EX_NIL) }
  end

  def test_rt_draw_font_ex_edge_width_nil_uses_edge_flag
    args = rt_args { @target.draw_font_ex(0, 0, 'a', @font, edge: true, edge_width: nil) }
    assert_equal 2, args[1]
  end

  def test_rt_draw_morph_nil_options_equal_defaults
    [@img, @rt].each do |src|
      assert_equal rt_args { @target.draw_morph(*MORPH, src) },
                   rt_args { @target.draw_morph(*MORPH, src, MORPH_NIL) }
    end
  end

  def test_rt_draw_morph_nil_canonical_key_falls_back_to_alias
    args = rt_args { @target.draw_morph(*MORPH, @img, dividex: nil, divide_x: 4) }
    assert_equal 4, args[0]
  end

  # --- Window と RenderTarget で同じ解釈 ---

  def test_draw_ex_window_and_rt_agree_on_nil
    [DRAW_EX_NIL, { alpha: nil, center_x: nil, centerx: 3 }, { scale_y: nil, scaley: 2, z: nil }].each do |opt|
      [@img, @rt].each do |src|
        assert_equal window_args { DXRuby::Window.draw_ex(0, 0, src, opt) },
                     rt_args { @target.draw_ex(0, 0, src, opt) },
                     "option=#{opt.inspect} src=#{src.class}"
      end
    end
  end

  def test_draw_font_window_and_rt_agree_on_nil
    assert_equal window_args { DXRuby::Window.draw_font(0, 0, 'a', @font, z: nil, color: nil) },
                 rt_args { @target.draw_font(0, 0, 'a', @font, z: nil, color: nil) }
    assert_equal window_args { DXRuby::Window.draw_font_ex(0, 0, 'a', @font, FONT_EX_NIL) },
                 rt_args { @target.draw_font_ex(0, 0, 'a', @font, FONT_EX_NIL) }
  end

  def test_draw_morph_window_and_rt_agree_on_nil
    [@img, @rt].each do |src|
      assert_equal window_args { DXRuby::Window.draw_morph(*MORPH, src, MORPH_NIL) },
                   rt_args { @target.draw_morph(*MORPH, src, MORPH_NIL) }
    end
  end

  # --- :offset_sync（(x, y) が画像の左上ではなく center の位置を指す） ---
  # RenderTarget#draw_ex と同じく Window.draw_ex でも有効であること。
  # Sprite はシェーダ付き描画を draw_ex 経由で行うため、Window で無視されると
  # offset_sync = true のシェーダ付きスプライトだけ位置がずれる。

  def xy_of(&blk)
    @calls.clear
    blk.call
    assert_equal 1, @calls.size, "draw calls: #{@calls.map(&:first).inspect}"
    fn, args = @calls[0]
    fn.to_s.start_with?('rendertarget_') ? args[1, 2] : args[0, 2]
  end

  def test_window_draw_ex_offset_sync_shifts_by_center
    assert_equal [100, 50], xy_of { DXRuby::Window.draw_ex(100, 50, @img, offset_sync: false) }
    # 中心省略時は画像の中心 (16x16 => 8, 8)
    assert_equal [92, 42], xy_of { DXRuby::Window.draw_ex(100, 50, @img, offset_sync: true) }
    assert_equal [97, 46], xy_of { DXRuby::Window.draw_ex(100, 50, @img, offset_sync: true, center_x: 3, center_y: 4) }
    # RenderTarget ソース (40x30 => 20, 15)
    assert_equal [80, 35], xy_of { DXRuby::Window.draw_ex(100, 50, @rt, offset_sync: true) }
  end

  def test_window_draw_ex_offset_sync_matches_rendertarget
    [{ offset_sync: true }, { offset_sync: true, center_x: 2, centery: 5 }, { offset_sync: nil }].each do |opt|
      [@img, @rt].each do |src|
        assert_equal xy_of { @target.draw_ex(10, 20, src, opt) },
                     xy_of { DXRuby::Window.draw_ex(10, 20, src, opt) }, "#{opt.inspect} #{src.class}"
      end
    end
  end

  def test_window_draw_ex_offset_sync_applies_to_shader_path
    calls = @calls
    %i[window_draw_shader_ex_image rendertarget_draw_shader_ex_image].each do |fn|
      stub_singleton(DXRubyGL, fn) { |*args| calls << [fn, args]; nil }
    end
    stub_singleton(DXRuby, :_check_shader!) { |sh| sh }
    stub_singleton(DXRuby::NativeLifetime, :shader_refs) { |_sh| [] }
    shader = Object.new
    def shader._apply_to_native; end
    core = fake(DXRuby::Shader::Core, 0xE000)
    shader.define_singleton_method(:core) { core }
    assert_equal [92, 42], xy_of { DXRuby::Window.draw_ex(100, 50, @img, offset_sync: true, shader: shader) }
    assert_equal xy_of { @target.draw_ex(100, 50, @img, offset_sync: true, shader: shader) },
                 xy_of { DXRuby::Window.draw_ex(100, 50, @img, offset_sync: true, shader: shader) }
  end

  private

  def rt_args(&blk)
    option_args(RT_FUNCS, &blk)
  end

  def window_args(&blk)
    option_args(WINDOW_FUNCS, &blk)
  end

  # ブロック内でちょうど1回呼ばれた描画関数のオプション由来引数
  def option_args(funcs)
    @calls.clear
    yield
    assert_equal 1, @calls.size, "draw calls: #{@calls.map(&:first).inspect}"
    fn, args = @calls[0]
    assert funcs.key?(fn), "unexpected func #{fn}"
    args[funcs[fn]]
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
