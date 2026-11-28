# test/interactive/test_rendertarget_interactive.rb - RenderTarget API 対話テスト（目視＋自動確認）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_rendertarget_interactive.rb
#   ruby -Ilib test/interactive/test_rendertarget_interactive.rb --auto   # 自動チェックのみ
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#   ox・oyページでは矢印キーでオフセットを変更できます。
#
# 構成:
#   Part 1: GL 自動チェック（起動時に実行、コンソール＋0ページ目に結果表示）
#   Part 2: 各 API の描画・表示確認ページ
#
# 評価基準は test/README.md の「テスト評価フォーム（RenderTarget）」を参照。
# 制約事項は doc/limitation.md §8 を参照。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby'

# -------------------------------------------------------------------
# Part 1: GL 自動チェック（doc/RenderTarget.md のふるまいを検証）
# -------------------------------------------------------------------

CHECKS = []
check = lambda do |name, cond|
  CHECKS << [name, !!cond]
  puts "#{cond ? 'PASS' : 'FAIL'}: #{name}"
end
check_raises = lambda do |name, klass, &block|
  begin
    block.call
    CHECKS << [name, false]
    puts "FAIL: #{name} (no exception)"
  rescue klass
    CHECKS << [name, true]
    puts "PASS: #{name}"
  rescue => e
    CHECKS << [name, false]
    puts "FAIL: #{name} (wrong exception: #{e.class})"
  end
end

