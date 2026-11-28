$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby_gl'

include DXRuby

Window.loop do
  Window.draw_box_fill(0, 0, 640, 480, [255, 30, 60])
  break if Input.key_push?(K_ESCAPE)
end

Window.loop(true) do
  Window.draw_box_fill(0, 0, 640, 480, [60, 60, 255])
  break if Input.key_push?(K_ESCAPE)
end
