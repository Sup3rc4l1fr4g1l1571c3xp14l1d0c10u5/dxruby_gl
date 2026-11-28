# test/unit/test_lazy_unit.rb - 遅延VRAM転送（lazy upload）の単体テスト（自動）

# 実行方法:
#   ruby -Ilib test/unit/test_lazy_unit.rb
#
# 方針: 遅延転送の正当性（CPUミラーが正本であること、共有ビューの一貫性、
#   描画前後での画素不変性）を自動検証する。キー操作は不要で自動終了する。
#
# 注意1: 他の *_unit.rb と異なり GL コンテキストが必要なため、
#   ウィンドウを自動生成・終了する（テクスチャ生成に GL を要するため）。
#   対話操作は一切行わない。詳細は doc/lazy_render.md を参照。
# 注意2: DXRubyGL の FFI バインディングをロードするため、
#   ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'
require 'tmpdir'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_LAZY_LOADED = true
rescue LoadError
  DXRUBY_LAZY_LOADED = false
end

class TestLazyUnit < Minitest::Test
  def self.ensure_window
    return if defined?(@@lazy_window_ready) && @@lazy_window_ready
    DXRuby::Window.create(320, 240, 'lazy-unit')
    @@lazy_window_ready = true
  end

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_LAZY_LOADED
    self.class.ensure_window
  end

  # ----------------------------------------------------------
  # 基本: 新規画像は透明、fill/get が一致する
  # ----------------------------------------------------------

  def test_new_default_transparent
    img = Image.new(8, 6)
    assert_equal [0, 0, 0, 0], img[0, 0]
    img.dispose
  end

  def test_fill_and_get_pixel
    img = Image.new(8, 6)
    img.fill([10, 20, 30])
    assert_equal [255, 10, 20, 30], img[0, 0]
    assert_equal [255, 10, 20, 30], img[7, 5]
    img.dispose
  end

  def test_set_pixel_isolated
    img = Image.new(8, 6)
    img.fill([10, 20, 30])
    img[2, 1] = [255, 0, 0]
    assert_equal [255, 255, 0, 0], img[2, 1]
    assert_equal [255, 10, 20, 30], img[0, 0]
    img.dispose
  end

  # ----------------------------------------------------------
  # 連続書き換え（転送なしで合体されるパターン）の正当性
  # ----------------------------------------------------------

  def test_continuous_writes
    img = Image.new(16, 16)
    img.fill([0, 0, 0])
    10.times { |i| img.line(0, i, 15, i, [i * 10, 0, 0]) }
    assert_equal [255, 50, 0, 0], img[0, 5]
    img.box_fill(2, 2, 5, 5, [0, 255, 0])
    assert_equal [255, 0, 255, 0], img[3, 3]
    img.circle_fill(12, 12, 2, [0, 0, 255])
    assert_equal [255, 0, 0, 255], img[12, 12]
    img.triangle_fill(0, 15, 7, 15, 0, 8, [255, 255, 0])
    assert_equal [255, 255, 255, 0], img[1, 14]
    img.dispose
  end

  def test_box_and_circle_outline
    img = Image.new(16, 16)
    img.fill([0, 0, 0])
    img.box(2, 2, 6, 6, [255, 0, 0])
    assert_equal [255, 255, 0, 0], img[2, 2]
    assert_equal [255, 0, 0, 0], img[4, 4]
    img.circle(11, 11, 3, [0, 0, 255])
    assert_equal [255, 0, 0, 255], img[14, 11]
    img.dispose
  end

  # ----------------------------------------------------------
  # deep copy と共有ビューの意味論
  # ----------------------------------------------------------

  def test_deep_slice_independent
    base = Image.new(8, 6)
    base.fill([1, 2, 3])
    view = base.slice(2, 1, 4, 3)
    view[0, 0] = [9, 9, 9]
    assert_equal [255, 1, 2, 3], base[2, 1]
    assert_equal [255, 9, 9, 9], view[0, 0]
    view.dispose
    base.dispose
  end

  def test_shared_slice_coherent
    base = Image.new(8, 6)
    base.fill([1, 2, 3])
    tiles = base.slice_tiles(2, 2, true)
    assert_equal 4, tiles.length
    t00 = tiles[0]
    t00[0, 0] = [9, 9, 9]
    assert_equal [255, 9, 9, 9], base[0, 0]
    base[1, 1] = [7, 7, 7]
    assert_equal [255, 7, 7, 7], t00[1, 1]
    tiles.each(&:dispose)
    base.dispose
  end

  def test_shared_survives_base_dispose
    base = Image.new(8, 6)
    base.fill([1, 2, 3])
    tiles = base.slice_tiles(2, 2, true)
    t00 = tiles[0]
    base.dispose
    assert_equal [255, 1, 2, 3], t00[0, 0]
    tiles.each(&:dispose)
  end

  # ----------------------------------------------------------
  # ブリット系（copy_rect / draw）
  # ----------------------------------------------------------

  def test_copy_rect
    src = Image.new(4, 4)
    src.fill([100, 100, 100])
    src[1, 1] = [200, 0, 0]
    dst = Image.new(6, 6)
    dst.fill([0, 0, 0])
    dst.copy_rect(2, 2, src)
    assert_equal [255, 200, 0, 0], dst[3, 3]
    assert_equal [255, 0, 0, 0], dst[0, 0]
    src.dispose
    dst.dispose
  end

  def test_draw_blit
    src = Image.new(4, 4)
    src.fill([100, 100, 100])
    src[1, 1] = [200, 0, 0]
    dst = Image.new(6, 6)
    dst.fill([0, 0, 0])
    dst.draw(1, 1, src)
    assert_equal [255, 200, 0, 0], dst[2, 2]
    src.dispose
    dst.dispose
  end

  def test_draw_blend_alpha
    # 半透明合成パス（CPUブレンド）の回帰用。既存の期待値と一致すること。
    c = Image.new(8, 8, [255, 0, 0, 255])
    src = Image.new(2, 2, [128, 255, 255, 255])
    c.draw(0, 0, src, 0, 0, 2, 2)
    assert_equal 255, c[0, 0][0]
    src.dispose
    c.dispose
  end

  # ----------------------------------------------------------
  # 色変換系（CPU 化した関数の回帰）
  # ----------------------------------------------------------

  def test_set_color_key
    k = Image.new(2, 2, [255, 255, 0, 0])
    k.set_color_key([255, 0, 0])
    assert_equal [0, 255, 0, 0], k[0, 0]
    k.dispose
  end

  def test_flush_rgb_keeps_alpha
    t = Image.new(2, 2, [128, 10, 20, 30])
    assert_equal [128, 255, 0, 0], t.flush([255, 0, 0])[0, 0]
    t.dispose
  end

  # ----------------------------------------------------------
  # 保存（共有ビューの切り出し保存の回帰）
  # ----------------------------------------------------------

  def test_shared_view_save_roundtrip
    base = Image.new(8, 6)
    base.fill([1, 2, 3])
    tiles = base.slice_tiles(2, 2, true)
    Dir.mktmpdir do |dir|
      p1 = File.join(dir, 'lazy_view.png')
      tiles[0].save(p1)
      loaded = Image.load(p1)
      assert_equal [4, 3], [loaded.width, loaded.height]
      assert_equal [255, 1, 2, 3], loaded[0, 0]
      loaded.dispose
    end
    tiles.each(&:dispose)
    base.dispose
  end

  # ----------------------------------------------------------
  # GPU 同期：描画を挟んでも CPU 内容が保たれる
  # ----------------------------------------------------------

  def test_draw_to_window_keeps_cpu_intact
    img = Image.new(16, 16)
    img.fill([0, 0, 0])
    img.box_fill(2, 2, 5, 5, [0, 255, 0])
    frames = 0
    Window.loop do
      Window.draw(0, 0, img)
      Window.draw_ex(50, 50, img, { angle: 30, scale_x: 1.5, scale_y: 1.5 })
      frames += 1
      break if frames >= 3
    end
    assert_equal 3, frames
    assert_equal [255, 0, 255, 0], img[3, 3]
    img.dispose
  end

  # H1 regression: RenderTarget sources take the RT-specific native paths
  # (window_draw_rendertarget_ex / window_draw_morph_rt) and the RT stays usable.
  def test_window_draw_ex_and_morph_with_rendertarget
    rt = RenderTarget.new(32, 32, [255, 0, 128, 255])
    rt.draw_box_fill(0, 0, 15, 15, [255, 255, 0, 0])
    frames = 0
    Window.loop do
      Window.draw_ex(40, 40, rt, angle: 30, scale_x: 1.5, alpha: 200)
      Window.draw_ex(80, 40, rt, center_x: 0, center_y: 0, blend: :add)
      Window.draw_morph(0, 100, 32, 100, 32, 132, 0, 132, rt, dividex: 2, dividey: 2)
      Window.draw_scale(120, 40, rt, 2, 0.5)        # RenderTarget の拡縮
      Window.draw_rot(160, 40, rt, 45, 0, 0, 1)     # RenderTarget の回転
      frames += 1
      break if frames >= 3
    end
    assert_equal 3, frames
    back = rt.to_image
    assert_equal [255, 255, 0, 0], back[2, 2]
    assert_equal [255, 0, 128, 255], back[20, 20]
    back.dispose
    assert_raises(TypeError) { Window.draw_tile(0, 0, [[0]], [rt], 0, 0, 1, 1) }
    rt.dispose
  end

  def test_rendertarget_to_image
    img = Image.new(16, 16, [255, 40, 40, 40])
    rt = RenderTarget.new(64, 64)
    rt.draw(0, 0, img)
    back = rt.to_image
    assert_equal [64, 64], [back.width, back.height]
    img.dispose
    back.dispose
    rt.dispose
  end
