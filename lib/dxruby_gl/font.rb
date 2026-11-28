#--
# font.rb - DXRuby::Font (Font API互換)
#++

module DXRuby
  # 文字を描くためのフォントです。Window.draw_font / RenderTarget#draw_font /
  # Image#draw_font に渡して使います。
  #
  #   font = Font.new(24)                                  # 既定のフォント、24 ピクセル
  #   bold = Font.new(32, "メイリオ", weight: true)        # フォント名と太字を指定
  #
  #   Window.loop do
  #     Window.draw_font(10, 10, "こんにちは", font)
  #   end
  #
  # フォントはフォントファイルを直接読み込んで描きます。フォント名を省略すると、
  # Windows では MS Pゴシック、macOS / Linux では OS の標準フォントを使います。
  # 指定した名前のフォントが見つからない場合は、警告を表示して既定のフォントで
  # 代用します（例外にはなりません）。実際に使われた書体は name で確かめられます。
  # システムに無いフォントは Font.install でファイルを指定して追加できます。
  #
  # Windows の描画（GDI）とは仕組みが違うため、文字の幅や位置がオリジナルと
  # 1〜2 ピクセル異なることがあります。太字と斜体は擬似的な処理です。
  #
  # +dup+ / +clone+ は同じフォントを共有します（片方を dispose するともう片方も
  # 破棄済みになります）。
  #
  # オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] の
  # 「4. Font」を参照してください。
  class Font
    # :stopdoc:
    include NativeLifetime::SharedCopy
    # :startdoc:
    attr_reader :ptr # :nodoc:

    # Font#info が返す、1 文字分の寸法です。
    #
    # gm_blackbox_x, gm_blackbox_y :: 文字の形を囲む矩形の幅と高さ
    # gm_cellinc_x :: 次の文字までの送り幅
    # gmpt_glyphorigin_x, gmpt_glyphorigin_y :: 矩形の左上の位置（基準点から）
    # tm_ascent, tm_descent :: ベースラインから上・下の高さ
    FontInfo = Struct.new(:gm_blackbox_x, :gm_blackbox_y, :gm_cellinc_x,
                          :gmpt_glyphorigin_x, :gmpt_glyphorigin_y,
                          :tm_ascent, :tm_descent) unless const_defined?(:FontInfo)

    @@default = nil
    @@installed = []

    # :call-seq:
    #   Font.new(size, fontname = nil, option = {}) -> Font
    #   Font.new(fontname, size, option = {}) -> Font
    #
    # フォントを作ります。
    #
    # size :: 文字の大きさ（ピクセル。1〜512）
    # fontname::
    #   フォント名（「ＭＳ 明朝」「メイリオ」など）、またはフォントファイルのパス。
    #   省略すると既定のフォント
    # option::
    #   <tt>:weight</tt> … 太さ。+true+ で太字、または 0〜1000 の整数（700 以上で太字）。
    #   <tt>:italic</tt> … +true+ で斜体。
    #   <tt>:auto_fitting</tt> … +true+ にすると、余白を除いた文字の高さが
    #   +size+ になるように大きさを決めます
    #
    # 名前を先に書く 2 番目の形は dxruby_gl の拡張です。大きさが範囲外の場合は
    # DXRubyError を送出します。
    def initialize(*args)
      raise ArgumentError, "wrong number of arguments (given #{args.length}, expected 1..3)" if args.length == 0 || args.length > 3
      Window._ensure_initialized

      size = nil
      fontname_raw = nil
      option = {}

      if args.length == 1
        raise TypeError, "size must be an Integer" unless args[0].is_a?(Integer)
        size = args[0].to_i
      elsif args.length >= 2
        if args[0].is_a?(Integer)
          # DXRuby standard: (size, fontname_or_option, option)
          size = args[0].to_i
          if args[1].is_a?(Hash)
            fontname_raw = nil
            option = args[1]
          else
            fontname_raw = args[1].nil? ? nil : args[1].to_s
            option = args[2] if args.length >= 3
          end
        else
          # Legacy: (fontname, size, option)
          fontname_raw = args[0].nil? ? nil : args[0].to_s
          raise TypeError, "size must be an Integer" unless args[1].is_a?(Integer)
          size = args[1].to_i
          option = args[2] if args.length >= 3
        end
      end
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)

      # Raw values (DXRuby returns original values for weight/italic/auto_fitting)
      w_raw = option.key?(:weight) ? option[:weight] : (option.key?("weight") ? option["weight"] : false)
      i_raw = option.key?(:italic) ? option[:italic] : (option.key?("italic") ? option["italic"] : false)
      a_raw = option.key?(:auto_fitting) ? option[:auto_fitting] : (option.key?("auto_fitting") ? option["auto_fitting"] : false)
      @weight_raw = w_raw.nil? ? false : w_raw
      @italic_raw = i_raw.nil? ? false : i_raw
      @auto_fitting_raw = a_raw.nil? ? false : a_raw
      @fontname = fontname_raw

      # Normalize for native layer
      italic_i = (@italic_raw && @italic_raw != false) ? 1 : 0
      if @weight_raw == false || @weight_raw.nil?
        weight_i = 400
      elsif @weight_raw == true
        weight_i = 1000
      else
        weight_i = @weight_raw.to_i
      end
      auto_i = (@auto_fitting_raw && @auto_fitting_raw != false) ? 1 : 0
      fontname_str = fontname_raw.nil? ? "" : DXRuby._to_utf8(fontname_raw)

      raise DXRubyError, "invalid font size" if size.to_i <= 0 || size.to_i > 512

      @ptr = DXRubyGL.font_new
      raise DXRubyError, "Failed to create Font" if @ptr.nil? || @ptr.null?
      NativeLifetime.track(self, :font_free)
      ok = DXRubyGL.font_load_ex(@ptr, fontname_str, size.to_i, italic_i, weight_i, auto_i)
      if ok == 0
        raise DXRubyError, "Create font error"
      elsif ok == 2
        # DirectWrite parity: unknown family falls back to the default font.
        warn "unknown font \"#{fontname_str}\", falling back to default font (#{self.name})"
      end
    end

    def _check_disposed! # :nodoc:
      if DXRubyGL.font_is_disposed(@ptr) != 0
        raise DXRubyError, "disposed Font"
      end
    end
    private :_check_disposed!

    # 文字列を描いたときの幅（ピクセル）を返します。改行は無視されます。
    def get_width(text)
      _check_disposed!
      raise TypeError, "string must be a String" unless text.is_a?(String)
      DXRubyGL.font_get_width_utf8(@ptr, DXRuby._to_utf8(text))
    end
    alias getWidth get_width

    # フォントの大きさ（Font.new に渡した値）を返します。
    def size
      _check_disposed!
      DXRubyGL.font_get_size(@ptr)
    end

    # Font.new に渡したフォント名を返します（省略した場合は +nil+）。
    # 実際に使われている書体の名前は name で調べます。
    def fontname
      _check_disposed!
      @fontname
    end

    # 実際に使われている書体の名前を返します。指定したフォントが見つからず
    # 既定のフォントで代用された場合は、代用されたフォントの名前になります。
    def name
      _check_disposed!
      buf = FFI::MemoryPointer.new(:char, 1024)
      DXRubyGL.font_get_name(@ptr, buf, 1024)
      buf.get_string(0).force_encoding(Encoding::UTF_8)
    end

    # Font.new の <tt>:italic</tt> に渡した値を返します（省略時は +false+）。
    def italic
      _check_disposed!
      # Return raw value (false default) for DXRuby compatibility
      @italic_raw
    end

    # Font.new の <tt>:weight</tt> に渡した値を返します（省略時は +false+）。
    def weight
      _check_disposed!
      @weight_raw
    end

    # Font.new の <tt>:auto_fitting</tt> に渡した値を返します（省略時は +false+）。
    def auto_fitting
      _check_disposed!
      @auto_fitting_raw
    end

    # 文字列の先頭 1 文字の寸法を Font::FontInfo で返します。Windows の値の近似で、
    # ピクセル単位の一致は保証しません。空の文字列は DXRubyError になります。
    def info(text)
      _check_disposed!
      raise TypeError, "string must be a String" unless text.is_a?(String)
      raise DXRubyError, "String is empty - info" if text.empty?
      out = FFI::MemoryPointer.new(:int, 7)
      ok = DXRubyGL.font_get_info(@ptr, DXRuby._to_utf8(text), out)
      raise DXRubyError, "info failed" if ok == 0
      vals = 7.times.map { |i| out.get_int32(i * 4) }
      FontInfo.new(*vals)
    end

    # フォントを破棄します。以後このフォントを使うと DXRubyError になります。
    def dispose
      raise DXRubyError, "disposed Font" if DXRubyGL.font_is_disposed(@ptr) != 0
      Window._check_gl_thread! # deletes cached glyph textures
      DXRubyGL.font_dispose(@ptr)
      nil
    end

    # 破棄済みなら +true+ を返します。
    def disposed?
      DXRubyGL.font_is_disposed(@ptr) != 0
    end

    # フォントファイルを、このプログラムの中で名前で使えるように登録します
    # （OS にはインストールしません）。
    #
    #   Font.install("fonts/MyFont.ttf")
    #   font = Font.new(24, "MyFont")
    #
    # 登録後は、ファイル名（拡張子なしでも可）またはファイル内のフォント名で
    # Font.new に指定できます。新しく登録したファイル名の配列を返します
    # （登録済みなら空の配列）。ファイルが無い、またはフォントとして読めない場合は
    # DXRubyError を送出します。既定のフォントは変わりません。
    def self.install(path)
      raise TypeError, "path must be a String" unless path.is_a?(String)
      # Type1 triple "mmm|pfb|pfm": install each part
      parts = path.split("|")
      added = []
      parts.each do |p|
        r = DXRubyGL.font_install(DXRuby._to_utf8(p))
        raise DXRubyError, "Font install error - Font_install" if r == 0
        base = File.basename(p.to_s)
        unless @@installed.include?(base)
          @@installed << base
          added << base
        end
      end
      added
    end

    # 既定の Font（24 ピクセル）を返します。
    def self.default
      @@default ||= Font.new(24)
    end

    # Font.default が返すフォントを差し替えます。
    def self.default=(font)
      raise TypeError, "font must be a Font" unless font.is_a?(Font)
      @@default = font
    end
  end
end
