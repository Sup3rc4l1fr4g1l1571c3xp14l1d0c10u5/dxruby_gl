#--
# string_encoding.rb - DXRuby._to_utf8 (FFI string normalization)
#
# FFI contract: every string handed to the native library is UTF-8 (text,
# font names, captions, dialog titles and file paths; on Windows the native
# side converts UTF-8 paths to UTF-16, see ext/dxruby_gl/utf8_path.h).
# DXRuby games are commonly written in Shift_JIS (Windows-31J) sources, so
# strings in other encodings are transcoded here instead of being passed as
# raw bytes.
#++

module DXRuby
  # Returns a UTF-8 String for the FFI boundary.
  # - UTF-8 / US-ASCII: returned as is (no copy).
  # - ASCII-8BIT (binary): bytes are taken as UTF-8 (copy relabeled).
  # - other encodings: transcoded; raises Encoding::UndefinedConversionError /
  #   InvalidByteSequenceError when the text cannot be represented.
  # - non-String: converted with to_s first.
  def self._to_utf8(str) # :nodoc:
    str = str.to_s unless str.is_a?(String)
    enc = str.encoding
    return str if enc == Encoding::UTF_8 || enc == Encoding::US_ASCII
    return str.dup.force_encoding(Encoding::UTF_8) if enc == Encoding::ASCII_8BIT
    str.encode(Encoding::UTF_8)
  end
end