end

# ----------------------------------------------------------
# dispose 後の操作の回帰テスト（問合せは非送出、命令は送出）
# ----------------------------------------------------------

class TestDisposedStrictUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_LAZY_LOADED
    TestLazyUnit.ensure_window
  end

  def test_image_queries_and_commands_raise_with_class_message
    img = Image.new(8, 8)
    img.dispose
    assert_equal true, img.disposed?
    assert_raises(DXRuby::DXRubyError) { img.width }
    assert_raises(DXRuby::DXRubyError) { img.height }
    assert_raises(DXRuby::DXRubyError) { img.get_pixel(0, 0) }
    assert_raises(DXRuby::DXRubyError) { img.set_pixel(0, 0, [255, 0, 0]) }
    assert_raises(DXRuby::DXRubyError) { img.fill([0, 0, 0]) }
    assert_raises(DXRuby::DXRubyError) { img.dispose }
    err = assert_raises(DXRuby::DXRubyError) { img.save('x.png') }
    assert_match(/disposed Image/, err.message)
  end

  def test_image_nil_result_now_raises
    img = Image.new(8, 8)
    img.dispose
    # slice/flush/change_hls は旧 nil 伝播ではなく送出する
    assert_raises(DXRuby::DXRubyError) { img.slice(0, 0, 4, 4) }
    assert_raises(DXRuby::DXRubyError) { img.flush([255, 0, 0]) }
  end

  def test_rendertarget_draw_rejects_disposed_image
    img = Image.new(8, 8)
    rt = RenderTarget.new(32, 32)
    img.dispose
    err = assert_raises(DXRuby::DXRubyError) { rt.draw(0, 0, img) }
    assert_match(/disposed Image/, err.message)
    assert_raises(TypeError) { rt.draw(0, 0, nil) }
    rt.dispose
    assert_raises(DXRuby::DXRubyError) { rt.width }
  end

  def test_window_draw_rejects_disposed_and_wrong_type
    img = Image.new(8, 8)
    img.dispose
    assert_raises(DXRuby::DXRubyError) { Window.draw(0, 0, img) }
    assert_raises(TypeError) { Window.draw(0, 0, nil) }
    assert_raises(TypeError) { Window.draw(0, 0, 'nope') }
    rt = RenderTarget.new(16, 16)
    assert_raises(TypeError) { Window.draw_alpha(0, 0, rt, 255) }
    rt.dispose
  end

  def test_window_draw_font_rejects_disposed_font
    font = Font.new(16)
    font.dispose
    assert_raises(DXRuby::DXRubyError) { Window.draw_font(0, 0, 'x', font) }
    assert_raises(TypeError) { Window.draw_font(0, 0, 'x', nil) }
  end

  def test_sprite_disposed_commands_raise_queries_do_not
    img = Image.new(8, 8)
    sp = Sprite.new(0, 0, img)
    assert_equal false, sp.disposed?
    assert_equal false, sp.vanished?
    sp.dispose
    assert_equal true, sp.disposed?
    assert_equal true, sp.vanished?
    assert_raises(DXRuby::DXRubyError) { sp.draw }
    assert_raises(DXRuby::DXRubyError) { sp.update }
    assert_raises(DXRuby::DXRubyError) { sp.vanish }
    assert_raises(DXRuby::DXRubyError) { sp.set_collision(0, 0) }
    assert_raises(DXRuby::DXRubyError) { sp.dispose }
    err = assert_raises(DXRuby::DXRubyError) { sp.sync_to_native }
    assert_match(/disposed Sprite/, err.message)
    img.dispose
  end

  def test_sprite_class_methods_skip_disposed
    img = Image.new(8, 8)
    live = Sprite.new(0, 0, img)
    dead = Sprite.new(10, 10, img)
    dead.dispose
    # 例外なく素通りし、dead は vanished 扱いで除去される
    Sprite.update([live, dead])
    Sprite.draw([live, dead])
    arr = [live, dead]
    Sprite.clean(arr)
    assert_equal [live], arr
    assert_equal false, live.collide?(dead)
    live.dispose
    img.dispose
  end

  def test_font_disposed_message_and_privacy
    font = Font.new(16)
    font.dispose
    err = assert_raises(DXRuby::DXRubyError) { font.get_width('x') }
    assert_match(/disposed Font/, err.message)
    assert_raises(DXRuby::DXRubyError) { font.size }
    assert_raises(NoMethodError) { font._check_disposed! }
  end
