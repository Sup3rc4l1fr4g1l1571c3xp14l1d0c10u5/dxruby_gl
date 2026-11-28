# test/interactive/test_window_interactive.rb - Window API 対話テスト（目視確認）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_window_interactive.rb
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#   各ページ固有の操作はページ内に表示（矢印キー、S/O/F 等）
#
# 構成:
#   Part 1: close_cancel デモ (Window.loop(true) + Input.requested_close?)
#   Part 2: 各 API の描画・表示確認ページ
#
# 評価基準は test/README.md の「テスト評価フォーム（Window）」を参照。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby_gl'
require 'tmpdir'

include DXRuby

# -------------------------------------------------------------------
# Part 1: close_cancel デモ
# X ボタンで閉じる操作をしてもループが継続し、
# Input.requested_close? で検出できることを確認する。
# ESC で Part 2 へ進む。
# -------------------------------------------------------------------

font_cc = Font.new(18)
cc_count = 0

Window.caption = 'Window対話テスト (1/2: close_cancel)'
Window.loop(true) do
  Window.draw_box_fill(0, 0, 640, 480, [30, 30, 60])
  Window.draw_font(10, 10, 'Part 1: close_cancel デモ', font_cc, {color: C_WHITE})
  Window.draw_font(10, 50, 'Xボタン(閉じる)を押しても終了しないこと', font_cc, {color: C_YELLOW})
  Window.draw_font(10, 80, "検出回数: #{cc_count}", font_cc, {color: C_CYAN})
  Window.draw_font(10, 120, 'ESC: Part 2 へ進む', font_cc, {color: C_GREEN})
  if Input.requested_close?
    cc_count += 1
  end
  break if Input.key_push?(K_ESCAPE)
end

# -------------------------------------------------------------------
# Part 2: ページ式 API 確認
# -------------------------------------------------------------------

TESTS = []

def add_test(name, description, &block)
  TESTS << {name: name, description: description, proc: block}
end

add_test('プロパティ表示', '各種getterの値が表示されること') do |font, frame|
  modes = Window.get_screen_modes
  cur = Window.get_current_modes
  lines = [
    "x=#{Window.x} y=#{Window.y} width=#{Window.width} height=#{Window.height}",
    "caption=#{Window.caption} scale=#{Window.scale}",
    "fps=#{Window.fps.inspect} real_fps=#{Window.real_fps}",
    "frameskip?=#{Window.frameskip?} bgcolor=#{Window.bgcolor.inspect}",
    "min_filter=#{Window.min_filter} mag_filter=#{Window.mag_filter}",
    "ox=#{Window.ox} oy=#{Window.oy}",
    "running_time=#{Window.running_time.round}ms active?=#{Window.active?}",
    "created?=#{Window.created?} closed?=#{Window.closed?}",
    "windowed?=#{Window.windowed?} full_screen?=#{Window.full_screen?}",
    "screen_modes=#{modes.length}件 current=#{cur.inspect}",
    "before_call=#{Window.before_call.size} after_call=#{Window.after_call.size}",
  ]
  Window.draw_font(10, 10, 'Test: プロパティ表示', font, {color: C_WHITE})
  lines.each_with_index do |s, i|
    Window.draw_font(10, 45 + i * 28, s, font, {color: C_CYAN})
  end
end

add_test('ox/oyスクロール', '矢印キーで描画全体がスクロールすること') do |font, frame|
  Window.ox += Input.x * 4
  Window.oy += Input.y * 4
  0.step(600, 40) do |x|
    Window.draw_line(x, 0, x, 480, [60, 60, 60])
  end
  0.step(480, 40) do |y|
    Window.draw_line(0, y, 640, y, [60, 60, 60])
  end
  Window.draw_box_fill(100, 100, 200, 200, C_RED)
  Window.draw_font(10, 10, 'Test: ox/oyスクロール', font, {color: C_WHITE})
  Window.draw_font(10, 40, "ox=#{Window.ox} oy=#{Window.oy} (矢印キーで変更)", font, {color: C_YELLOW})
  Window.draw_font(10, 450, 'SPACE=次へ (ox/oyは0に戻ります)', font, {color: C_GREEN})
end

add_test('draw_scale/draw_rot中心指定', '中心指定あり/なしの違いが分かること') do |font, frame|
  $cc_img ||= Image.new(60, 30, C_RED)
  angle = (frame * 2) % 360
  Window.draw_font(10, 10, 'Test: 中心指定', font, {color: C_WHITE})
  # 回転: 左=中心省略(画像中心)、右=左上(0,0)中心
  Window.draw_rot(150, 200, $cc_img, angle)
  Window.draw_rot(400, 200, $cc_img, angle, 0, 0)
  Window.draw_font(110, 260, '中心省略', font, {color: C_WHITE})
  Window.draw_font(370, 260, '中心(0,0)', font, {color: C_WHITE})
  # 拡縮: 左=等倍、右=2倍・中心(0,0)
  Window.draw_scale(150, 330, $cc_img, 1.0, 1.0)
  Window.draw_scale(400, 330, $cc_img, 2.0, 2.0, 0, 0)
  Window.draw_font(110, 420, '等倍', font, {color: C_WHITE})
  Window.draw_font(370, 420, '2倍 中心(0,0)', font, {color: C_WHITE})
end

