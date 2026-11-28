# samples/sprite_collision1.rb - DXRuby new_sample/sprite_collision1.rb のポート
# スプライト衝突検出デモ
#
# 実行方法: ruby samples/sprite_collision1.rb（リポジトリルートから）

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', 'lib'))
require 'dxruby'

class CollisionObject < Sprite
  def initialize(image)
    super(rand(Window.width - image.width), rand(Window.height - image.height), image)
    @hit = false
    @dx = (rand(4) * 2 - 3) / 4.0
    @dy = (rand(4) * 2 - 3) / 4.0
  end

  def update
    self.x += @dx
    self.y += @dy
    @dx = -@dx if self.x <= 0 || self.x >= Window.width - self.image.width
    @dy = -@dy if self.y <= 0 || self.y >= Window.height - self.image.height
  end
end

class Box < CollisionObject
  @@image1 = Image.new(30, 30, [255, 200, 0, 0])
  @@image2 = Image.new(30, 30, [255, 255, 255])

  def initialize
    super(@@image1)
    self.scale_x = rand(2.0) + 1
    self.scale_y = rand(2.0) + 1
    self.center_x = rand(self.image.width)
    self.center_y = rand(self.image.height)
    self.angle = rand(360)
    @rot_speed = (rand(2.0) + 1) * 2 - 3
  end

  def update
    super
    self.angle += @rot_speed
    self.image = @@image1
  end

  def hit(d)
    self.image = @@image2
  end
end

class Circle < CollisionObject
  @@image1 = Image.new(30, 30).circle_fill(15, 15, 15, [255, 200, 0])
  @@image2 = Image.new(30, 30).circle_fill(15, 15, 15, [255, 255, 255])

  def initialize
    super(@@image1)
    self.collision = [15, 15, 15]
    self.scale_x = rand(2.0) + 1
    self.scale_y = rand(2.0) + 1
    self.center_x = rand(self.image.width)
    self.center_y = rand(self.image.height)
    self.angle = rand(360)
    @rot_speed = (rand(2.0) + 1) * 2 - 3
  end

  def update
    super
    self.angle += @rot_speed
    self.image = @@image1
  end

  def hit(d)
    self.image = @@image2
  end
end

font = Font.new(18)

boxes   = Array.new(5) { Box.new }
circles = Array.new(5) { Circle.new }

Window.caption = "Sprite Collision Demo"
Window.fps = 60

Window.loop do
  break if Input.key_push?(K_ESCAPE)

  Sprite.update(boxes)
  Sprite.update(circles)
  Sprite.check(boxes, circles)
  Sprite.draw(boxes)
  Sprite.draw(circles)

  Window.draw_font(0, 0, "#{Window.fps} fps", font, {color: C_WHITE})
  Window.draw_font(0, 24, "ESC: 終了", font, {color: C_WHITE})
end
