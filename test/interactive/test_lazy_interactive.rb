# test/interactive/test_lazy_interactive.rb - 遅延VRAM転送（lazy upload）対話テスト
#
# 実行方法:
#   ruby -Ilib test/interactive/test_lazy_interactive.rb
#   ruby -Ilib test/interactive/test_lazy_interactive.rb --auto   # 自動チェックのみ
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#
# 構成:
#   Part 1: GL 自動チェック（起動時に実行、コンソール＋0ページ目に結果表示）
#     test/unit/test_lazy_unit.rb と同等の検証を CHECKS 形式で行う。
#   Part 2: 各ページの描画・表示確認（遅延転送の可視化）
#
# 評価基準は test/README.md の「テスト評価フォーム（Lazy）」を参照。
# 仕様は doc/lazy_render.md を参照。
#
# LAZY_PAGE_DUMP=1: ヘッドレス検証用。各ページを2フレームずつ描画して
# 終了する（キー入力不要。ページ内で例外があれば非ゼロ終了）。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby_gl'
require 'tmpdir'

include DXRuby

# -------------------------------------------------------------------
# Part 1: GL 自動チェック（doc/lazy_render.md のふるまいを検証）
# -------------------------------------------------------------------

CHECKS = []
check = lambda do |name, cond|
  CHECKS << [name, !!cond]
  puts "#{cond ? 'PASS' : 'FAIL'}: #{name}"
end

begin
  # new 既定透明 / fill / set_pixel の分離
  img = Image.new(8, 6)
  check.call('new default transparent', img[0, 0] == [0, 0, 0, 0])
  img.fill([10, 20, 30])
  check.call('fill', img[0, 0] == [255, 10, 20, 30])
  img[2, 1] = [255, 0, 0]
  check.call('set_pixel', img[2, 1] == [255, 255, 0, 0])
  check.call('untouched', img[0, 0] == [255, 10, 20, 30])
  img.dispose

  # 連続書き換え（転送なしで合体されるパターン）
  m = Image.new(16, 16)
  m.fill([0, 0, 0])
  10.times { |i| m.line(0, i, 15, i, [i * 10, 0, 0]) }
  check.call('continuous lines', m[0, 5] == [255, 50, 0, 0])
  m.box_fill(2, 2, 5, 5, [0, 255, 0])
  check.call('box_fill', m[3, 3] == [255, 0, 255, 0])
  m.box(8, 8, 12, 12, [255, 0, 0])
  check.call('box outline', m[8, 8] == [255, 255, 0, 0] && m[10, 10] == [255, 0, 0, 0])
  m.circle_fill(12, 12, 2, [0, 0, 255])
  check.call('circle_fill', m[12, 12] == [255, 0, 0, 255])
  m.triangle_fill(0, 15, 7, 15, 0, 8, [255, 255, 0])
  check.call('triangle_fill', m[1, 14] == [255, 255, 255, 0])
  m.dispose

  # deep copy と共有ビューの意味論
  base = Image.new(8, 6)
  base.fill([1, 2, 3])
  v = base.slice(2, 1, 4, 3)
  v[0, 0] = [9, 9, 9]
  check.call('deep slice independent', base[2, 1] == [255, 1, 2, 3] && v[0, 0] == [255, 9, 9, 9])
  v.dispose
  tiles = base.slice_tiles(2, 2, true)
  tiles[0][0, 0] = [9, 9, 9]
  check.call('shared write visible via base', base[0, 0] == [255, 9, 9, 9])
  base[1, 1] = [7, 7, 7]
  check.call('base write visible via shared', tiles[0][1, 1] == [255, 7, 7, 7])
  base.dispose
  check.call('shared survives base dispose', tiles[0][0, 0] == [255, 9, 9, 9])
  tiles.each(&:dispose)

  # ブリット系 / 色変換系
  src = Image.new(4, 4)
  src.fill([100, 100, 100])
  src[1, 1] = [200, 0, 0]
  dst = Image.new(6, 6)
  dst.fill([0, 0, 0])
  dst.copy_rect(2, 2, src)
  check.call('copy_rect', dst[3, 3] == [255, 200, 0, 0])
  dst2 = Image.new(6, 6)
  dst2.fill([0, 0, 0])
  dst2.draw(1, 1, src)
  check.call('draw blit', dst2[2, 2] == [255, 200, 0, 0])
  src.dispose
  dst.dispose
  dst2.dispose
  k = Image.new(2, 2, [255, 255, 0, 0])
  k.set_color_key([255, 0, 0])
  check.call('set_color_key', k[0, 0] == [0, 255, 0, 0])
  k.dispose

  # 共有ビューの保存往復（旧実装のオーバーフロー回帰）
  Dir.mktmpdir do |dir|
    b = Image.new(8, 6)
    b.fill([1, 2, 3])
    t = b.slice_tiles(2, 2, true)
    p1 = File.join(dir, 'lazy_view.png')
    t[0].save(p1)
    loaded = Image.load(p1)
    check.call('shared save roundtrip',
      loaded.width == 4 && loaded.height == 3 && loaded[0, 0] == [255, 1, 2, 3])
    loaded.dispose
    t.each(&:dispose)
    b.dispose
  end

  # 描画を挟んでも CPU 内容が保たれる（EnsureUploaded 経路）
  g = Image.new(16, 16)
  g.fill([0, 0, 0])
  g.box_fill(2, 2, 5, 5, [0, 255, 0])
  frames = 0
  Window.loop do
    Window.draw(0, 0, g)
    Window.draw_ex(50, 50, g, { angle: 30, scale_x: 1.5, scale_y: 1.5 })
    frames += 1
    break if frames >= 3
  end
  check.call('post-render cpu intact', g[3, 3] == [255, 0, 255, 0])
  g.dispose