add_test('draw_exブレンド+色', '合成方法と色ティントの違いが分かること') do |font, frame|
  $bl_img ||= Image.new(80, 40, [200, 200, 255])
  Window.draw_box_fill(0, 0, 640, 480, [40, 40, 40])
  Window.draw_font(10, 10, 'Test: draw_ex', font, {color: C_WHITE})
  %i[alpha none add add2 sub sub2].each_with_index do |blend, i|
    x = 20 + (i % 3) * 210
    y = 60 + (i / 3) * 120
    Window.draw_box_fill(x, y, x + 100, y + 60, [0, 120, 0])
    Window.draw_ex(x + 10, y + 10, $bl_img, {blend: blend})
    Window.draw_font(x, y + 65, blend.to_s, font, {color: C_WHITE})
  end
  Window.draw_ex(20, 320, $bl_img, {color: [255, 0, 0]})
  Window.draw_ex(220, 320, $bl_img, {color: [0, 255, 0], angle: 15})
  Window.draw_font(20, 370, '赤ティント', font, {color: C_WHITE})
  Window.draw_font(220, 370, '緑+15度', font, {color: C_WHITE})
end

add_test('draw_font/doc形式', 'doc形式の描画・edge・shadow・改行無視の確認') do |font, frame|
  Window.draw_font(10, 10, 'Test: draw_font', font, {color: C_WHITE})
  Window.draw_font(10, 60, '色付き (黄)', font, {color: C_YELLOW})
  f2 = Font.new(28)
  Window.draw_font(10, 100, 'サイズ28', f2, {color: C_CYAN})
  Window.draw_font_ex(10, 150, 'エッジ付き', f2, {color: C_WHITE, edge: true, edge_color: [0, 0, 0]})
  Window.draw_font_ex(10, 200, '影付き', f2, {color: C_WHITE, shadow: true})
  # draw_font_ex は改行を無視する（"AB" と1行で表示されること）
  Window.draw_font_ex(10, 250, "A\nB", f2, {color: C_GREEN})
  Window.draw_font(10, 300, "↓AとBが1行で表示されればOK", font, {color: C_GREEN})
  # draw_font は改行を描画する
  Window.draw_font(10, 340, "1行目\n2行目", font, {color: C_MAGENTA})
end

add_test('draw_tile/draw_morph', 'タイル自動サイズとモーフィングの確認') do |font, frame|
  $tile_imgs ||= [Image.new(32, 32, C_RED), Image.new(32, 32, C_BLUE)]
  Window.draw_font(10, 10, 'Test: tile/morph', font, {color: C_WHITE})
  # size_x/size_y=nil で自動算出
  Window.draw_tile(10, 50, [[0, 1], [1, 0]], $tile_imgs, 0, 0, nil, nil)
  Window.draw_font(10, 160, 'tile (size自動)', font, {color: C_WHITE})
  wob = Math.sin(frame * 0.05) * 20
  Window.draw_morph(300, 100, 420, 100 + wob, 420, 220, 300, 220 - wob,
    $tile_imgs[0], {dividex: 4, dividey: 4})
  Window.draw_font(300, 240, 'morph', font, {color: C_WHITE})
end

add_test('スクリーンショット', 'Sキーで保存されること') do |font, frame|
  Window.draw_font(10, 10, 'Test: screenshot', font, {color: C_WHITE})
  Window.draw_font(10, 50, 'Sキー: PNG/JPG保存', font, {color: C_YELLOW})
  Window.draw_font(10, 80, $shot_msg.to_s, font, {color: C_CYAN})
  if Input.key_push?(K_S)
    png = File.join(Dir.tmpdir, 'dxruby_gl_shot.png')
    jpg = File.join(Dir.tmpdir, 'dxruby_gl_shot.jpg')
    Window.get_screen_shot(png, FORMAT_PNG)
    Window.get_screen_shot(jpg)
    $shot_msg = "保存: #{png} (#{File.size(png)}B), #{jpg} (#{File.size(jpg)}B)"
  end
end

add_test('ダイアログ', 'O/S/Fキーで各ダイアログが開くこと') do |font, frame|
  Window.draw_font(10, 10, 'Test: dialog', font, {color: C_WHITE})
  Window.draw_font(10, 50, 'O: 開く / S: 保存 / F: フォルダ', font, {color: C_YELLOW})
  Window.draw_font(10, 80, "結果: #{$dlg_msg}", font, {color: C_CYAN})
  filter = [['画像ファイル(*.png;*.jpg)', '*.png;*.jpg'], ['全てのファイル(*.*)', '*.*']]
  if Input.key_push?(K_O)
    $dlg_msg = "open=#{Window.open_filename(filter, '開く').inspect}"
  end
  if Input.key_push?(K_S)
    $dlg_msg = "save=#{Window.save_filename(filter, '保存').inspect}"
  end
  if Input.key_push?(K_F)
    $dlg_msg = "folder=#{Window.folder_dialog('フォルダ選択', Dir.tmpdir).inspect}"
  end
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
Window.bgcolor = [40, 40, 40]
Window.caption = 'Window対話テスト (2/2)'
Window.ox = 0
Window.oy = 0

font = Font.new(18)
$shot_msg = '(未保存)'
$dlg_msg = '(未実行)'
test_idx = 0
frame = 0

Window.loop do
  frame += 1

  Window.draw_font(10, 430, "テスト #{test_idx + 1}/#{TESTS.size}: #{TESTS[test_idx][:name]}", font, {color: C_CYAN})

  begin
    TESTS[test_idx][:proc].call(font, frame)
  rescue => e
    Window.draw_font(10, 200, "ERROR: #{e.message[0, 60]}", font, {color: C_RED})
    Window.draw_font(10, 225, e.backtrace.first.to_s[0, 80], font, {color: C_RED})
  end

  if Input.key_push?(K_SPACE)
    # ox/oyページの汚染を次ページに残さない
    Window.ox = 0
    Window.oy = 0
    test_idx = (test_idx + 1) % TESTS.size
    frame = 0
    $cc_img = nil
  end

  break if Input.key_push?(K_ESCAPE)
end