begin
  # --- new / width / height ---
  rt0 = RenderTarget.new(64, 48)
  check.call('new width/height', rt0.width == 64 && rt0.height == 48)
  check.call('default bgcolor', rt0.bgcolor == [0, 0, 0, 0])
  check.call('disposed? false', rt0.disposed? == false)
  rt0.dispose

  rtbg = RenderTarget.new(16, 16, [255, 10, 20, 30])
  check.call('new with bgcolor', rtbg.bgcolor == [255, 10, 20, 30])
  rtbg.dispose

  rtbg3 = RenderTarget.new(16, 16, [10, 20, 30])
  check.call('new with bgcolor 3-elem', rtbg3.bgcolor == [255, 10, 20, 30])
  rtbg3.dispose

  check_raises.call('new width<=0 raises', DXRuby::DXRubyError) { RenderTarget.new(0, 16) }
  check_raises.call('new height<=0 raises', DXRuby::DXRubyError) { RenderTarget.new(16, -1) }
  check_raises.call('new bgcolor non-Array raises', TypeError) { RenderTarget.new(16, 16, 0xFFFFFFFF) }

  # --- bgcolor / filter / ox-oy ---
  rt1 = RenderTarget.new(32, 32)
  rt1.bgcolor = [255, 1, 2, 3]
  check.call('bgcolor= roundtrip', rt1.bgcolor == [255, 1, 2, 3])
  rt1.bgcolor = [4, 5, 6]
  check.call('bgcolor= 3-elem', rt1.bgcolor == [255, 4, 5, 6])
  check_raises.call('bgcolor= non-Array raises', TypeError) { rt1.bgcolor = 0xFFFFFFFF }
  rt1.min_filter = TEXF_POINT
  rt1.mag_filter = TEXF_GAUSSIANQUAD
  check.call('min/mag filter', rt1.min_filter == TEXF_POINT && rt1.mag_filter == TEXF_GAUSSIANQUAD)
  rt1.ox = 7
  rt1.oy = -3
  check.call('ox/oy', rt1.ox == 7 && rt1.oy == -3)
  rt1.ox = 0
  rt1.oy = 0

  # --- primitives (queue only) ---
  rt1.draw_pixel(1, 1, [255, 255, 255])
  rt1.drawPixel(2, 2, [255, 255, 255])
  rt1.draw_line(0, 0, 5, 5, [255, 255, 0, 0])
  rt1.draw_box(0, 0, 5, 5, [255, 0, 255, 0])
  rt1.draw_box_fill(0, 0, 5, 5, [255, 0, 0, 255])
  rt1.draw_circle(16, 16, 6, [255, 255, 255, 255])
  rt1.draw_circle_fill(16, 16, 3, [255, 255, 255, 255])
  check.call('primitives queue', true)

  # --- Image draws ---
  timg = Image.new(16, 16, [255, 0, 200, 0])
  rt1.draw(0, 0, timg)
  rt1.draw_alpha(0, 0, timg, 128)
  rt1.draw_add(0, 0, timg)
  rt1.draw_sub(0, 0, timg)
  rt1.draw_scale(0, 0, timg, 2.0, 2.0)
  rt1.draw_scale(0, 0, timg, 2.0, 2.0, 4, 4)
  rt1.draw_rot(0, 0, timg, 45)
  rt1.draw_rot(0, 0, timg, 45, 4, 4)
  rt1.draw_ex(0, 0, timg, { scale_x: 1.5, angle: 30, alpha: 200, blend: :add,
                            color: [255, 255, 0], center_x: 8, center_y: 8, z: 1 })
  pass_core = Shader::Core.new(<<~GLSL)
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    void main() { FragColor = texture(tex0, vTexCoord) * vColor; }
  GLSL
  rt1.draw_shader(0, 0, timg, DXRuby::Shader.new(pass_core))
  check.call('Image draws queue', true)
  check_raises.call('draw wrong type raises', TypeError) { rt1.draw(0, 0, 'not-image') }

  # --- RT-to-RT draws ---
  rtsrc = RenderTarget.new(16, 16)
  rtsrc.draw_box_fill(0, 0, 15, 15, [255, 200, 0, 0])
  rt1.draw(0, 0, rtsrc)
  rt1.draw_alpha(0, 0, rtsrc, 128)
  rt1.draw_add(0, 0, rtsrc)
  rt1.draw_sub(0, 0, rtsrc)
  rt1.draw_scale(0, 0, rtsrc, 1.5, 1.5)
  rt1.draw_scale(0, 0, rtsrc, 1.5, 1.5, 4, 4)
  rt1.draw_rot(0, 0, rtsrc, 30)
  rt1.draw_rot(0, 0, rtsrc, 30, 4, 4)
  rt1.draw_ex(0, 0, rtsrc, { blend: :sub2, offset_sync: true })
  rt1.draw_shader(0, 0, rtsrc, DXRuby::Shader.new(pass_core))
  check.call('RT-to-RT draws queue', true)

  # --- draw_ex blend symbols / aliases ---
  %i[alpha none add add2 sub sub2].each do |sym|
    rt1.draw_ex(0, 0, timg, { blend: sym })
  end
  rt1.draw_ex(0, 0, timg, { scalex: 2.0, scaley: 2.0, centerx: 8, centery: 8 })
  check.call('draw_ex blend/alias keys', true)
  check_raises.call('draw_ex non-Hash raises', TypeError) { rt1.draw_ex(0, 0, timg, 123) }

  # --- font (doc strict) ---
  fnt = Font.new(16)
  rt1.draw_font(0, 0, 'hi', fnt, { color: [255, 255, 255] })
  rt1.draw_font_ex(0, 10, 'hi', fnt, { color: [255, 255, 0], edge: true, shadow: true })
  check.call('draw_font doc form', true)
  check_raises.call('draw_font old form raises', TypeError) { rt1.draw_font(0, 0, 'hi', fnt, [255, 255, 255]) }
  check_raises.call('draw_font non-String raises', TypeError) { rt1.draw_font(0, 0, 123, fnt, {}) }
  check_raises.call('draw_font non-Hash raises', TypeError) { rt1.draw_font(0, 0, 'hi', fnt, 123) }

  # --- tile ---
  t1 = Image.new(8, 8, [255, 255, 0, 0])
  t2 = Image.new(8, 8, [255, 0, 255, 0])
  rt1.draw_tile(0, 0, [[0, 1], [1, 0]], [t1, t2], 0, 0, 2, 2)
  rt1.draw_tile(nil, nil, [[0, 1], [1, 0]], [[t1], [t2]], nil, nil, nil, nil)
  check.call('draw_tile basic/nil/nested', true)

  # --- morph (Image + RT) ---
  rt1.draw_morph(0.0, 0.0, 16.0, 0.0, 16.0, 16.0, 0.0, 16.0, timg, { dividex: 2, dividey: 2, blend: :alpha })
  rt1.draw_morph(0.0, 0.0, 16.0, 0.0, 16.0, 16.0, 0.0, 16.0, rtsrc, {})
  check.call('draw_morph Image/RT', true)

  # --- discard / decide (behavioral: blue box is dropped) ---
  rtd = RenderTarget.new(32, 32)
  rtd.draw_box_fill(0, 0, 31, 31, [255, 255, 0, 0])
  rtd.decide
  rtd.draw_box_fill(0, 0, 31, 31, [255, 0, 0, 255])
  rtd.discard
  rtd.update
  imgd = rtd.to_image
  check.call('discard drops post-decide', imgd[16, 16] == [255, 255, 0, 0])
  imgd.dispose
  check.call('decide/discard return self', rtd.decide.equal?(rtd) && rtd.discard.equal?(rtd))
  rtd.dispose

  # --- to_image / resize / update / clear ---
  rt1.update
  img1 = rt1.to_image
  check.call('to_image size', !img1.nil? && img1.width == 32 && img1.height == 32)
  check.call('toImage alias', rt1.toImage.width == 32)
  img1.dispose
  check.call('update/clear return self', rt1.update.equal?(rt1) && rt1.clear.equal?(rt1))
  check.call('resize size', (rt1.resize(48, 24).equal?(rt1)) && rt1.width == 48 && rt1.height == 24)
  check_raises.call('resize invalid raises', DXRuby::DXRubyError) { rt1.resize(0, 8) }
  rtsrc.dispose
  rt1.dispose
  timg.dispose
  t1.dispose
  t2.dispose
  fnt.dispose

  # --- disposed behavior ---
  rtx = RenderTarget.new(8, 8)
  rtx.dispose
  check.call('disposed?', rtx.disposed? == true)
  check_raises.call('width after dispose raises', DXRuby::DXRubyError) { rtx.width }
  check_raises.call('draw after dispose raises', DXRuby::DXRubyError) { rtx.draw_line(0, 0, 1, 1, [255, 0, 0, 0]) }
  check_raises.call('double dispose raises', DXRuby::DXRubyError) { rtx.dispose }
