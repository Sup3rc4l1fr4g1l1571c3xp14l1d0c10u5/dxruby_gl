# samples/sprite_collision2.rb - DXRuby new_sample/sprite_collision2.rb のポート
# 三角形・矩形・円のスプライト衝突デモ（マウスドラッグで移動）
#
# 実行方法: ruby samples/sprite_collision2.rb（リポジトリルートから）

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', 'lib'))
require 'dxruby'

class Box < Sprite
  def initialize(size)
    self.x = rand(639 - size)
    self.y = rand(439 - size)
    self.collision = [0, 0, size - 1, size - 1]
    self.image = Image.new(size, size, [255, 200, 0, 0])
  end
end

class Circle < Sprite
  def initialize(size)
    self.x = rand(639 - size * 2)
    self.y = rand(439 - size * 2)
    self.collision = [size, size, size]
    self.image = Image.new(size * 2, size * 2).circle_fill(size, size, size, [255, 0, 0, 200])
  end
end

class Triangle < Sprite
  def initialize(size)
    self.x = rand(639 - size)
    self.y = rand(439 - size)
    self.collision = [size / 2, 0, 0, size - 1, size - 1, size - 1]
    self.image = Image.new(size, size).triangle_fill(size / 2, 0, 0, size - 1, size - 1, size - 1, [255, 0, 200, 0])
  end
end

font = Font.new(18)
item = nil
arr = [Circle.new(20), Circle.new(40),
       Triangle.new(60), Triangle.new(100),
       Box.new(40), Box.new(80)]

mouse = Sprite.new
mouse.collision = [0, 0]

Window.caption = "Sprite Collision 2"
Window.loop do
  oldx, oldy = mouse.x, mouse.y
  mouse.x = Input.mouse_pos_x
  mouse.y = Input.mouse_pos_y

  if Input.mouse_push?(M_LBUTTON) || Input.mouse_push?(M_RBUTTON)
    arr.each_with_index do |obj, i|
      if mouse === obj
        arr.delete_at(i)
        arr.unshift(obj)
        item = obj
        break
      end
    end
  end

  if Input.mouse_down?(M_LBUTTON) && item
    item.x += mouse.x - oldx
    item.y += mouse.y - oldy
  end

  item = nil unless Input.mouse_down?(M_LBUTTON) || Input.mouse_down?(M_RBUTTON)

  Sprite.draw(arr)
  mouse.draw

  Window.draw_font(0, 460, "クリックでオブジェクトを掴める / ESC終了", font, {color: C_WHITE})
  break if Input.key_push?(K_ESCAPE)
end
