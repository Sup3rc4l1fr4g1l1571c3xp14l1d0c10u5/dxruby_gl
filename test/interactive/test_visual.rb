# test/interactive/test_visual.rb - ビジュアルテスト（人間による目視確認が必要）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_visual.rb
#
# 各テストケースはキー操作で切り替えます。
#   SPACE: 次のテストへ
#   ESC: 終了
#
# 評価基準: 各テストの期待する表示が正しく描画されているか目視確認してください。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby_gl'

include DXRuby

# テストケース定義
TESTS = []

def add_test(name, description, &block)
  TESTS << { name: name, description: description, proc: block }
end

# -------------------------------------------------------------------
# テスト定義
# -------------------------------------------------------------------

add_test("Window基本", "640x480の灰色背景が表示されること") do |font, frame|
  Window.draw_font(10, 10, "Test: Window基本", font, {color: C_WHITE})
  Window.draw_font(10, 40, "640x480ウィンドウ / 背景色: 灰色", font, {color: C_YELLOW})
  Window.draw_font(10, 70, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("Line描画", "色と位置が正しい直線が描画されること") do |font, frame|
  Window.draw_font(10, 10, "Test: Line描画", font, {color: C_WHITE})
  # 水平線 (赤)
  Window.draw_line(50, 100, 590, 100, C_RED)
  Window.draw_font(50, 80, "水平線 (赤)", font, {color: C_RED})
  # 垂直線 (緑)
  Window.draw_line(320, 120, 320, 400, C_GREEN)
  Window.draw_font(325, 150, "垂直線 (緑)", font, {color: C_GREEN})
  # 斜め線 (青)
  Window.draw_line(100, 200, 500, 400, C_BLUE)
  Window.draw_font(100, 210, "斜め線 (青)", font, {color: C_BLUE})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("Box/BoxFill描画", "枠線と塗りつぶし矩形が描画されること") do |font, frame|
  Window.draw_font(10, 10, "Test: Box/BoxFill描画", font, {color: C_WHITE})
  # 枠線 (黄)
  Window.draw_box(50, 50, 200, 150, C_YELLOW)
  Window.draw_font(50, 155, "枠線 (黄)", font, {color: C_YELLOW})
  # 塗りつぶし (シアン)
  Window.draw_box_fill(250, 50, 400, 150, C_CYAN)
  Window.draw_font(250, 155, "塗りつぶし (シアン)", font, {color: C_CYAN})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("Circle/CircleFill描画", "枠円と塗りつぶし円が描画されること") do |font, frame|
  Window.draw_font(10, 10, "Test: Circle/CircleFill描画", font, {color: C_WHITE})
  # 枠円 (白)
  Window.draw_circle(160, 240, 80, C_WHITE)
  Window.draw_font(100, 330, "枠円 (白)", font, {color: C_WHITE})
  # 塗りつぶし (マゼンタ)
  Window.draw_circle_fill(400, 240, 60, C_MAGENTA)
  Window.draw_font(350, 310, "塗りつぶし (マゼンタ)", font, {color: C_MAGENTA})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("Image.new/描画", "赤・緑・青の正方形3つが描画されること") do |font, frame|
  Window.draw_font(10, 10, "Test: Image.new/描画", font, {color: C_WHITE})
  $img_r ||= Image.new(60, 60, C_RED)
  $img_g ||= Image.new(60, 60, C_GREEN)
  $img_b ||= Image.new(60, 60, C_BLUE)
  Window.draw(50,  100, $img_r)
  Window.draw(150, 100, $img_g)
  Window.draw(250, 100, $img_b)
  Window.draw_font(50,  165, "赤", font, {color: C_RED})
  Window.draw_font(150, 165, "緑", font, {color: C_GREEN})
  Window.draw_font(250, 165, "青", font, {color: C_BLUE})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("Image.new CPUドロー", "Image上にline/box/circle描画ができること") do |font, frame|
  Window.draw_font(10, 10, "Test: Image.new CPUドロー", font, {color: C_WHITE})
  $cpu_draw_img ||= begin
    img = Image.new(200, 200)
    img.box_fill(0, 0, 199, 199, [30, 30, 30])
    img.box(5, 5, 194, 194, C_WHITE)
    img.line(0, 0, 199, 199, C_RED)
    img.line(199, 0, 0, 199, C_GREEN)
    img.circle(100, 100, 60, C_YELLOW)
    img.circle_fill(100, 100, 20, C_CYAN)
    img
  end
  Window.draw(220, 100, $cpu_draw_img)
  Window.draw_font(220, 305, "line/box/circle on Image", font, {color: C_WHITE})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("draw_ex (回転/拡縮)", "回転・拡縮した画像が描画されること") do |font, frame|
  Window.draw_font(10, 10, "Test: draw_ex (回転/拡縮)", font, {color: C_WHITE})
  # 毎フレームImage.newするとちらつくのでキャッシュ
  $draw_ex_img ||= Image.new(40, 40).box_fill(0, 0, 39, 39, C_RED).box(0, 0, 39, 39, C_WHITE)
  img = $draw_ex_img
  angle = (frame * 2) % 360
  # 回転
  Window.draw_ex(200, 200, img, angle: angle.to_f)
  Window.draw_font(160, 250, "回転 angle=#{angle}", font, {color: C_WHITE})
  # 拡縮
  Window.draw_ex(400, 200, img, scale_x: 2.0, scale_y: 1.5)
  Window.draw_font(360, 250, "scale 2.0x1.5", font, {color: C_WHITE})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了 (回転アニメあり)", font, {color: C_GREEN})
end

add_test("Font描画", "フォントサイズ違いのテキストが描画されること") do |font, frame|
  Window.draw_font(10, 10, "Test: Font描画", font, {color: C_WHITE})
  f1 = Font.new(14)
  f2 = Font.new(24)
  f3 = Font.new(36)
  Window.draw_font(10, 60,  "Font size 14 - Hello DXRuby GL", f1, {color: C_WHITE})
  Window.draw_font(10, 100, "Font size 24 - Hello DXRuby GL", f2, {color: C_YELLOW})
  Window.draw_font(10, 150, "Font size 36 - Hello DXRuby GL", f3, {color: C_CYAN})
  Window.draw_font(10, 210, "日本語テスト: こんにちは世界！", f2, {color: C_GREEN})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("RenderTarget", "レンダーターゲットに描画した内容が画面に表示されること") do |font, frame|
  Window.draw_font(10, 10, "Test: RenderTarget", font, {color: C_WHITE})
  rt = RenderTarget.new(200, 150)
  rt.bgcolor = [20, 20, 80]
  rt.draw_box_fill(0, 0, 199, 149, [20, 20, 80])
  rt.draw_box(5, 5, 194, 144, C_CYAN)
  rt.draw_font(10, 20, "RenderTarget", font, C_WHITE)
  rt.draw_font(10, 50, "内部描画", font, C_YELLOW)
  rt.draw_circle(100, 110, 30, C_MAGENTA)
  rt.update
  Window.draw(50, 100, rt)
  Window.draw(300, 100, rt)
  Window.draw_font(50, 260, "左右に同じRTが表示されること", font, {color: C_WHITE})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("Sprite基本", "スプライトがアニメーションすること") do |font, frame|
  Window.draw_font(10, 10, "Test: Sprite基本", font, {color: C_WHITE})
  $sprite_img ||= Image.new(30, 30).circle_fill(15, 15, 15, C_RED)

  x = 320 + (Math.sin(frame * 0.05) * 200).to_i
  y = 240 + (Math.cos(frame * 0.05) * 100).to_i
  sp = Sprite.new(x, y, $sprite_img)
  sp.draw

  Window.draw_font(10, 50, "円が楕円軌道を移動すること", font, {color: C_WHITE})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了 (アニメあり)", font, {color: C_GREEN})
end

add_test("Sound (効果音)", "SE再生: Zキーで wav/ogg/mp3/flacを再生") do |font, frame|
  Window.draw_font(10, 10, "Test: Sound/SoundEffect", font, {color: C_WHITE})

  resources = File.join(File.dirname(__FILE__), '..', '..', 'resources')
  wav_path  = File.join(resources, 'maou_se_system49.wav')
  ogg_path  = File.join(resources, 'maou_game_battle21.ogg')
  mp3_path  = File.join(resources, 'maou_game_battle21.mp3')
  flac_path = File.join(resources, 'hires_sample_44_1kHz_24bit.flac')

  $se_wav  ||= (File.exist?(wav_path)  ? SoundEffect.new(wav_path)  : nil)
  $se_ogg  ||= (File.exist?(ogg_path)  ? SoundEffect.new(ogg_path)  : nil)
  $se_mp3  ||= (File.exist?(mp3_path)  ? SoundEffect.new(mp3_path)  : nil)
  $se_flac ||= (File.exist?(flac_path) ? SoundEffect.new(flac_path) : nil)

  Window.draw_font(10, 60,  "Z: wav  (#{File.exist?(wav_path)  ? 'OK' : 'なし'})", font,
    {color: (Input.key_push?(K_Z) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 90,  "X: ogg  (#{File.exist?(ogg_path)  ? 'OK' : 'なし'})", font,
    {color: (Input.key_push?(K_X) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 120, "C: mp3  (#{File.exist?(mp3_path)  ? 'OK' : 'なし'})", font,
    {color: (Input.key_push?(K_C) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 150, "V: flac (#{File.exist?(flac_path) ? 'OK' : 'なし'})", font,
    {color: (Input.key_push?(K_V) ? C_YELLOW : C_WHITE)})

  $se_wav.play  if Input.key_push?(K_Z) && $se_wav
  $se_ogg.play  if Input.key_push?(K_X) && $se_ogg
  $se_mp3.play  if Input.key_push?(K_C) && $se_mp3
  $se_flac.play if Input.key_push?(K_V) && $se_flac

  Window.draw_font(10, 450, "各キーを押して音が鳴ることを確認 / SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

add_test("Input確認", "キー/マウス入力が正しく検出されること") do |font, frame|
  Window.draw_font(10, 10, "Test: Input", font, {color: C_WHITE})
  Window.draw_font(10, 50, "方向キー: Input.x=#{Input.x} Input.y=#{Input.y}", font, {color: C_WHITE})
  Window.draw_font(10, 80,
    "マウス: X=#{Input.mouse_pos_x} Y=#{Input.mouse_pos_y} " \
    "L=#{Input.mouse_down?(M_LBUTTON)} R=#{Input.mouse_down?(M_RBUTTON)}", font, {color: C_WHITE})
  Window.draw_font(10, 110,
    "スペース(hold)=#{Input.key_down?(K_SPACE)} / Z(push)=#{Input.key_push?(K_Z)}", font, {color: C_WHITE})
  Window.draw_font(10, 140, "上下左右キーを押すと数値が変わること", font, {color: C_YELLOW})
  Window.draw_font(10, 450, "PASS? SPACE=次へ ESC=終了", font, {color: C_GREEN})
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
Window.bgcolor = [40, 40, 40]
Window.caption = "DXRuby GL ビジュアルテスト"

font = Font.new(18)
test_idx = 0
frame = 0

Window.loop do
  frame += 1

  # テスト番号表示
  Window.draw_font(10, 430, "テスト #{test_idx + 1}/#{TESTS.size}: #{TESTS[test_idx][:name]}", font, {color: C_CYAN})

  # テスト実行
  begin
    TESTS[test_idx][:proc].call(font, frame)
  rescue => e
    Window.draw_font(10, 200, "ERROR: #{e.message[0, 60]}", font, {color: C_RED})
    Window.draw_font(10, 225, e.backtrace.first.to_s[0, 80], font, {color: C_RED})
  end

  # テスト切り替え
  if Input.key_push?(K_SPACE)
    test_idx = (test_idx + 1) % TESTS.size
    frame = 0
    # キャッシュ変数をクリア
    $se_wav = $se_ogg = $se_mp3 = $se_flac = nil
    $draw_ex_img = $cpu_draw_img = nil
    $img_r = $img_g = $img_b = nil
    $sprite_img = nil
  end

  break if Input.key_push?(K_ESCAPE)
end
