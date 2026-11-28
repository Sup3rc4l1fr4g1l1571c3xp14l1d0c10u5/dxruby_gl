# test/interactive/test_image_interactive.rb - Image API 対話テスト（目視＋自動確認）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_image_interactive.rb
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#
# 構成:
#   Part 1: GL 自動チェック（起動時に実行、コンソール＋0ページ目に結果表示）
#   Part 2: 各 API の描画・表示確認ページ
#
# 評価基準は test/README.md の「テスト評価フォーム（Image）」を参照。
# 制約事項は doc/limitation.md §3 を参照。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby_gl'
require 'tmpdir'

include DXRuby

# -------------------------------------------------------------------
# Part 1: GL 自動チェック（doc/Image.md のふるまいを検証）
# -------------------------------------------------------------------

CHECKS = []
check = lambda do |name, cond|
  CHECKS << [name, !!cond]
  puts "#{cond ? 'PASS' : 'FAIL'}: #{name}"
end

begin
  # new / dispose / 既定透明
  img = Image.new(10, 10)
  check.call('new default transparent', img[0, 0] == [0, 0, 0, 0])
  check.call('out of range []', img[99, 99] == [0, 0, 0, 0])
  img.dispose
  check.call('disposed?', img.disposed? == true)

  # [] / []= / compare（3要素時はα無視）
  img = Image.new(4, 4, [255, 255, 0, 0])
  img[1, 1] = [255, 0, 255, 0]
  check.call('[]= ARGB', img[1, 1] == [255, 0, 255, 0])
  check.call('compare 4-elem', img.compare(1, 1, [255, 0, 255, 0]) == true)
  check.call('compare 3-elem ignores alpha', img.compare(1, 1, [0, 255, 0]) == true)
  check.call('compare false', img.compare(1, 1, [255, 255, 0, 0]) == false)

  # fill / clear / line / box / circle / triangle
  img.fill([255, 10, 20, 30])
  check.call('fill', img[0, 0] == [255, 10, 20, 30])
  img.clear
  check.call('clear', img[0, 0] == [0, 0, 0, 0])
  img.fill([255, 0, 0, 0])
  img.line(0, 0, 3, 0, [255, 255, 255, 255])
  check.call('line', img[2, 0] == [255, 255, 255, 255])
  img.box_fill(0, 0, 1, 1, [255, 0, 0, 255])
  check.call('box_fill', img[1, 1] == [255, 0, 0, 255])
  img.circle_fill(2, 2, 1, [255, 0, 255, 0])
  check.call('circle_fill', img[2, 2] == [255, 0, 255, 0])

  # copy_rect / draw（切出し付き）
  a = Image.new(8, 8, [255, 255, 0, 0])
  b = Image.new(8, 8, [255, 0, 0, 255])
  b.copy_rect(2, 2, a, 0, 0, 2, 2)
  check.call('copy_rect', b[2, 2] == [255, 255, 0, 0])
  c = Image.new(8, 8, [255, 0, 0, 255])
  src = Image.new(2, 2, [128, 255, 255, 255])
  c.draw(0, 0, src, 0, 0, 2, 2)
  check.call('draw rect', c[0, 0][0] == 255)
  begin
    c.draw(0, 0, c)
    check.call('draw self raises', false)
  rescue DXRuby::DXRubyError
    check.call('draw self raises', true)
  end

  # slice / dup / clone / slice既定引数
  s = a.slice(0, 0, 2, 2)
  check.call('slice', s.width == 2 && s[0, 0] == [255, 255, 0, 0])
  d = a.dup
  d.fill([255, 9, 9, 9])
  check.call('dup deep copy', a[0, 0] != d[0, 0])
  check.call('clone', a.clone[0, 0] == a[0, 0])
  check.call('slice defaults', a.slice.width == a.width)

  # slice_tiles 共有／複製
  ts = a.slice_tiles(2, 2, true)
  tc = a.slice_tiles(2, 2, false)
  check.call('slice_tiles', ts.length == 4 && tc.length == 4 && ts[0].width == 4)

  # flush（RGBはα維持／ARGBは置換／透明は不変）
  t = Image.new(2, 2, [128, 10, 20, 30])
  check.call('flush RGB keeps alpha', t.flush([255, 0, 0])[0, 0] == [128, 255, 0, 0])
  check.call('flush ARGB replaces', t.flush([10, 1, 2, 3])[0, 0] == [10, 1, 2, 3])
  check.call('flush transparent stays', Image.new(2, 2).flush([255, 0, 0])[0, 0] == [0, 0, 0, 0])

  # set_color_key / change_hls / create_from_array
  k = Image.new(2, 2, [255, 255, 0, 0])
  k.set_color_key([255, 0, 0])
  check.call('set_color_key', k[0, 0] == [0, 255, 0, 0])
  h = Image.new(2, 2, [255, 100, 100, 100]).change_hls(10, 5, 5)
  check.call('change_hls', h.is_a?(Image) && h.width == 2)
  ca = Image.create_from_array(2, 1, [255, 255, 0, 0, 255, 0, 255, 0])
  check.call('create_from_array', ca[0, 0] == [255, 255, 0, 0] && ca[1, 0] == [255, 0, 255, 0])

  # perlin 系
  Image.perlin_seed(42)
  v1 = Image.perlin_noise(0.5, 0.5, 0.5)
  v2 = Image.octave_perlin_noise(0.5, 0.5, 0.5, 2, 0.5)
  v3 = Image.custom_perlin_noise(0.5, 0.5, 0.5, [[1.0, 1.0], [2.0, 0.5]])
  check.call('perlin range', [v1, v2, v3].all? { |v| v >= 0.0 && v <= 1.0 })

  # save / load / load切出し / load_from_memory / load_tiles
  Dir.mktmpdir do |dir|
    p1 = File.join(dir, 'roundtrip.png')
    a.save(p1)
    check.call('save returns self', a.save(p1).is_a?(Image))
    check.call('load', Image.load(p1).width == a.width)
    check.call('load crop', Image.load(p1, 0, 0, 2, 2).width == 2)
    bin = File.binread(p1)
    check.call('load_from_memory', Image.load_from_file_in_memory(bin).width == a.width)
    big = Image.new(8, 8, [255, 1, 2, 3])
    p2 = File.join(dir, 'tiles.png')
    big.save(p2)
    check.call('load_tiles', Image.load_tiles(p2, 2, 2, true).length == 4)
  end

  # delayed_dispose（予約→フラッシュで解放）
  dd = Image.new(2, 2)
  dd.delayed_dispose
  DXRuby::Image._flush_delayed
  check.call('delayed_dispose', dd.disposed? == true)

  # 別名・スタブの存在
  check.call('aliases', a.respond_to?(:boxFill) && a.respond_to?(:copyRect) &&
    a.respond_to?(:setColorKey) && a.respond_to?(:changeHLS) &&
    a.respond_to?(:effectImageFont))
  check.call('effect_image_font stub', a.effect_image_font(color: [255, 0, 0]).is_a?(Image))
