# samples/minsample.rb - DXRuby classic_sample/minsample.rb のポート
# オリジナルとの違いは、require の差し替えと、画像の用意の仕方だけです
# （オリジナルは data.png を読み込みます。画像は同梱していないため、
#   ここではプログラムで簡単なキャラクタを描いて使います）。
#
# 実行方法: ruby samples/minsample.rb（リポジトリルートから）
#
# オリジナルの内容:
#   カーソルキーで画像を移動するだけのサンプル

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', 'lib'))
require 'dxruby'  # lib/dxruby.rb → dxruby_gl を読み込む

x = 0
y = 0
# 32x32 のキャラクタ画像（オリジナルでは image = Image.load("data.png")）
image = Image.new(32, 32)
image.circle_fill(16, 16, 15, C_YELLOW)       # 顔
image.circle_fill(11, 12, 3, C_BLACK)         # 左目
image.circle_fill(21, 12, 3, C_BLACK)         # 右目
image.box_fill(10, 21, 22, 23, C_BLACK)       # 口

Window.loop do
  x = x + Input.x
  y = y + Input.y
  Window.draw(x, y, image)
  break if Input.key_push?(K_ESCAPE)
end