rescue => e
  CHECKS << ["EXCEPTION: #{e.class}: #{e.message}", false]
  puts "EXCEPTION: #{e.class}: #{e.message}"
  puts e.backtrace.first(5)
end

puts "AUTO: #{CHECKS.length - CHECKS.count { |_, ok| !ok }}/#{CHECKS.length} passed"
AUTO_FAIL = CHECKS.count { |_, ok| !ok }

if ARGV.include?('--auto') || ENV['RENDERTARGET_AUTO'] == '1'
  DXRubyGL.window_shutdown
  exit(AUTO_FAIL.zero? ? 0 : 1)
end

# -------------------------------------------------------------------
# Part 2: ページ式 API 確認
# -------------------------------------------------------------------
TESTS = []

def add_test(name, description, &block)
  TESTS << { name: name, description: description, proc: block }
end

add_test('自動チェック結果', 'Part 1 の全項目が PASS であること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 自動チェック結果', font, { color: C_WHITE })
  y = 45
  CHECKS.first(16).each do |name, ok|
    Window.draw_font(10, y, "#{ok ? 'PASS' : 'FAIL'}: #{name[0, 52]}", font,
      { color: ok ? C_GREEN : C_RED })
    y += 26
  end
  Window.draw_font(10, y + 6, "合計: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed", font,
    { color: AUTO_FAIL.zero? ? C_GREEN : C_RED })
end

add_test('プリミティブ', 'RT上の点・線・矩形・円が表示されること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: プリミティブ', font, { color: C_WHITE })
  $rt_prim ||= begin
    r = RenderTarget.new(300, 200)
    r.draw_box_fill(0, 0, 299, 199, [255, 20, 20, 40])
    r.draw_pixel(10, 10, [255, 255, 255])
    r.draw_line(10, 20, 290, 20, [255, 255, 0, 0])
    r.draw_box(10, 40, 140, 100, [255, 0, 255, 0])
    r.draw_box_fill(160, 40, 290, 100, [255, 0, 120, 255])
    r.draw_circle(80, 150, 30, [255, 255, 255, 0])
    r.draw_circle_fill(220, 150, 30, [255, 255, 128, 0])
    r.update
    r
  end
  Window.draw(40, 60, $rt_prim)
  Window.draw_font(40, 270, 'pixel/line/box/circle が見えること', font, { color: C_WHITE })
end

add_test('画像変形', '拡縮・回転・半透明・加算とRT→RTが表示されること') do |font, frame|
  Window.draw_font(10, 10, 'Test: 画像変形', font, { color: C_WHITE })
  $rt_tx_src ||= begin
    r = RenderTarget.new(64, 64)
    r.draw_box_fill(0, 0, 63, 63, [255, 180, 40, 40])
    r.draw_circle_fill(32, 32, 22, [255, 255, 220, 80])
    r.update
    r
  end
  $tx_img ||= Image.new(48, 48, C_CYAN).box(0, 0, 47, 47, C_WHITE)
  $rt_tx ||= RenderTarget.new(560, 220)
  $rt_tx.draw_box_fill(0, 0, 559, 219, [255, 25, 25, 60])
  $rt_tx.draw(10, 10, $tx_img)
  $rt_tx.draw_alpha(80, 10, $tx_img, 128)
  $rt_tx.draw_add(150, 10, $tx_img)
  $rt_tx.draw_scale(220, 10, $tx_img, 1.6, 1.6)
  $rt_tx.draw_rot(320, 10, $tx_img, frame % 360)
  $rt_tx.draw(420, 10, $rt_tx_src)
  $rt_tx.draw_ex(420, 90, $rt_tx_src, { angle: (frame % 360).to_f, scale_x: 1.2, scale_y: 1.2, blend: :add })
  $rt_tx.update
  Window.draw(40, 60, $rt_tx)
  Window.draw_font(40, 290, '等倍/半透明/加算/拡縮/回転/RT描画が見えること', font, { color: C_WHITE })