rescue => e
  CHECKS << ["EXCEPTION: #{e.class}: #{e.message}", false]
  puts "EXCEPTION: #{e.class}: #{e.message}"
  puts e.backtrace.first(5)
end

AUTO_FAIL = CHECKS.count { |_, ok| !ok }
puts "AUTO: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed"

# -------------------------------------------------------------------
# Part 2: ページ式 API 確認
# -------------------------------------------------------------------

TESTS = []

def add_test(name, description, &block)
  TESTS << {name: name, description: description, proc: block}
end

add_test('自動チェック結果', 'Part 1 の全項目が PASS であること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 自動チェック結果', font, {color: C_WHITE})
  y = 45
  CHECKS.each_slice(14).first(14).each do |name, ok|
    Window.draw_font(10, y, "#{ok ? 'PASS' : 'FAIL'}: #{name[0, 52]}", font,
      {color: ok ? C_GREEN : C_RED})
    y += 26
  end
  Window.draw_font(10, y + 6, "合計: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed", font,
    {color: AUTO_FAIL.zero? ? C_GREEN : C_RED})
end

add_test('ピクセル操作', '[]/[]= と compare の表示が一致すること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: ピクセル操作', font, {color: C_WHITE})
  $px_img ||= begin
    img = Image.new(8, 8)
    8.times do |yy|
      8.times do |xx|
        img[xx, yy] = [(xx * 32) % 256, xx * 32 % 256, yy * 32 % 256, 128 + xx * 8]
      end
    end
    img
  end
  Window.draw_scale(50, 80, $px_img, 8.0, 8.0)
  Window.draw_font(50, 160, '8x8 グラデーションを8倍表示', font, {color: C_WHITE})
  ok = $px_img.compare(0, 0, $px_img[0, 0])
  Window.draw_font(50, 190, "compare(0,0,self[0,0])=#{ok}（trueが正）", font,
    {color: ok ? C_GREEN : C_RED})