rescue => e
  CHECKS << ["EXCEPTION: #{e.class}: #{e.message}", false]
  puts "EXCEPTION: #{e.class}: #{e.message}"
  puts e.backtrace.first(5)
end

AUTO_FAIL = CHECKS.count { |_, ok| !ok }
puts "AUTO: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed"

if ARGV.include?('--auto') || ENV['LAZY_AUTO'] == '1'
  DXRubyGL.window_shutdown
  exit(AUTO_FAIL.zero? ? 0 : 1)
end

# -------------------------------------------------------------------
# Part 2: ページ式の可視化確認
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

add_test('連続書き換え', '毎フレーム100超の描画命令後の絵が滑らかに動くこと') do |font, frame|
  Window.draw_font(10, 10, 'Test: 連続書き換え（遅延転送の主戦場）', font, { color: C_WHITE })
  $lz_anim ||= Image.new(160, 120)
  # 毎フレーム大量の CPU 書き換え → 描画時に1回だけ転送されるパターン
  120.times do |yy|
    shade = ((yy + frame * 2) % 120 * 2) % 256
    $lz_anim.line(0, yy, 159, yy, [shade, 40, 120])
  end
  cx = 80 + (60 * Math.sin(frame * 0.08)).to_i
  cy = 60 + (40 * Math.cos(frame * 0.06)).to_i
  $lz_anim.circle_fill(cx, cy, 14, [255, 255, 0])
  $lz_anim.box(0, 0, 159, 119, [255, 255, 255])
  Window.draw(40, 60, $lz_anim)
  Window.draw_scale(240, 60, $lz_anim, 2.0, 2.0)
  Window.draw_font(40, 200, '左: 等倍 右: 2倍（同じImage）', font, { color: C_WHITE })
  Window.draw_font(40, 230, "frame=#{frame}（数字が進み円が動けば転送正常）", font,
    { color: C_CYAN })
end

add_test('共有タイル', '原本への追記が共有タイル側に即時反映されること') do |font, frame|
  Window.draw_font(10, 10, 'Test: 共有タイル', font, { color: C_WHITE })
  $lz_base ||= begin
    img = Image.new(128, 128)
    img.box_fill(0, 0, 127, 127, [40, 40, 40])
    img.box_fill(0, 0, 63, 63, [255, 0, 0])
    img.box_fill(64, 0, 127, 63, [0, 255, 0])
    img.box_fill(0, 64, 63, 127, [0, 0, 255])
    img.box_fill(64, 64, 127, 127, [255, 255, 0])
    img
  end
  # 原本だけを毎フレーム書き換える（共有ビューは触らない）
  mx = (frame * 2) % 112
  $lz_base.box_fill(0, 100, 127, 110, [40, 40, 40])
  $lz_base.box_fill(mx, 100, mx + 15, 110, [255, 255, 255])
  $lz_tiles ||= $lz_base.slice_tiles(2, 2, true)
  $lz_tiles.each_with_index do |t, i|
    Window.draw(50 + (i % 2) * 64, 80 + (i / 2) * 64, t)
  end
  Window.draw(300, 80, $lz_base)
  Window.draw_font(50, 230, '左: 共有タイル2x2 右: 原本（白帯が動けば一貫性正常）', font,
    { color: C_WHITE })
end

add_test('GPU同期', '加工直後の draw/draw_ex/to_image が最新絵になること') do |font, frame|
  Window.draw_font(10, 10, 'Test: GPU同期', font, { color: C_WHITE })
  $lz_src ||= Image.new(64, 64)
  $lz_src.box_fill(0, 0, 63, 63, [30, 30, 90])
  $lz_src.circle_fill(32 + (20 * Math.sin(frame * 0.1)).to_i, 32, 12, [0, 255, 255])
  $lz_src.box(0, 0, 63, 63, [255, 255, 255])
  Window.draw(50, 80, $lz_src)
  Window.draw_font(50, 150, 'draw等倍', font, { color: C_WHITE })
  Window.draw_rot(180, 80, $lz_src, frame % 360)
  Window.draw_font(180, 150, 'draw_rot回転', font, { color: C_WHITE })
  $lz_rt ||= RenderTarget.new(64, 64)
  $lz_rt.draw(0, 0, $lz_src)
  $lz_rt.update
  if frame % 10 == 1 || $lz_copy.nil?
    $lz_copy.dispose unless $lz_copy.nil?
    $lz_copy = $lz_rt.to_image
  end
  Window.draw(330, 80, $lz_copy) unless $lz_copy.nil?
  Window.draw_font(330, 150, 'RT経由to_image', font, { color: C_WHITE })
  Window.draw_font(50, 200, '3種とも円が動き、枠と一致すれば同期正常', font, { color: C_CYAN })
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
# LAZY_PAGE_DUMP=1: ヘッドレス検証用。各ページを2フレームずつ描画して
# 終了する（キー入力不要。ページ内で例外があれば非ゼロ終了）。
if ENV['LAZY_PAGE_DUMP'] == '1'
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
Window.caption = 'DXRuby GL Lazy対話テスト'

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