end

# 終了処理：miniaudio エンジンを停止しないままプロセス終了すると
# ハングするため（dxruby_gl.rb 末尾の at_exit コメント参照）、
# テスト実行後に必ず _shutdown（audio_shutdown＋window_shutdown）する。
# at_exit ハンドラはテスト実行より先に消費されてしまうため、
# Minitest.after_run（Minitest.run 内で exit 前に実行される）で行う。
Minitest.after_run do
  begin
    DXRuby::Window._shutdown if DXRUBY_LAZY_LOADED
  rescue StandardError
    nil
  end
end


# ----------------------------------------------------------
# H2: GC でネイティブオブジェクトを解放する (NativeLifetime)
#   - 参照を失った Image/RenderTarget/Font/Sprite/Shader::Core が
#     フレーム境界で実際に delete される (native live counter で確認)
#   - 描画キューに積まれたソースは GC されても描画まで生存する
# ----------------------------------------------------------

class TestNativeLifetimeGL < Minitest::Test
  NL = DXRUBY_LAZY_LOADED ? DXRuby::NativeLifetime : nil

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_LAZY_LOADED
    TestLazyUnit.ensure_window
    settle
  end

  # GC → 描画キュー消化 → 解放 を数回まわす
  def settle(frames = 2)
    3.times { GC.start(full_mark: true, immediate_sweep: true) }
    n = 0
    Window.loop do
      n += 1
      break if n >= frames
    end
    3.times { GC.start(full_mark: true, immediate_sweep: true) }
    NL.end_frame
  end

  # 独立スタックの Fiber で生成して保守的スタック走査に掴まれにくくする
  # (GL 呼び出しはメインスレッド限定のため Thread は使えない)
  def in_thread(&blk)
    Fiber.new(&blk).resume
  end

  def assert_released(kind, count, slack: count / 4)
    before = NL.live_count(kind)
    in_thread { yield }
    # 生成中の _ensure_initialized が他テストのゴミを解放し得るので下限にも余裕を持たせる
    assert_operator NL.live_count(kind), :>=, before + count - slack, "#{kind}: 生成直後は生存"
    settle
    assert_operator NL.live_count(kind), :<=, before + slack,
      "#{kind}: 参照を失った #{count} 個の大半が解放されること"
  end

  def test_unreferenced_images_are_freed
    assert_released(:image, 200) { 200.times { Image.new(16, 16, [255, 1, 2, 3]) } }
  end

  def test_disposed_and_derived_images_are_freed
    assert_released(:image, 120) do
      40.times do
        img = Image.new(8, 8)
        img.slice(0, 0, 4, 4)   # 派生 (deep copy)
        img.dup                 # initialize_copy
        img.dispose             # 明示 dispose 済みでも殻は GC で解放
      end
    end
  end

  def test_unreferenced_rendertargets_fonts_sprites_shaders_are_freed
    assert_released(:render_target, 30) { 30.times { RenderTarget.new(8, 8).to_image } }
    assert_released(:font, 10) { 10.times { Font.new(12) } }
    assert_released(:sprite, 100) { 100.times { Sprite.new(0, 0) } }
    glsl = "in vec2 vTexCoord; in vec4 vColor; out vec4 FragColor; uniform sampler2D tex0;\n" \
           "void main() { FragColor = texture(tex0, vTexCoord) * vColor; }"
    assert_released(:shader_core, 5) { 5.times { Shader::Core.new(glsl) } }
  end

  def test_disposed_sprite_is_not_freed_twice
    before = NL.live_count(:sprite)
    in_thread { 20.times { Sprite.new(0, 0).dispose } }
    assert_equal before, NL.live_count(:sprite), 'dispose で即 delete'
    settle # forget 済みなので二重 delete しない (クラッシュ・負のカウントにならない)
    assert_equal before, NL.live_count(:sprite)
  end

  def test_image_dup_copies_are_independent
    orig = Image.new(4, 4, [255, 200, 0, 0])
    assert_released(:image, 20) { 20.times { orig.dup } }
    assert_equal [255, 200, 0, 0], orig[1, 1], 'コピーの解放で元画像は壊れない'
    orig.dispose
  end

  def test_queued_source_survives_gc_until_rendered
    rt = RenderTarget.new(16, 16, [255, 0, 0, 0])
    addr = nil
    in_thread do
      src = Image.new(16, 16, [255, 0, 255, 0])
      addr = src.ptr.address
      rt.draw(0, 0, src) # キューに積むだけ (未描画)
    end
    3.times { GC.start(full_mark: true, immediate_sweep: true) }
    NL.end_frame # rt キュー未消化: src は保持され解放されない
    # 全体の生存数は他テストのゴミ回収と相殺され得るため、対象を直接確認する
    held = rt.instance_variable_get(:@_queued_refs)
    assert held && held.keys.any? { |o| o.is_a?(Image) && o.ptr.address == addr },
      '描画待ちのソースは描画先が保持する'
    pixel = nil
    in_thread { pixel = rt.to_image[8, 8] } # ここで rt のキューが描画される
    assert_equal [255, 0, 255, 0], pixel, '解放されずに描画されること'
    settle
    assert_nil rt.instance_variable_get(:@_queued_refs), '描画後は保持を解除する'
    rt.dispose
  end

  def test_window_queue_survives_gc_mid_frame
    frames = 0
    font = Font.new(12)
    Window.loop do
      in_thread do
        img = Image.new(32, 32, [255, 0, 0, 255])
        Window.draw(0, 0, img)
        Window.draw_ex(40, 0, img, angle: 10)
        Window.draw_tile(0, 40, [[0, 1], [1, 0]], [img, Image.new(32, 32, [255, 9, 9, 9])], 0, 0, 2, 2)
        Window.draw_font(0, 120, "GC", Font.new(12))
      end
      Window.draw_font(0, 140, "font", font)
      # 描画待ちのソースが GC 対象になっても描画まで生存すること
      3.times { GC.start(full_mark: true, immediate_sweep: true) }
      NL.release_pending
      frames += 1
      break if frames >= 3
    end
    assert_equal 3, frames
    font.dispose
  end

  # グリフキャッシュ (render_target.cpp) は Font* がキー。Font を破棄・解放したら
  # そのフォントの項目も消えること（残すと、解放後に同じアドレスへ確保された
  # 別の Font が古い字形で描画される）。
  def test_glyph_cache_is_purged_when_font_is_disposed
    rt = RenderTarget.new(64, 64, [255, 0, 0, 0])
    font = Font.new(20)
    before = DXRubyGL.debug_glyph_cache_size
    rt.draw_font(0, 0, "AB", font)
    rt.update
    assert_equal before + 2, DXRubyGL.debug_glyph_cache_size, '描画でグリフがキャッシュされる'
    font.dispose
    assert_equal before, DXRubyGL.debug_glyph_cache_size, 'dispose でそのフォントの項目が消える'
    rt.dispose
  end

  def test_glyph_cache_is_purged_when_font_is_freed_by_gc
    rt = RenderTarget.new(64, 64, [255, 0, 0, 0])
    before = DXRubyGL.debug_glyph_cache_size
    in_thread do
      10.times do |i|
        rt.draw_font(0, 0, "G", Font.new(10 + i))
        rt.update
      end
    end
    assert_operator DXRubyGL.debug_glyph_cache_size, :>=, before + 8
    settle
    assert_operator DXRubyGL.debug_glyph_cache_size, :<=, before + 3,
      'GC で解放されたフォントのグリフがキャッシュに残らないこと'
    rt.dispose
  end

  # 解放済み Font と同じアドレスに確保された Font が、古い字形で描画されないこと
  def test_font_reusing_freed_address_draws_its_own_glyphs
    ink_height = lambda do |font|
      rt = RenderTarget.new(128, 128, [255, 0, 0, 0])
      rt.draw_font(0, 0, "H", font)
      img = rt.to_image
      rows = (0...128).select { |y| (0...128).any? { |x| img[x, y][1] > 128 } }
      [rt, img].each(&:dispose)
      rows.empty? ? 0 : rows.max - rows.min + 1
    end
    expected = ink_height.(Font.new(64))
    seen = {}
    reused = nil
    200.times do
      in_thread do
        small = Font.new(12)
        seen[small.ptr.address] = true
        ink_height.(small) # 'H' をこの Font* でキャッシュさせる
      end
      3.times { GC.start(full_mark: true, immediate_sweep: true) }
      NL.end_frame # 回収済みの Font を解放 (delete)
      big = Font.new(64)
      next unless seen[big.ptr.address]
      reused = ink_height.(big)
      break
    end
    skip '解放済みアドレスの再利用が起きませんでした（アロケータ依存）' if reused.nil?
    assert_equal expected, reused, '同じアドレスの古いフォント (12px) の字形で描かれないこと'
  end

  def test_shader_texture_param_survives_gc
    glsl = "in vec2 vTexCoord; in vec4 vColor; out vec4 FragColor;\n" \
           "uniform sampler2D tex0; uniform sampler2D extra;\n" \
           "void main() { FragColor = texture(extra, vTexCoord) * vColor; }"
    core = Shader::Core.new(glsl, extra: :texture)
    shader = Shader.new(core)
    rt = RenderTarget.new(8, 8, [255, 0, 0, 0])
    base = Image.new(8, 8, [255, 255, 255, 255])
    in_thread { shader.extra = Image.new(8, 8, [255, 0, 0, 250]) }
    rt.draw_shader(0, 0, base, shader)
    shader.extra = nil # Ruby 側の参照を外しても core が最後のテクスチャを保持
    3.times { GC.start(full_mark: true, immediate_sweep: true) }
    NL.end_frame
    back = rt.to_image
    assert_equal [255, 0, 0, 250], back[4, 4]
    [back, base, rt, core].each(&:dispose)
  end
