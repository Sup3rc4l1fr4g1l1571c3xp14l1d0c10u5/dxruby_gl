#--
# image.rb - DXRuby::Image (Image API互換)
#++

module DXRuby
  # 画像を表すクラスです。ファイルから読み込むか、大きさを指定して作り、
  # Window.draw などで画面に描きます。ピクセル単位の読み書きや、図形・文字の
  # 描き込みもできます。
  #
  #   player = Image.load("player.png")
  #   tiles  = Image.load_tiles("chips.png", 8, 4)      # 横 8 × 縦 4 に分割して読み込む
  #
  #   ball = Image.new(32, 32)                          # 透明な 32x32 の画像
  #   ball.circle_fill(16, 16, 15, C_RED)
  #
  #   Window.loop do
  #     Window.draw(100, 100, player)
  #     Window.draw(200, 100, ball)
  #   end
  #
  # 色は <tt>[R, G, B]</tt> または <tt>[A, R, G, B]</tt> の配列で指定します。
  #
  # 読み込めるファイル形式は PNG / JPG / BMP / TGA / GIF などです
  # （GIF アニメーションと DDS には対応していません）。
  #
  # ピクセルの読み書きや図形の描き込みは CPU 上で行い、次に描画されるときに
  # まとめて GPU へ転送します。画像全体を走査する flush や change_hls は遅いので、
  # 毎フレーム呼ぶ使い方は避けてください。
  #
  # +dup+ / +clone+ はピクセルを複製した独立の画像を返します。参照がなくなった画像は
  # 自動的に解放されるので、dispose は任意です。
  #
  # オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] の
  # 「3. Image」を参照してください。
  class Image
    attr_reader :ptr # :nodoc:

    @@delayed_list = []
    @@delayed_mutex = Mutex.new

    def self._wrap(ptr) # :nodoc:
      return nil if ptr.nil? || ptr.null?
      img = Image.allocate
      img.instance_variable_set(:@ptr, ptr)
      NativeLifetime.track(img, :image_free)
    end

    def self._uint_to_argb_array(uint) # :nodoc:
      a = (uint >> 24) & 0xFF
      r = (uint >> 16) & 0xFF
      g = (uint >> 8) & 0xFF
      b = uint & 0xFF
      [a, r, g, b]
    end

    def self._flush_delayed # :nodoc:
      list = nil
      @@delayed_mutex.synchronize do
        list = @@delayed_list
        @@delayed_list = []
      end
      list.each do |img|
        begin
          img.dispose unless img.disposed?
        rescue
        end
      end
    end

    # :call-seq:
    #   Image.new(width, height, color = [0, 0, 0, 0]) -> Image
    #   Image.new(filename) -> Image
    #
    # 大きさを指定して画像を作るか、ファイルから読み込みます。
    #
    # width, height :: 画像の幅と高さ（1〜8192）
    # color :: 塗りつぶす色。省略すると透明
    # filename :: 画像ファイルのパス（dxruby_gl の拡張。Image.load と同じです）
    #
    # 大きさが範囲外の場合や読み込めない場合は DXRubyError を送出します。
    def initialize(width = nil, height = nil, filename_or_color = nil, color: nil)
      Window._ensure_initialized
      if width.is_a?(String)
        @ptr = DXRubyGL.image_load(DXRuby._to_utf8(width))
      elsif filename_or_color.is_a?(String)
        @ptr = DXRubyGL.image_load(DXRuby._to_utf8(filename_or_color))
      elsif width && height
        w = width.to_i
        h = height.to_i
        if w <= 0 || h <= 0 || w > 8192 || h > 8192
          raise DXRuby::DXRubyError, "invalid size(must be between 1 to 8192) - Image_initialize"
        end
        @ptr = DXRubyGL.image_create(w, h)
        raise DXRuby::DXRubyError, "Failed to create image" if @ptr.nil? || @ptr.null?
        NativeLifetime.track(self, :image_free)
        c = color.nil? ? filename_or_color : color
        if c.nil?
          DXRubyGL.image_fill(@ptr, 0x00000000)
        else
          DXRubyGL.image_fill(@ptr, DXRuby._color_to_uint(c))
        end
      else
        raise ArgumentError, "Image requires width/height or filename"
      end
      raise DXRuby::DXRubyError, "Failed to create image" if @ptr.nil? || @ptr.null?
      NativeLifetime.track(self, :image_free)
    end

    # 画像ファイルを読み込みます。+x+ 以降を指定すると、その範囲だけを切り出した
    # 画像を返します。
    #
    # path :: 画像ファイルのパス
    # x, y :: 切り出す範囲の左上
    # width, height :: 切り出す範囲の大きさ。省略すると右端・下端まで
    #
    # 読み込めない場合や範囲が画像からはみ出す場合は DXRubyError を送出します。
    # 読み込み時に透過色は設定されないので、必要なら set_color_key を呼んでください。
    def self.load(path, x = nil, y = nil, width = nil, height = nil)
      Window._ensure_initialized
      img = new(nil, nil, path.to_s)
      return img if x.nil?
      sx = x.to_i
      sy = y.nil? ? 0 : y.to_i
      if sx < 0 || sx >= img.width || sy < 0 || sy >= img.height
        img.dispose
        raise DXRuby::DXRubyError, "Invalid the origin position - Image_load"
      end
      w = width.nil? ? img.width - sx : width.to_i
      h = height.nil? ? img.height - sy : height.to_i
      if w < 0 || h < 0 || sx + w > img.width || sy + h > img.height
        img.dispose
        raise DXRuby::DXRubyError, "Invalid size - Image_load"
      end
      shared = img._slice_shared(sx, sy, w, h)
      # 原本は共有テクスチャのビューを返す。共有ビュー再現のためdeep copyせずsharedを返す
      # 元の全体画像は不要になるためdisposeする（テクスチャはsharedが参照保持）
      img.dispose
      if shared.nil?
        raise DXRuby::DXRubyError, "Invalid size - Image_load"
      end
      shared
    end

    def _slice_shared(x, y, w, h) # :nodoc:
      self.class._wrap(DXRubyGL.image_slice_shared(@ptr, x.to_i, y.to_i, w.to_i, h.to_i))
    end

    # 画像ファイルを読み込み、横 +xcount+ × 縦 +ycount+ に等分した Image の配列を返します。
    # 配列の並びは左上から右へ、上の段から下の段へです。
    #
    #   chips = Image.load_tiles("chips.png", 4, 2)   # chips[0]〜chips[7]
    #
    # share_switch::
    #   真（既定）にすると、分割した画像は元の 1 枚の画像データを共有します
    #   （メモリを節約できます。どれかに描き込むと元の画像データが変わります）。
    #   偽にすると 1 枚ずつ独立した画像になります
    def self.load_tiles(path, xcount, ycount, share_switch = true)
      Window._ensure_initialized
      img = load(path.to_s)
      tiles = img.slice_tiles(xcount.to_i, ycount.to_i, share_switch)
      # 原本は元画像のコピーから切り出すため元画像自体は残らない。共有時は元をdispose
      img.dispose
      tiles
    end
    class << self
      alias load_to_array load_tiles
      alias loadToArray load_tiles
      alias loadTiles load_tiles
    end

    # 色の値を並べた配列から画像を作ります。
    #
    # colors::
    #   各ピクセルの A, R, G, B を左上から順に並べた配列
    #   （要素数は <tt>width * height * 4</tt> 以上）
    def self.create_from_array(width, height, colors)
      Window._ensure_initialized
      raise TypeError, "colors must be an Array" unless colors.is_a?(Array)
      w = width.to_i
      h = height.to_i
      if w <= 0 || h <= 0
        raise DXRuby::DXRubyError, "Invalid size - Image_create_from_array"
      end
      if colors.length < w * h * 4
        raise ArgumentError, "colors array too short (need w*h*4)"
      end
      uints = colors.each_slice(4).map { |a, r, g, b| DXRuby._color_to_uint([a, r, g, b]) }
      mem = FFI::MemoryPointer.new(:uint, w * h)
      mem.put_array_of_uint(0, uints)
      ptr = DXRubyGL.image_create_from_array(w, h, mem)
      raise DXRuby::DXRubyError, "Failed to create image" if ptr.nil? || ptr.null?
      _wrap(ptr)
    end
    class << self
      alias createFromArray create_from_array
    end

    # 画像ファイルの内容（PNG などのバイト列）を入れた文字列から画像を作ります。
    # 読み込めない場合は DXRubyError を送出します。
    def self.load_from_file_in_memory(binary_data)
      Window._ensure_initialized
      raise TypeError, "binary_data must be a String" unless binary_data.is_a?(String)
      mem = FFI::MemoryPointer.new(:uchar, binary_data.bytesize)
      mem.put_bytes(0, binary_data)
      ptr = DXRubyGL.image_load_from_memory(mem, binary_data.bytesize)
      raise DXRuby::DXRubyError, "Load error - Image_loadFromFileInMemory" if ptr.nil? || ptr.null?
      _wrap(ptr)
    end
    class << self
      alias loadFromFileInMemory load_from_file_in_memory
      alias load_from_memory load_from_file_in_memory
      alias loadFromMemory load_from_file_in_memory
    end

    # パーリンノイズの値（0.0〜1.0）を返します。
    #
    # x, y, z :: ノイズを求める座標
    # repeat_x, repeat_y, repeat_z :: ノイズが繰り返す周期
    def self.perlin_noise(x, y, z, repeat_x = 256, repeat_y = 256, repeat_z = 256)
      DXRubyGL.image_perlin_noise(x.to_f, y.to_f, z.to_f,
        repeat_x.nil? ? 256 : repeat_x.to_i,
        repeat_y.nil? ? 256 : repeat_y.to_i,
        repeat_z.nil? ? 256 : repeat_z.to_i)
    end

    # 周波数を変えたパーリンノイズを +octave+ 回重ね合わせた値（0.0〜1.0）を返します。
    # 2 回目以降は座標を 2 倍ずつ、値を +persistence+ 倍ずつにして合成します。
    def self.octave_perlin_noise(x, y, z, octave, persistence, repeat_x = 256, repeat_y = 256, repeat_z = 256)
      DXRubyGL.image_octave_perlin_noise(x.to_f, y.to_f, z.to_f,
        octave.to_i, persistence.to_f,
        repeat_x.nil? ? 256 : repeat_x.to_i,
        repeat_y.nil? ? 256 : repeat_y.to_i,
        repeat_z.nil? ? 256 : repeat_z.to_i)
    end

    # 合成の内容を直接指定してパーリンノイズの値（0.0〜1.0）を返します。
    #
    # ary :: <tt>[[周波数の倍率, 値の倍率], ...]</tt> の配列
    def self.custom_perlin_noise(x, y, z, ary, repeat_x = 256, repeat_y = 256, repeat_z = 256)
      raise TypeError, "ary must be an Array" unless ary.is_a?(Array)
      flat = ary.map { |e| [e[0].to_f, e[1].to_f] }.flatten
      mem = FFI::MemoryPointer.new(:double, flat.length)
      mem.put_array_of_double(0, flat)
      DXRubyGL.image_custom_perlin_noise(x.to_f, y.to_f, z.to_f, mem, flat.length / 2,
        repeat_x.nil? ? 256 : repeat_x.to_i,
        repeat_y.nil? ? 256 : repeat_y.to_i,
        repeat_z.nil? ? 256 : repeat_z.to_i)
    end

    # パーリンノイズの乱数の種を設定します。設定しない場合は毎回同じ結果になります。
    # 同じ種でも、OS が違うと結果は一致しません。
    def self.perlin_seed(seed)
      DXRubyGL.image_perlin_seed(seed.to_i)
      nil
    end

    # 画像を破棄します。以後この画像を使うと DXRubyError になります。
    # 描画を予約したフレームの中で破棄する場合は delayed_dispose を使ってください。
    def dispose
      _check_disposed!
      Window._check_gl_thread! # deletes the GL texture
      DXRubyGL.image_dispose(@ptr)
      self
    end

    # このフレームの描画が終わった後に画像を破棄するよう予約します。描画を予約した
    # ばかりの画像を安全に破棄できます。Window.loop の中でだけ有効です。
    def delayed_dispose
      @@delayed_mutex.synchronize { @@delayed_list << self }
      self
    end

    # 破棄済みなら +true+ を返します。
    def disposed?
      DXRubyGL.image_is_disposed(@ptr) != 0
    end

    # 画像の幅を返します。
    def width
      _check_disposed!
      DXRubyGL.image_get_width(@ptr)
    end

    # 画像の高さを返します。
    def height
      _check_disposed!
      DXRubyGL.image_get_height(@ptr)
    end

    # 画像をファイルに保存します。
    #
    # path :: 保存先のファイル名
    # format::
    #   FORMAT_PNG, FORMAT_JPG, FORMAT_BMP。省略すると拡張子から決めます
    #   （判別できなければ PNG）。FORMAT_DDS は PNG で保存します
    #
    # 保存できなければ DXRubyError を送出します。+self+ を返します。
    def save(path, format = nil)
      _check_disposed!
      fmt = format
      if fmt.nil?
        ext = File.extname(path.to_s).downcase
        fmt = case ext
              when ".jpg", ".jpeg" then DXRubyGL::FORMAT_JPG
              when ".bmp" then DXRubyGL::FORMAT_BMP
              when ".dds" then DXRubyGL::FORMAT_DDS
              else DXRubyGL::FORMAT_PNG
              end
      else
        fmt = fmt.to_i
      end
      ok = DXRubyGL.image_save(@ptr, DXRuby._to_utf8(path), fmt)
      raise DXRuby::DXRubyError, "Save error - Image_save" if ok == 0
      self
    end

    # (x, y) のピクセルの色を <tt>[A, R, G, B]</tt> で返します。画像の外を指定した場合は
    # <tt>[0, 0, 0, 0]</tt> を返します。
    def [](x, y)
      _check_disposed!
      xi = x.to_i
      yi = y.to_i
      if xi < 0 || yi < 0 || xi >= width || yi >= height
        return [0, 0, 0, 0]
      end
      self.class._uint_to_argb_array(DXRubyGL.image_get_pixel(@ptr, xi, yi))
    end

    # (x, y) のピクセルの色を設定します。+color+ は配列で指定します。
    #
    #   image[10, 20] = [255, 0, 0]
    def []=(x, y, color)
      _check_disposed!
      raise TypeError, "color must be an Array" unless color.is_a?(Array)
      DXRubyGL.image_set_pixel(@ptr, x.to_i, y.to_i, DXRuby._color_to_uint(color))
      color
    end

    # (x, y) のピクセルが +color+ と同じ色なら +true+ を返します。+color+ が
    # <tt>[R, G, B]</tt> の場合はアルファを無視して比べます。画像の外は +false+ です。
    def compare(x, y, color)
      _check_disposed!
      raise TypeError, "color must be an Array" unless color.is_a?(Array)
      xi = x.to_i
      yi = y.to_i
      return false if xi < 0 || yi < 0 || xi >= width || yi >= height
      uint = DXRubyGL.image_get_pixel(@ptr, xi, yi)
      if color.length == 3
        mask = 0x00FFFFFF
        (uint & mask) == (DXRuby._color_to_uint(color) & mask)
      else
        uint == DXRuby._color_to_uint(color)
      end
    end

    # (x, y) のピクセルの色を 0xAARRGGBB の整数で返します（dxruby_gl の拡張）。
    def get_pixel(x, y)
      _check_disposed!
      DXRubyGL.image_get_pixel(@ptr, x.to_i, y.to_i)
    end

    # (x, y) のピクセルの色を設定します。+color+ は配列でも 0xAARRGGBB の整数でも
    # 指定できます（dxruby_gl の拡張）。
    def set_pixel(x, y, color)
      _check_disposed!
      DXRubyGL.image_set_pixel(@ptr, x.to_i, y.to_i, DXRuby._color_to_uint(color))
      color
    end

    # 画像全体を +color+ で塗りつぶします。+self+ を返します。
    def fill(color)
      _check_disposed!
      raise TypeError, "color must be an Array" unless color.is_a?(Array)
      DXRubyGL.image_fill(@ptr, DXRuby._color_to_uint(color))
      self
    end

    # 画像全体を透明（<tt>[0, 0, 0, 0]</tt>）にします。+self+ を返します。
    def clear
      _check_disposed!
      DXRubyGL.image_clear(@ptr)
      self
    end

    # (x1, y1) から (x2, y2) へ線を描き込みます。+self+ を返します。
    def line(x1, y1, x2, y2, color)
      _check_disposed!
      DXRubyGL.image_draw_line(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, DXRuby._color_to_uint(color))
      self
    end
    alias draw_line line
    alias lineDraw line

    # (x1, y1) と (x2, y2) を対角とする四角形の枠を描き込みます。+self+ を返します。
    def box(x1, y1, x2, y2, color)
      _check_disposed!
      DXRubyGL.image_draw_box(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, DXRuby._color_to_uint(color))
      self
    end
    alias draw_box box

    # (x1, y1) と (x2, y2) を対角とする四角形を塗りつぶして描き込みます。+self+ を返します。
    def box_fill(x1, y1, x2, y2, color)
      _check_disposed!
      DXRubyGL.image_draw_box_fill(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, DXRuby._color_to_uint(color))
      self
    end
    alias draw_box_fill box_fill
    alias boxFill box_fill

    # 中心 (cx, cy)、半径 r の円の輪郭を描き込みます。+self+ を返します。
    def circle(cx, cy, r, color)
      _check_disposed!
      DXRubyGL.image_draw_circle(@ptr, cx.to_i, cy.to_i, r.to_i, DXRuby._color_to_uint(color))
      self
    end
    alias draw_circle circle

    # 中心 (cx, cy)、半径 r の円を塗りつぶして描き込みます。+self+ を返します。
    def circle_fill(cx, cy, r, color)
      _check_disposed!
      DXRubyGL.image_draw_circle_fill(@ptr, cx.to_i, cy.to_i, r.to_i, DXRuby._color_to_uint(color))
      self
    end
    alias draw_circle_fill circle_fill
    alias circleFill circle_fill

    # 3 点を結ぶ三角形の輪郭を描き込みます。+self+ を返します。
    def triangle(x1, y1, x2, y2, x3, y3, color)
      _check_disposed!
      DXRubyGL.image_draw_triangle(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, x3.to_i, y3.to_i, DXRuby._color_to_uint(color))
      self
    end
    alias draw_triangle triangle

    # 3 点を結ぶ三角形を塗りつぶして描き込みます。+self+ を返します。
    def triangle_fill(x1, y1, x2, y2, x3, y3, color)
      _check_disposed!
      DXRubyGL.image_draw_triangle_fill(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, x3.to_i, y3.to_i, DXRuby._color_to_uint(color))
      self
    end
    alias draw_triangle_fill triangle_fill
    alias triangleFill triangle_fill

    # 別の画像の一部を、この画像の (x, y) にそのまま複写します。アルファも含めて
    # 上書きします（合成はしません）。
    #
    # image :: 複写元の Image。自分自身は指定できません（DXRubyError）
    # x1, y1 :: 複写元の範囲の左上
    # width, height :: 複写する大きさ。省略すると複写元の右端・下端まで
    #
    # +self+ を返します。
    def copy_rect(x, y, image, x1 = 0, y1 = 0, width = nil, height = nil)
      _check_disposed!
      raise TypeError, "image must be an Image" unless image.is_a?(Image)
      image._check_disposed!
      if image.equal?(self)
        raise DXRuby::DXRubyError, "The same Image object is specified - Image_copyRect"
      end
      sx = x1.nil? ? 0 : x1.to_i
      sy = y1.nil? ? 0 : y1.to_i
      w = width.nil? ? image.width - sx : width.to_i
      h = height.nil? ? image.height - sy : height.to_i
      DXRubyGL.image_copy_rect(@ptr, x.to_i, y.to_i, image.ptr, sx, sy, w, h)
      self
    end
    alias copyRect copy_rect

    # 別の画像の一部を、この画像の (x, y) にアルファ合成して描き込みます。
    # 引数は copy_rect と同じです。+self+ を返します。
    def draw(x, y, image, x1 = 0, y1 = 0, width = nil, height = nil)
      _check_disposed!
      raise TypeError, "image must be an Image" unless image.is_a?(Image)
      image._check_disposed!
      if image.equal?(self)
        raise DXRuby::DXRubyError, "The same Image object is specified - Image_draw"
      end
      sx = x1.nil? ? 0 : x1.to_i
      sy = y1.nil? ? 0 : y1.to_i
      w = width.nil? ? image.width - sx : width.to_i
      h = height.nil? ? image.height - sy : height.to_i
      DXRubyGL.image_draw_image_rect(@ptr, x.to_i, y.to_i, image.ptr, sx, sy, w, h)
      self
    end

    # 文字列をこの画像に描き込みます。
    #
    # text :: 描き込む文字列
    # font :: Font
    # color :: 文字の色（既定は白）
    #
    # +self+ を返します。
    def draw_font(x, y, text, font, color = [255, 255, 255])
      _check_disposed!
      raise TypeError, "text must be a String" unless text.is_a?(String)
      DXRubyGL.image_draw_font(@ptr, x.to_i, y.to_i, font.ptr, DXRuby._to_utf8(text), DXRuby._color_to_uint(color))
      self
    end
    alias drawFont draw_font

    # 文字列をこの画像に描き込みます。+option+ のうち <tt>:color</tt> だけが有効で、
    # 縁取りや影の指定は無視されます（draw_font と同じ結果になります）。
    # +self+ を返します。
    def draw_font_ex(x, y, text, font, option = {})
      _check_disposed!
      raise TypeError, "text must be a String" unless text.is_a?(String)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      color = option[:color] || option["color"] || [255, 255, 255]
      draw_font(x, y, text, font, color)
      self
    end
    alias drawFontEx draw_font_ex

    # 画像の一部を切り出した、独立した新しい Image を返します。引数を省略すると
    # 全体を複製します。範囲が画像からはみ出す場合は DXRubyError を送出します。
    def slice(x = nil, y = nil, width = nil, height = nil)
      _check_disposed!
      sx = x.nil? ? 0 : x.to_i
      sy = y.nil? ? 0 : y.to_i
      if !x.nil? && (sx < 0 || sx >= self.width || sy < 0 || sy >= self.height)
        raise DXRuby::DXRubyError, "Invalid the origin position - Image_slice"
      end
      w = width.nil? ? self.width - sx : width.to_i
      h = height.nil? ? self.height - sy : height.to_i
      if w < 0 || h < 0 || sx + w > self.width || sy + h > self.height
        raise DXRuby::DXRubyError, "Invalid size - Image_slice"
      end
      # 原本のsliceはdeep copyを返す
      ptr = DXRubyGL.image_slice(@ptr, sx, sy, w, h)
      raise DXRuby::DXRubyError, "Failed to slice" if ptr.nil? || ptr.null?
      self.class._wrap(ptr)
    end

    # 画像を横 +xcount+ × 縦 +ycount+ に等分した Image の配列を返します。
    # 並びと +share_switch+ の意味は Image.load_tiles と同じです。
    def slice_tiles(xcount, ycount, share_switch = true)
      _check_disposed!
      xc = xcount.to_i
      yc = ycount.to_i
      if xc <= 0 || yc <= 0
        raise DXRuby::DXRubyError, "Invalid count - Image_sliceToArray"
      end
      shared = share_switch ? true : false
      tw = width / xc
      th = height / yc
      result = []
      yc.times do |ty|
        xc.times do |tx|
          if shared
            ptr = DXRubyGL.image_slice_shared(@ptr, tx * tw, ty * th, tw, th)
            raise DXRuby::DXRubyError, "Failed to slice" if ptr.nil? || ptr.null?
            result << self.class._wrap(ptr)
          else
            result << slice(tx * tw, ty * th, tw, th)
          end
        end
      end
      result
    end
    alias slice_to_array slice_tiles
    alias sliceToArray slice_tiles
    alias sliceTiles slice_tiles

    # 透明でないピクセルをすべて +color+ に置き換えた新しい Image を返します。
    # <tt>[R, G, B]</tt> を指定すると元のアルファを保ち、<tt>[A, R, G, B]</tt> を指定すると
    # アルファも置き換えます。キャラクターを一瞬白く光らせる表現などに使います。
    def flush(color)
      _check_disposed!
      raise TypeError, "color must be an Array" unless color.is_a?(Array)
      is_argb = color.length == 4 ? 1 : 0
      ptr = DXRubyGL.image_flush_ex(@ptr, DXRuby._color_to_uint(color), is_argb)
      raise DXRuby::DXRubyError, "Failed to flush" if ptr.nil? || ptr.null?
      self.class._wrap(ptr)
    end

    # +color+ と同じ色のピクセルを透明にします。+self+ を返します。
    def set_color_key(color)
      _check_disposed!
      raise TypeError, "color must be an Array" unless color.is_a?(Array)
      DXRubyGL.image_set_color_key(@ptr, DXRuby._color_to_uint(color))
      self
    end
    alias setColorKey set_color_key

    # 色相・輝度・彩度を変えた新しい Image を返します。
    #
    # hue :: 色相に加える値（度。360 で一周）
    # luminance :: 輝度に加える値
    # saturation :: 彩度に加える値
    def change_hls(hue, luminance = 0, saturation = 0)
      _check_disposed!
      h = hue.nil? ? 0 : hue.to_i
      l = luminance.nil? ? 0 : luminance.to_i
      s = saturation.nil? ? 0 : saturation.to_i
      ptr = DXRubyGL.image_change_hls(@ptr, h, l, s)
      raise DXRuby::DXRubyError, "Failed to change_hls" if ptr.nil? || ptr.null?
      self.class._wrap(ptr)
    end
    alias changeHLS change_hls

    # 文字を描いた画像（白い文字・透明な背景を想定）に色を付けた新しい Image を返します。
    # +option+ のうち <tt>:color</tt> だけが有効で、縁取りや影は付きません
    # （オリジナルの簡易版です）。
    def effect_image_font(option = {})
      _check_disposed!
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      color = option[:color] || option["color"] || [255, 255, 255]
      dup_image = self.dup
      # 最小限の効果: flushで色付けのみ行う（edge/shadowは未対応）
      flushed = dup_image.flush(color.is_a?(Array) ? color : [255, 255, 255])
      dup_image.dispose
      flushed
    end
    alias effectImageFont effect_image_font

    def initialize_copy(other) # :nodoc:
      # CRuby copies the source's finalizer (sharing its release cell) before
      # calling initialize_copy: drop it before anything can raise.
      ObjectSpace.undefine_finalizer(self)
      @_native_cell = nil
      raise TypeError, "copy source must be an Image" unless other.is_a?(Image)
      other._check_disposed!
      ptr = DXRubyGL.image_dup(other.ptr)
      raise DXRuby::DXRubyError, "Failed to copy image" if ptr.nil? || ptr.null?
      @ptr = ptr
      NativeLifetime.track(self, :image_free)
      self
    end

    def _check_disposed! # :nodoc:
      raise DXRuby::DXRubyError, "disposed Image" if disposed?
    end
    protected :_check_disposed!

    # Row proxyは廃止（doc互換のためimage[x,y]の2引数のみ）。残すと[]のarityが変わるため削除。
  end
end
