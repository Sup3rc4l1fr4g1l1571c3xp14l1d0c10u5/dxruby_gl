#--
# blend.rb - DXRuby::Blend (blend mode conversion utility)
# Shared by window.rb / render_target.rb / sprite.rb.
# Conversion: nil -> 0, Integer -> to_i, Symbol/String -> table or 0.
#++

module DXRuby
  module Blend # :nodoc: all
    SYMBOLS = {
      :alpha => 0, :none => 1, :add => 4, :add2 => 5, :sub => 6, :sub2 => 7,
      "alpha" => 0, "none" => 1, "add" => 4, "add2" => 5, "sub" => 6, "sub2" => 7,
    }.freeze

    def self.to_int(blend)
      return 0 if blend.nil?
      return blend.to_i if blend.is_a?(Integer)
      return SYMBOLS[blend] || 0 if blend.is_a?(Symbol) || blend.is_a?(String)
      0
    end
  end

  def self._blend_to_int(blend) # :nodoc:
    Blend.to_int(blend)
  end
end