end

# ----------------------------------------------------------
# GL を使う呼び出しはウィンドウを生成したスレッド限定
#   GL コンテキストはスレッドに属する。別スレッドから GL を呼ぶと
#   プロセスごと落ちる（SIGSEGV）ため、例外にして知らせる。
# ----------------------------------------------------------

class TestGLThreadGuard < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_LAZY_LOADED
    TestLazyUnit.ensure_window
  end

  def in_other_thread(&blk)
    t = Thread.new(&blk)
    t.report_on_exception = false
    t.value
  end

  def assert_thread_error(&blk)
    e = assert_raises(DXRuby::DXRubyError) { in_other_thread(&blk) }
    assert_match(/thread/i, e.message)
  end

  def test_gl_object_creation_raises_in_another_thread
    assert_thread_error { Image.new(8, 8) }
    assert_thread_error { RenderTarget.new(8, 8) }
    assert_thread_error { Font.new(12) }
    assert_thread_error { Window.draw_pixel(0, 0, [255, 255, 255]) }
  end

  def test_gl_operations_on_existing_objects_raise_in_another_thread
    img = Image.new(8, 8, [255, 1, 2, 3])
    rt = RenderTarget.new(8, 8)
    font = Font.new(12)
    sprite = Sprite.new(0, 0, img)
    assert_thread_error { rt.draw(0, 0, img) }
    assert_thread_error { rt.update }
    assert_thread_error { rt.to_image }
    assert_thread_error { rt.dispose }
    assert_thread_error { img.dispose }
    assert_thread_error { font.dispose }
    assert_thread_error { sprite.draw }
    assert_thread_error { Window.loop { break } }
    # 例外の後も、元のスレッドでは普通に使える
    refute img.disposed?
    rt.draw(0, 0, img)
    assert_equal [255, 1, 2, 3], rt.to_image[4, 4]
    [img, rt, font, sprite].each(&:dispose)
  end

  def test_cpu_side_image_operations_are_allowed_in_another_thread
    img = Image.new(8, 8, [255, 0, 0, 0])
    px = in_other_thread do
      img[1, 1] = [255, 9, 8, 7]
      img.box_fill(2, 2, 3, 3, [255, 5, 5, 5])
      img[1, 1]
    end
    assert_equal [255, 9, 8, 7], px, 'ピクセル操作は GL を使わないので別スレッドでも可'
    img.dispose
  end

  # macOS はウィンドウ（Cocoa）をメインスレッドでしか作れない。別スレッドでの
  # 生成はプロセスが強制終了されるため、例外にする。
  def test_window_creation_off_the_main_thread_raises_on_macos
    skip 'macOS 固有の制約' unless RbConfig::CONFIG['host_os'] =~ /darwin/
    require 'open3'
    lib = File.expand_path(File.join(__dir__, '..', '..', 'lib'))
    code = <<~RUBY
      require 'dxruby'
      t = Thread.new { Window.create(160, 120) }
      t.report_on_exception = false
      begin
        t.value
        puts 'NO_ERROR'
      rescue DXRuby::DXRubyError => e
        puts "RAISED \#{e.message}"
      end
      Window.create(160, 120) # メインスレッドでは生成できる
      puts 'MAIN_OK'
    RUBY
    out, err, status = Open3.capture3(RbConfig.ruby, '-I', lib, '-e', code)
    assert status.success?, "child exited with #{status.inspect}. stderr: #{err[0, 400]}"
    lines = out.lines.map(&:chomp).reject { |l| l.start_with?('DXRuby:') }
    assert_match(/\ARAISED .*main thread/, lines[0].to_s)
    assert_equal 'MAIN_OK', lines[1]
  end

  def test_fiber_on_the_window_thread_is_allowed
    img = Fiber.new { Image.new(4, 4) }.resume
    refute img.disposed?
    img.dispose
  end
