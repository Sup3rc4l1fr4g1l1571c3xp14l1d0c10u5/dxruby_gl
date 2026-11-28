# test/interactive/test_sprite_interactive.rb - Sprite API 対話テスト（目視＋自動確認）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_sprite_interactive.rb
#   ruby -Ilib test/interactive/test_sprite_interactive.rb --auto   # 自動チェックのみ
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#   衝突判定ページでは矢印キー（またはパッド）で自機を移動できます。
#
# 構成:
#   Part 1: GL 自動チェック（起動時に実行、コンソール＋0ページ目に結果表示）
#   Part 2: 各 API の描画・表示確認ページ
#
# 評価基準は test/README.md の「テスト評価フォーム（Sprite）」を参照。
# 制約事項は doc/limitation.md §5 を参照。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby'

# -------------------------------------------------------------------
# Part 1: GL 自動チェック（doc/Sprite.md のふるまいを検証）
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
  img = Image.new(30, 20, [255, 255, 255])

  # center 既定値 = 画像中心 / 画像なし = nil
  sp = Sprite.new(10, 10, img)
  check.call('center defaults image center', sp.center_x == 15.0 && sp.center_y == 10.0)
  check.call('center nil without image', Sprite.new.center_x.nil?)
  sp.center_x = 5
  check.call('center explicit kept', sp.center_x == 5)

  # 画像矩形フォールバックの衝突判定
  a = Sprite.new(0, 0, img)
  b = Sprite.new(29, 19, img)
  c = Sprite.new(30, 20, img)
  check.call('image-bounds hit', (a === b) == true)
  check.call('image-bounds miss', (a === c) == false)
  check.call('instance check image-bounds', a.check(b) == [b])

  # 点形状の衝突判定（広相スキップの回帰。単体 test_point_collision_regression と対応）
  pa = Sprite.new(0, 0); pa.collision = [5, 5]
  pb = Sprite.new(5, 5); pb.collision = [0, 0]
  pc = Sprite.new(6, 5); pc.collision = [0, 0]
  check.call('point-point hit', (pa === pb) == true)
  check.call('point-point miss', (pa === pc) == false)
  pr = Sprite.new(0, 0); pr.collision = [3, 3, 10, 10]
  pe = Sprite.new(0, 0); pe.collision = [3, 3]
  po = Sprite.new(0, 0); po.collision = [11, 3]
  check.call('point on rect min edge hit', (pe === pr) == true)
  check.call('point outside rect miss', (po === pr) == false)

  # blend シンボル＋変形の描画パス（例外なくキューできること）
  %i[alpha none add add2 sub sub2].each do |sym|
    s = Sprite.new(0, 0, img)
    s.blend = sym
    s.angle = 10
    s.scale_x = 1.5
    s.draw
  end
  check.call('blend symbols + transform draw', true)
  Sprite.new(0, 0, img).draw
  check.call('plain draw', true)

  # shader 付き描画パス（例外なくキューできること＋param_hash 連携）
  sh_core = Shader::Core.new(<<~GLSL)
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    void main() { FragColor = texture(tex0, vTexCoord) * vColor; }
  GLSL
  sh = Shader.new(sh_core)
  ss = Sprite.new(0, 0, img)
  check.call('shader default nil', ss.shader.nil?)
  ss.shader = sh
  ss.angle = 15
  ss.draw
  check.call('shader draw', true)
  ss2 = Sprite.new(0, 0, img)
  ss2.shader = sh
  rt_sh = RenderTarget.new(64, 64)
  ss2.target = rt_sh
  ss2.draw
  rt_sh.update
  check.call('shader draw to RT target', rt_sh.to_image.get_pixel(15, 10) != 0)
  check.call('param_hash shader roundtrip', ss.param_hash[:shader].equal?(sh))
  check_raises.call('bad shader raises at draw', TypeError) do
    bad = Sprite.new(0, 0, img)
    bad.shader = 123
    bad.draw
  end

  # offset_sync / target
  o = Sprite.new(100, 100, img)
  o.center_x = 10
  o.offset_sync = true
  o.draw
  check.call('offset_sync draw', true)
  rt = RenderTarget.new(320, 240)
  t = Sprite.new(5, 5, img)
  t.target = rt
  check.call('target getter', t.target.equal?(rt))
  t.draw
  check.call('target RT draw', true)

  # RenderTarget を画像にした場合
  rtsrc = RenderTarget.new(64, 64)
  rtsrc.draw_box_fill(0, 0, 63, 63, [255, 0, 0])
  ri = Sprite.new(50, 50, rtsrc)
  check.call('RT image center', ri.center_x == 32.0 && ri.center_y == 32.0)
  ri.draw
  check.call('RT image draw', true)
  ra = Sprite.new(50, 50, rtsrc)
  rb = Sprite.new(60, 60, rtsrc)
  check.call('RT image-bounds collision', (ra === rb) == true)

  # alpha / visible
  v = Sprite.new(0, 0, img)
  v.alpha = 128
  v.visible = false
  v.draw
  check.call('invisible draw', true)
  check.call('draw returns self', v.draw.equal?(v))

  # param_hash（画像ありでも center は nil 保持）
  ph = Sprite.new(1, 2, img).param_hash
  check.call('param_hash keys (with shader)',
    ph.keys.sort_by(&:to_s) == %i[alpha angle blend center_x center_y offset_sync scale_x scale_y shader z].sort_by(&:to_s))
  check.call('param_hash center nil when unset', ph[:center_x].nil?)
  check.call('param_hash shader nil by default', ph[:shader].nil?)

  # dispose（例外なく破棄できること。破棄後の使用は禁止 §5.5 のため触れない）
  d = Sprite.new(0, 0, img)
  d.dispose
  check.call('dispose', true)

  # Sprite.update/draw/clean の一連（画像つき）
  enemies = [Sprite.new(0, 0, img), Sprite.new(100, 100, img)]
  Sprite.update(enemies)
  Sprite.draw(enemies)
  enemies.last.vanish
  Sprite.clean(enemies)
  check.call('update/draw/clean chain', enemies.size == 1)
