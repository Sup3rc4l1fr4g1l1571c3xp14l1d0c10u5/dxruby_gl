# samples/sprite_simple.rb - DXRuby new_sample/sprite_simple.rb のポート
# 多数のスプライトが跳ね回るサンプル
# （オリジナルは ruby.png を読み込みます。画像は同梱していないため、
#   ここではプログラムでルビーの形を描いて使います）
#
# 実行方法: ruby samples/sprite_simple.rb（リポジトリルートから）

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', 'lib'))
require 'dxruby'

# 32x32 のルビーの絵（オリジナルでは Image.load("ruby.png")）
def make_ruby_image
  image = Image.new(32, 32)
  image.box_fill(8, 4, 23, 11, [255, 220, 40, 60])                   # 上面
  image.triangle_fill(1, 11, 8, 4, 8, 11, [255, 200, 30, 50])        # 左上
  image.triangle_fill(30, 11, 23, 4, 23, 11, [255, 200, 30, 50])     # 右上
  image.triangle_fill(1, 11, 30, 11, 16, 30, [255, 170, 0, 30])      # 下面
  image.triangle_fill(9, 12, 22, 12, 16, 26, [255, 230, 70, 90])     # 光の当たる面
  image.line(10, 6, 14, 6, [255, 255, 200, 200])                     # ハイライト
  image
end

# オリジナルのクラス名は Ruby ですが、Ruby 3.4 以降は組み込みの Ruby モジュールと
# 衝突するため RubySprite にしています。
class RubySprite < Sprite
  RT = RenderTarget.new(640, 480)
  MAX_X = 639 - 32
  MAX_Y = 479 - 32

  @@image = make_ruby_image

  def initialize
    super
    self.x = rand(MAX_X) + 1
    self.y = rand(MAX_Y) + 1
    self.image = @@image
    self.target = RT

    @dx = rand(2) * 2 - 1
    @dy = rand(2) * 2 - 1
  end

  def update
    self.x += @dx
    self.y += @dy
    if self.x <= 0 || MAX_X <= self.x
      @dx = -@dx
    end
    if self.y <= 0 || MAX_Y <= self.y
      @dy = -@dy
    end
  end
end

sprites = Array.new(100) { RubySprite.new }  # 100個（オリジナルは6000、重くなるため削減）

font = Font.new(24)

Window.caption = "Sprites (sprite_simple)"
Window.fps = 60

Window.loop do
  break if Input.key_push?(K_ESCAPE)

  Sprite.update(sprites)
  Sprite.draw(sprites)

  RubySprite::RT.update
  Window.draw(0, 0, RubySprite::RT)

  Window.drawFont(0, 0, Window.fps.to_s + " fps", font)
  Window.drawFont(0, 30, sprites.size.to_s + " objects", font)
  Window.drawFont(0, 60, Window.getLoad.to_i.to_s + " %", font)
end