end

# ----------------------------------------------------------
# プロセス終了時のウィンドウ破棄（子プロセスで確認）
#   at_exit は登録の逆順に実行される。require 時に登録した終了処理は、それより
#   前に登録された at_exit（minitest/autorun はここでテストを実行する）より先に
#   走るため、その中で生成されたウィンドウは破棄されないまま終了していた
#   （静的デストラクタが GL / GLFW を触る＝Windows でハング・異常終了の原因）。
#   ウィンドウ生成時に登録する終了フックが最後に破棄すること。
# ----------------------------------------------------------

class TestWindowExitGL < Minitest::Test
  LIB = File.expand_path(File.join(__dir__, '..', '..', 'lib'))
  TIMEOUT = 30

  PROBE = <<~RUBY
    require 'dxruby'
    orig = DXRubyGL.method(:window_shutdown)
    DXRubyGL.define_singleton_method(:window_shutdown) do
      $stdout.puts(DXRubyGL.window_is_created != 0 ? 'WINDOW_SHUTDOWN' : 'shutdown-without-window')
      $stdout.flush
      orig.call
    end
  RUBY

  CREATE = <<~RUBY
    Window.create(160, 120, 'exit-hook')
    Image.new(8, 8).dispose
    $stdout.puts 'CREATED'
    $stdout.flush
  RUBY

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_LAZY_LOADED
    @tmp = Dir.mktmpdir('dxgl_wexit')
  end

  def teardown
    FileUtils.rm_rf(@tmp) if @tmp
  end

  def test_window_created_inside_earlier_at_exit_is_shut_down
    # minitest と同じ形: require より前に登録した at_exit の中でウィンドウを生成する
    lines = run_child("at_exit do\n#{CREATE}end\n" + PROBE)
    assert_equal %w[CREATED WINDOW_SHUTDOWN], lines.last(2),
      "生成後（＝最後）にウィンドウを破棄すること: #{lines.inspect}"
  end

  def test_window_is_shut_down_exactly_once_on_normal_exit
    lines = run_child(PROBE + CREATE)
    assert_equal 1, lines.count('WINDOW_SHUTDOWN'), lines.inspect
    assert_operator lines.index('WINDOW_SHUTDOWN'), :>, lines.index('CREATED')
  end

  def test_hook_is_rearmed_for_a_window_created_after_shutdown
    lines = run_child("at_exit do\n#{CREATE}DXRuby::Window._shutdown\n#{CREATE}end\n" + PROBE)
    assert_equal 2, lines.count('WINDOW_SHUTDOWN'), "再生成したウィンドウも破棄すること: #{lines.inspect}"
    assert_equal %w[CREATED WINDOW_SHUTDOWN], lines.last(2)
  end

  private

  # 子プロセスを起動し、stdout の行（DXRuby のログ行を除く）を返す
  def run_child(body)
    require 'rbconfig'
    require 'fileutils'
    script = File.join(@tmp, "child_#{rand(1 << 30)}.rb")
    File.write(script, body, encoding: 'UTF-8')
    out_path = "#{script}.out"
    err_path = "#{script}.err"
    pid = Process.spawn(RbConfig.ruby, '-I', LIB, script, out: out_path, err: err_path)
    status = nil
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + TIMEOUT
    while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
      _, status = Process.waitpid2(pid, Process::WNOHANG)
      break if status
      sleep 0.1
    end
    unless status
      begin
        Process.kill(:KILL, pid)
        Process.wait(pid)
      rescue StandardError
      end
    end
    err = File.binread(err_path)
    refute_nil status, "child did not exit within #{TIMEOUT}s. stderr: #{err}"
    assert status.success?, "child exited with #{status.inspect}. stderr: #{err}"
    File.read(out_path, encoding: 'UTF-8').lines.map(&:chomp).reject { |l| l.start_with?('DXRuby:') }
  end