rescue => e
  CHECKS << ["EXCEPTION: #{e.class}: #{e.message}", false]
  puts "EXCEPTION: #{e.class}: #{e.message}"
  puts e.backtrace.first(5)
end

AUTO_FAIL = CHECKS.count { |_, ok| !ok }
puts "AUTO: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed"

if ARGV.include?('--auto') || ENV['SPRITE_AUTO'] == '1'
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
  CHECKS.first(14).each do |name, ok|
    Window.draw_font(10, y, "#{ok ? 'PASS' : 'FAIL'}: #{name[0, 52]}", font,
      { color: ok ? C_GREEN : C_RED })
    y += 26
  end
  Window.draw_font(10, y + 6, "合計: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed", font,
    { color: AUTO_FAIL.zero? ? C_GREEN : C_RED })
end

add_test('基本描画と変形', '通常・回転・拡縮・中心指定の見た目が変わること') do |font, frame|
  Window.draw_font(10, 10, 'Test: 基本描画と変形', font, { color: C_WHITE })
  $sp_img ||= Image.new(60, 40, C_CYAN).box(0, 0, 59, 39, C_WHITE)
  s1 = Sprite.new(60, 100, $sp_img)
  s1.draw
  Window.draw_font(40, 150, 'plain', font, { color: C_WHITE })
  s2 = Sprite.new(200, 100, $sp_img)
  s2.angle = frame % 360
  s2.draw
  Window.draw_font(180, 150, 'angle回転', font, { color: C_WHITE })
  s3 = Sprite.new(340, 100, $sp_img)
  s3.scale_x = 1.5
  s3.scale_y = 0.7
  s3.draw
  Window.draw_font(320, 150, 'scale', font, { color: C_WHITE })
  s4 = Sprite.new(480, 100, $sp_img)
  s4.center_x = 0
  s4.center_y = 0
  s4.angle = frame % 360
  s4.draw
  Window.draw_font(440, 150, '左上中心で回転', font, { color: C_WHITE })
  s5 = Sprite.new(60, 250, $sp_img)
  s5.alpha = 128
  s5.draw
  Window.draw_font(40, 300, 'alpha=128', font, { color: C_WHITE })
  s6 = Sprite.new(200, 250, $sp_img)
  s6.visible = false
  s6.draw
  Window.draw_font(180, 300, 'visible=false(非表示)', font, { color: C_WHITE })
end

add_test('ブレンド', '6種の合成の違いが分かること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: ブレンド', font, { color: C_WHITE })
  $bl_bg ||= Image.new(640, 100, [40, 40, 120])
  $bl_fg ||= Image.new(60, 60, [200, 200, 80])
  Window.draw(0, 60, $bl_bg)
  %i[alpha none add add2 sub sub2].each_with_index do |sym, i|
    s = Sprite.new(30 + i * 100, 70, $bl_fg)
    s.blend = sym
    s.draw
    Window.draw_font(30 + i * 100, 140, sym.to_s, font, { color: C_WHITE })
  end
  Window.draw_font(30, 180, 'blendに文字列・整数も可（内部で数値化）', font, { color: C_CYAN })
end

add_test('中心とoffset_sync', 'OFFは左上基準、ONは中心基準で描画されること') do |font, frame|
  Window.draw_font(10, 10, 'Test: 中心とoffset_sync', font, { color: C_WHITE })
  $os_img ||= Image.new(50, 50, C_GREEN).box(0, 0, 49, 49, C_WHITE)
  x = 200 + (frame / 2 % 100)
  a = Sprite.new(x, 200, $os_img)
  a.center_x = 25
  a.center_y = 25
  a.angle = 30
  a.offset_sync = false
  a.draw
  Window.draw_font(120, 280, 'offset_sync=false（左上がx,y）', font, { color: C_WHITE })
  b = Sprite.new(x + 200, 200, $os_img)
  b.center_x = 25
  b.center_y = 25
  b.angle = 30
  b.offset_sync = true
  b.draw
  Window.draw_font(320, 280, 'offset_sync=true（中心がx,y）', font, { color: C_YELLOW })
  Window.draw_font(120, 310, "param_hash offset=#{a.param_hash[:offset_sync]}/#{b.param_hash[:offset_sync]}", font,
    { color: C_CYAN })
