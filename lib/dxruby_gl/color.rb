#--
# color.rb - DXRuby._color_to_uint (color format conversion utility)
# Pure Ruby.
#++

module DXRuby
  # Color utility - converts DXRuby color formats to 0xAARRGGBB uint32
  # Accepts: Integer (0xAARRGGBB), Array [A, R, G, B], Array [R, G, B]
  def self._color_to_uint(color) # :nodoc:
    case color
    when Integer
      color
    when Array
      # Float値は整数に変換（raycast.rbなどフロート配列を渡すケース対応）
      cvt = ->(v) { v.is_a?(Float) ? v.round : v.to_i }
      if color.length == 4
        # [A, R, G, B]
        ((cvt.(color[0]) & 0xFF) << 24) | ((cvt.(color[1]) & 0xFF) << 16) |
          ((cvt.(color[2]) & 0xFF) << 8) | (cvt.(color[3]) & 0xFF)
      elsif color.length == 3
        # [R, G, B] → alpha = 255
        (0xFF << 24) | ((cvt.(color[0]) & 0xFF) << 16) |
          ((cvt.(color[1]) & 0xFF) << 8) | (cvt.(color[2]) & 0xFF)
      else
        0xFFFFFFFF
      end
    else
      0xFFFFFFFF
    end
  end
end