end

# ----------------------------------------------------------
# Shift_JIS (Windows-31J) 文字列のテキスト・パスを UTF-8 として扱う
# ----------------------------------------------------------

class TestJapaneseStringGL < Minitest::Test
  SJIS = Encoding::Windows_31J

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_LAZY_LOADED
    TestLazyUnit.ensure_window
  end

  def test_image_save_and_load_with_japanese_path
    Dir.mktmpdir('dxgl') do |base|
      dir = File.join(base, '日本語フォルダ')
      Dir.mkdir(dir)
      path_sjis = File.join(dir, '画像.png').encode(SJIS)
      img = Image.new(4, 3, [255, 10, 20, 30])
      img.save(path_sjis, FORMAT_PNG)
      assert File.exist?(File.join(dir, '画像.png')), 'UTF-8 名でファイルが作られること'
      loaded = Image.load(path_sjis)
      assert_equal [4, 3], [loaded.width, loaded.height]
      assert_equal [255, 10, 20, 30], loaded[1, 1]
      also = Image.new(path_sjis)
      assert_equal [255, 10, 20, 30], also[0, 0]
      [img, loaded, also].each(&:dispose)
    end
  end

  def test_image_draw_font_sjis_text_matches_utf8
    font = Font.new(16)
    text = "あいう漢字"
    a = Image.new(96, 24, [255, 0, 0, 0])
    b = Image.new(96, 24, [255, 0, 0, 0])
    a.draw_font(0, 0, text, font)
    b.draw_font(0, 0, text.encode(SJIS), font)
    pixels = ->(img) { (0...24).flat_map { |y| (0...96).map { |x| img[x, y] } } }
    pa = pixels.(a)
    refute pa.all? { |px| px == [255, 0, 0, 0] }, '何か描画されていること'
    assert_equal pa, pixels.(b), 'SJIS 文字列でも UTF-8 と同じ字形になること'
    assert_equal font.get_width(text), font.get_width(text.encode(SJIS))
    [a, b, font].each(&:dispose)
  end
end