end

add_test('図形描画', 'Image上の図形が正しく描画されること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 図形描画', font, {color: C_WHITE})
  $shape_img ||= begin
    img = Image.new(200, 200)
    img.box_fill(0, 0, 199, 199, [30, 30, 30])
    img.box(5, 5, 194, 194, [255, 255, 255])
    img.line(0, 0, 199, 199, [255, 0, 0])
    img.line(199, 0, 0, 199, [0, 255, 0])
    img.circle(100, 100, 60, [255, 255, 0])
    img.circle_fill(100, 100, 20, [0, 255, 255])
    img.triangle(10, 190, 100, 20, 190, 190, [255, 0, 255])
    img2 = Image.new(200, 60)
    img2.triangle_fill(10, 50, 100, 5, 190, 50, [0, 128, 255])
    img.draw(0, 140, img2, 0, 0, 200, 60)
    img
  end
  Window.draw(220, 100, $shape_img)
  Window.draw_font(220, 305, 'line/box/circle/triangle', font, {color: C_WHITE})
end

add_test('copy_rect/draw', '左が単純コピー・右がα合成で表示されること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: copy_rect/draw', font, {color: C_WHITE})
  $cr_src ||= Image.new(64, 64, [128, 255, 128, 0])
  $cr_copy ||= Image.new(64, 64, [255, 0, 0, 255]).copy_rect(8, 8, $cr_src, 0, 0, 48, 48)
  $cr_draw ||= Image.new(64, 64, [255, 0, 0, 255]).draw(8, 8, $cr_src, 0, 0, 48, 48)
  Window.draw(50, 100, $cr_copy)
  Window.draw_font(50, 170, 'copy_rect（α無視）', font, {color: C_WHITE})
  Window.draw(250, 100, $cr_draw)
  Window.draw_font(250, 170, 'draw（α合成）', font, {color: C_WHITE})
end

add_test('共有タイル', '4分割タイルが隙間なく並ぶこと') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 共有タイル', font, {color: C_WHITE})
  $tile_base ||= begin
    img = Image.new(128, 128)
    img.box_fill(0, 0, 127, 127, [40, 40, 40])
    img.box_fill(0, 0, 63, 63, [255, 0, 0])
    img.box_fill(64, 0, 127, 63, [0, 255, 0])
    img.box_fill(0, 64, 63, 127, [0, 0, 255])
    img.box_fill(64, 64, 127, 127, [255, 255, 0])
    img
  end
  $tiles ||= $tile_base.slice_tiles(2, 2, true)
  $tiles.each_with_index do |t, i|
    Window.draw(50 + (i % 2) * 64, 100 + (i / 2) * 64, t)
  end
  Window.draw_scale(300, 100, $tile_base, 1.0, 1.0)
  Window.draw_font(50, 240, '左: slice_tiles(2,2,true) 右: 原本', font, {color: C_WHITE})