end

add_test('フォント', 'RT上の文字・縁・影が表示されること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: フォント', font, { color: C_WHITE })
  $rt_font ||= begin
    r = RenderTarget.new(400, 140)
    f = Font.new(24)
    r.draw_box_fill(0, 0, 399, 139, [255, 30, 30, 70])
    r.draw_font(10, 10, 'RenderTarget文字', f, { color: [255, 255, 255] })
    r.draw_font_ex(10, 50, '縁・影付き', f, { color: [255, 255, 200], edge: true,
                                              edge_color: [255, 0, 0, 0], shadow: true })
    r.update
    f.dispose
    r
  end
  Window.draw(40, 60, $rt_font)
  Window.draw_font(40, 210, '2行の文字が見えること', font, { color: C_WHITE })
end

add_test('タイル・モーフ', 'RT上のタイルと変形画像が表示されること') do |font, frame|
  Window.draw_font(10, 10, 'Test: タイル・モーフ', font, { color: C_WHITE })
  $tile_a ||= Image.new(24, 24, [255, 60, 120, 200])
  $tile_b ||= Image.new(24, 24, [255, 200, 120, 60])
  $rt_tile ||= RenderTarget.new(220, 160)
  $rt_tile.draw_box_fill(0, 0, 219, 159, [255, 20, 20, 20])
  $rt_tile.draw_tile(8, 8, [[0, 1, 0, 1], [1, 0, 1, 0]], [$tile_a, $tile_b], 0, 0, 4, 2)
  wob = Math.sin(frame * Math::PI / 90.0) * 12
  $rt_tile.draw_morph(240.0, 40.0, 340.0, 40.0 + wob, 340.0, 140.0, 240.0, 140.0 - wob,
    $tile_a, { dividex: 4, dividey: 4 })
  $rt_tile.update
  Window.draw(40, 60, $rt_tile)
  # RTをソースにしたモーフ
  $rt_msrc ||= begin
    r = RenderTarget.new(40, 40)
    r.draw_box_fill(0, 0, 39, 39, [255, 120, 200, 120])
    r.update
    r
  end
  $rt_mdst ||= RenderTarget.new(180, 120)
  $rt_mdst.draw_box_fill(0, 0, 179, 119, [255, 20, 20, 20])
  $rt_mdst.draw_morph(20.0, 20.0, 160.0, 30.0, 150.0, 100.0, 10.0, 90.0, $rt_msrc, {})
  $rt_mdst.update
  Window.draw(300, 100, $rt_mdst)
  Window.draw_font(40, 230, 'タイルと2種のモーフが見えること', font, { color: C_WHITE })
end

add_test('ox・oyとdiscard', '矢印キーでスクロール・青箱の有無が分かること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: ox・oyとdiscard（矢印キーでスクロール）', font, { color: C_WHITE })
  $rt_ox ||= RenderTarget.new(200, 140)
  $rt_ox.ox = Input.key_down?(K_RIGHT) ? $rt_ox.ox + 2 : $rt_ox.ox
  $rt_ox.ox = Input.key_down?(K_LEFT) ? $rt_ox.ox - 2 : $rt_ox.ox
  $rt_ox.oy = Input.key_down?(K_DOWN) ? $rt_ox.oy + 2 : $rt_ox.oy
  $rt_ox.oy = Input.key_down?(K_UP) ? $rt_ox.oy - 2 : $rt_ox.oy
  # 毎フレーム再描画（予約はupdateで消えるため）
  $rt_ox.draw_box_fill(0, 0, 199, 139, [255, 30, 60, 30])
  $rt_ox.draw_box_fill(20, 20, 120, 80, [255, 200, 60, 60])
  $rt_ox.update
  Window.draw(40, 60, $rt_ox)
  # discard デモ：右は青箱あり、左はdiscardで青箱なし
  $rt_dd_a ||= begin
    r = RenderTarget.new(160, 100)
    r.draw_box_fill(0, 0, 159, 99, [255, 150, 40, 40])
    r.decide
    r.draw_box_fill(30, 30, 129, 69, [255, 60, 60, 220])
    r.discard
    r.update
    r
  end
  $rt_dd_b ||= begin
    r = RenderTarget.new(160, 100)
    r.draw_box_fill(0, 0, 159, 99, [255, 150, 40, 40])
    r.decide
    r.draw_box_fill(30, 30, 129, 69, [255, 60, 60, 220])
    r.update
    r
  end
  Window.draw(280, 60, $rt_dd_a)
  Window.draw(280, 180, $rt_dd_b)
  Window.draw_font(40, 210, "ox=#{$rt_ox.ox} oy=#{$rt_ox.oy}", font, { color: C_CYAN })
  Window.draw_font(280, 170, 'discard: 青なし', font, { color: C_WHITE })
  Window.draw_font(280, 290, '通常: 青あり', font, { color: C_WHITE })
