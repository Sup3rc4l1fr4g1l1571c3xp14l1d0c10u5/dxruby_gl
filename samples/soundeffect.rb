# samples/soundeffect.rb - DXRuby classic_sample/soundeffect.rb のポート
# ZXCキーでファイル効果音、BNMキーでプログラム生成効果音を鳴らすサンプル
#
# 実行方法: ruby samples/soundeffect.rb（リポジトリルートから）

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', 'lib'))
require 'dxruby'

RESOURCES = File.join(File.dirname(__FILE__), '..', 'resources')
WAV_FILE  = File.join(RESOURCES, 'maou_se_system49.wav')
OGG_FILE  = File.join(RESOURCES, 'maou_game_battle21.ogg')

font = Font.new(18)

# SE ファイルロード（存在するものだけ）
s1 = File.exist?(WAV_FILE) ? SoundEffect.new(WAV_FILE) : nil
s2 = File.exist?(OGG_FILE) ? SoundEffect.new(OGG_FILE) : nil

# プログラム生成効果音（classic_sample 準拠）
# かきーん
v = 100.0
c = 60
f = 1300
g1 = SoundEffect.new(500) do
  c = c - 1
  if c < 0 then
    v = v - 0.2
    f = 1760
  end
  [f, v]
end

# 和音
g2 = SoundEffect.new(1000, WAVE_TRI) do # 低音は三角波
  [110, 80]
end
g2.add(WAVE_RECT) do # 矩形波
  [275, 40]
end
g2.add(WAVE_RECT) do # 矩形波
  [330, 40]
end

# 周波数変調
ff = 0
vv = 150.0
g3 = SoundEffect.new(500, WAVE_SIN) do
  ff = ff + 1
  vv = vv - 0.2
  [880 + Math.sin(ff) * 200, vv]
end

Window.caption = "SoundEffect Demo"

Window.loop do
  break if Input.key_down?(K_ESCAPE)

  s1&.play if Input.key_push?(K_Z)
  s2&.play if Input.key_push?(K_X)

  g1.play if Input.key_push?(K_B)
  g2.play if Input.key_push?(K_N)
  g3.play if Input.key_push?(K_M)

  Window.draw_font(10, 10, "SoundEffect Demo", font, {color: C_WHITE})
  Window.draw_font(10, 50, "Z: WAV (#{s1 ? File.basename(WAV_FILE) : 'なし'})", font,
    {color: (Input.key_down?(K_Z) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 80, "X: OGG (#{s2 ? File.basename(OGG_FILE) : 'なし'})", font,
    {color: (Input.key_down?(K_X) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 120, "B: 生成音 かきーん", font,
    {color: (Input.key_down?(K_B) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 150, "N: 生成音 和音", font,
    {color: (Input.key_down?(K_N) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 180, "M: 生成音 FM風", font,
    {color: (Input.key_down?(K_M) ? C_YELLOW : C_WHITE)})
  Window.draw_font(10, 450, "ESC: 終了", font, {color: C_GREEN})
end

s1&.dispose
s2&.dispose
[g1, g2, g3].each do |g|
  begin
    g.stop
    g.dispose unless g.disposed?
  rescue
  end
end