end

add_test('衝突判定', '自機を動かすと当たった敵が黄色になること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 衝突判定（矢印キーで自機を移動）', font, { color: C_WHITE })
  $col_player_img ||= Image.new(30, 30, C_CYAN).box(0, 0, 29, 29, C_WHITE)
  $col_enemy_img ||= Image.new(30, 30, C_RED).box(0, 0, 29, 29, C_WHITE)
  $col_hit_img ||= Image.new(30, 30, C_YELLOW).box(0, 0, 29, 29, C_WHITE)
  $col_player ||= Sprite.new(300, 200, $col_player_img)
  $col_player.collision = [0, 0, 29, 29]
  $col_enemies ||= Array.new(5) do |i|
    e = Sprite.new(100 + i * 90, 120, $col_enemy_img)
    e.collision = [0, 0, 29, 29]
    e
  end
  $col_player.x += Input.x * 4
  $col_player.y += Input.y * 4
  hit = Sprite.check([$col_player], $col_enemies)
  $col_player.image = hit ? $col_hit_img : $col_player_img
  $col_player.draw
  $col_enemies.each do |e|
    e.image = (e === $col_player) ? $col_hit_img : $col_enemy_img
    e.draw
  end
  Window.draw_font(10, 400, "check=#{hit} player=(#{$col_player.x.to_i},#{$col_player.y.to_i})", font,
    { color: hit ? C_YELLOW : C_WHITE })
end

add_test('点形状の衝突判定', '同一座標の点同士が当たり、離れた点は当たらないこと（回帰）') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 点形状の衝突判定', font, { color: C_WHITE })
  pa = Sprite.new(0, 0); pa.collision = [5, 5]
  pb = Sprite.new(5, 5); pb.collision = [0, 0]
  pc = Sprite.new(6, 5); pc.collision = [0, 0]
  pr = Sprite.new(0, 0); pr.collision = [3, 3, 10, 10]
  pe = Sprite.new(0, 0); pe.collision = [3, 3]
  rows = [
    ['point-point hit (5,5)==(5,5)', (pa === pb) == true],
    ['point-point miss (5,5)/=(6,5)', (pa === pc) == false],
    ['point on rect min edge hit', (pe === pr) == true],
  ]
  y = 50
  rows.each do |name, ok|
    Window.draw_font(30, y, "#{ok ? 'PASS' : 'FAIL'}: #{name}", font,
      { color: ok ? C_GREEN : C_RED })
    y += 30
  end
  # 目視用マーカー：点(5,5)と矩形[3,3,10,10]の位置関係
  Window.draw_box(3, 100, 10, 107, C_WHITE)
  Window.draw_pixel(5, 102, C_YELLOW)
  Window.draw_font(30, y + 10, '黄点が白枠内＝衝突（上記3件がPASSであること）', font, { color: C_CYAN })
end

add_test('RenderTarget連携', 'target描画とRT画像スプライトが見えること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: RenderTarget連携', font, { color: C_WHITE })
  $rt_src ||= begin
    r = RenderTarget.new(120, 90)
    r.draw_box_fill(0, 0, 119, 89, [120, 30, 30])
    r
  end
  $rt_dst ||= RenderTarget.new(200, 140)
  $rt_img ||= Image.new(50, 50, C_CYAN).circle_fill(25, 25, 24, C_WHITE)
  # target 指定：RT 上に描画
  s = Sprite.new(20, 20, $rt_img)
  s.target = $rt_dst
  s.draw
  $rt_dst.update
  Window.draw(40, 120, $rt_dst)
  Window.draw_font(40, 270, 'target=RT（RT上に描画→表示）', font, { color: C_WHITE })
  # RT を画像にしたスプライト：等倍ブリット（§5.4）
  rs = Sprite.new(300, 120, $rt_src)
  rs.draw
  Window.draw_font(300, 220, 'image=RT（等倍表示）', font, { color: C_YELLOW })
  Window.draw_font(300, 250, "center=(#{rs.center_x},#{rs.center_y})", font, { color: C_CYAN })
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
# SPRITE_PAGE_DUMP=1: ヘッドレス検証用。各ページを2フレームずつ描画して
# 終了する（キー入力不要。ページ内で例外があれば非ゼロ終了）。
if ENV['SPRITE_PAGE_DUMP'] == '1'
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
Window.caption = 'DXRuby GL Sprite対話テスト'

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