end

add_test('bgcolor・resize・to_image', '背景色とサイズ変更・画像化が分かること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: bgcolor・resize・to_image', font, { color: C_WHITE })
  $rt_bg ||= begin
    r = RenderTarget.new(160, 100, [255, 60, 90, 160])
    r.draw_circle_fill(80, 50, 30, [255, 220, 220, 80])
    r.update
    r
  end
  Window.draw(40, 60, $rt_bg)
  Window.draw_font(40, 170, "bgcolor=#{ $rt_bg.bgcolor.inspect }", font, { color: C_CYAN })
  $rt_rs ||= RenderTarget.new(80, 60)
  $rt_rs.draw_box_fill(0, 0, 79, 59, [255, 120, 60, 120])
  $rt_rs.resize(160, 100)
  $rt_rs.update
  Window.draw(240, 60, $rt_rs)
  Window.draw_font(240, 170, "resize: #{ $rt_rs.width }x#{ $rt_rs.height }", font, { color: C_CYAN })
  $rt_ti_img ||= begin
    r = RenderTarget.new(120, 80)
    r.draw_box_fill(0, 0, 119, 79, [255, 40, 120, 120])
    r.draw_circle_fill(60, 40, 25, [255, 230, 230, 120])
    r.update
    img = r.to_image
    r.dispose
    img
  end
  Window.draw(440, 60, $rt_ti_img)
  Window.draw_font(440, 170, "to_image: #{ $rt_ti_img.width }x#{ $rt_ti_img.height }", font, { color: C_CYAN })
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
# RENDERTARGET_PAGE_DUMP=1: ヘッドレス検証用。各ページを2フレームずつ描画して
# 終了する（キー入力不要。ページ内で例外があれば非ゼロ終了）。
if ENV['RENDERTARGET_PAGE_DUMP'] == '1'
  font_dump = Font.new(18)
  page = 0
  fcount = 0
  failed = false
  Window.loop do
    fcount += 1
    begin
      TESTS[page][:proc].call(font_dump, fcount)
    rescue => e
      puts "PAGE FAIL #{page} (#{TESTS[page][:name]}): #{e.class}: #{e.message}"
      failed = true
    end
    if fcount >= 2
      page += 1
      fcount = 0
      break if page >= TESTS.size
    end
  end
  puts(failed ? 'PAGES: FAIL' : "PAGES: all #{TESTS.size} pages rendered")
  DXRubyGL.window_shutdown
  exit(failed ? 1 : 0)
end

Window.bgcolor = [40, 40, 40]
Window.caption = 'DXRuby GL RenderTarget対話テスト'

font = Font.new(18)
test_idx = 0
frame = 0

Window.loop do
  frame += 1

  Window.draw_font(10, 430, "テスト #{test_idx + 1}/#{TESTS.size}: #{TESTS[test_idx][:name]}", font,
    { color: C_CYAN })
  Window.draw_font(10, 450, 'SPACE=次へ ESC=終了', font, { color: C_GREEN })

  begin
    TESTS[test_idx][:proc].call(font, frame)
  rescue => e
    Window.draw_font(10, 200, "ERROR: #{e.message[0, 60]}", font, { color: C_RED })
    Window.draw_font(10, 225, e.backtrace.first.to_s[0, 80], font, { color: C_RED })
  end

  if Input.key_push?(K_SPACE)
    test_idx = (test_idx + 1) % TESTS.size
    frame = 0
  end

  break if Input.key_push?(K_ESCAPE)
end