end

add_test('flush/hls/colorkey', '3種の色変換見本が表示されること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: flush/hls/colorkey', font, {color: C_WHITE})
  $fx_src ||= Image.new(64, 64, [255, 200, 100, 50])
  $fx_flush ||= $fx_src.flush([255, 0, 0])
  $fx_hls ||= $fx_src.change_hls(120, 0, 0)
  $fx_key ||= begin
    img = Image.new(64, 64, [255, 255, 0, 0])
    img.box_fill(16, 16, 47, 47, [255, 0, 255, 0])
    img.set_color_key([255, 0, 0])
    img
  end
  Window.draw(50, 100, $fx_src)
  Window.draw_font(50, 170, '原本', font, {color: C_WHITE})
  Window.draw(150, 100, $fx_flush)
  Window.draw_font(150, 170, 'flush赤', font, {color: C_WHITE})
  Window.draw(250, 100, $fx_hls)
  Window.draw_font(250, 170, 'hls+120', font, {color: C_WHITE})
  Window.draw(350, 100, $fx_key)
  Window.draw_font(350, 170, 'colorkey', font, {color: C_WHITE})
end

add_test('Imageフォント', 'Image上に文字が描画されること') do |font, frame|
  Window.draw_font(10, 10, 'Test: Imageフォント', font, {color: C_WHITE})
  # draw_font / draw_font_ex の結果（不透明の暗背景に白・黄文字）
  $font_img ||= begin
    img = Image.new(300, 80)
    img.box_fill(0, 0, 299, 79, [20, 20, 20])
    f = Font.new(24)
    img.draw_font(10, 8, 'Hello Image!', f, [255, 255, 255])
    img.draw_font_ex(10, 40, 'edge/shadowは無視', f, {color: [255, 255, 0]})
    img
  end
  # effect_image_font の入力は白文字・透明背景のグリフ画像とする
  # （原本仕様: 赤成分とα成分をグリフ情報として扱う。背景が不透明だと
  #  全面が置換されて文字が見えなくなるため透明背景が必須）
  $font_fx ||= begin
    img = Image.new(300, 40)
    img.clear
    f = Font.new(24)
    img.draw_font(10, 4, 'Hello Image!', f, [255, 255, 255, 255])
    img.effect_image_font(color: [255, 0, 255])
  end
  Window.draw(50, 100, $font_img)
  Window.draw_font(50, 185, 'draw_font / draw_font_ex（スタブ）', font,
    {color: C_YELLOW})
  Window.draw(50, 220, $font_fx)
  Window.draw_font(50, 265, 'effect_image_font（スタブ: 色付けのみ）', font,
    {color: C_YELLOW})
  _ = frame
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
Window.bgcolor = [40, 40, 40]
Window.caption = 'DXRuby GL Image対話テスト'

font = Font.new(18)
test_idx = 0
frame = 0

Window.loop do
  frame += 1

  Window.draw_font(10, 430, "テスト #{test_idx + 1}/#{TESTS.size}: #{TESTS[test_idx][:name]}", font,
    {color: C_CYAN})
  Window.draw_font(10, 450, 'SPACE=次へ ESC=終了', font, {color: C_GREEN})

  begin
    TESTS[test_idx][:proc].call(font, frame)
  rescue => e
    Window.draw_font(10, 200, "ERROR: #{e.message[0, 60]}", font, {color: C_RED})
    Window.draw_font(10, 225, e.backtrace.first.to_s[0, 80], font, {color: C_RED})
  end

  if Input.key_push?(K_SPACE)
    test_idx = (test_idx + 1) % TESTS.size
    frame = 0
  end

  break if Input.key_push?(K_ESCAPE)
end
