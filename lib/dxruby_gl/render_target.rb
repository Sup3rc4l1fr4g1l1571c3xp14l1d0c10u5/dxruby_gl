#--
# render_target.rb - DXRuby::RenderTarget (RenderTarget API互換)
#++

module DXRuby
  # 描画先にできるオフスクリーンの画面です。Window と同じ描画メソッドを持ち、
  # 描いた結果を 1 枚の画像として Window や他の RenderTarget に描けます。
  # 画面の一部だけに描く、描いた結果にシェーダをかける、といった用途に使います。
  #
  #   rt = RenderTarget.new(320, 240, [255, 0, 0, 64])   # 背景色つき
  #
  #   Window.loop do
  #     rt.draw(0, 0, image)                 # rt への描画を予約
  #     rt.draw_font(10, 10, "HELLO", font)
  #     Window.draw_scale(0, 0, rt, 2, 2, 0, 0)   # rt を 2 倍にして画面に描く
  #   end
  #
  # == 描画されるタイミング
  #
  # RenderTarget への描画も予約されるだけで、その場では描かれません。予約は、
  # その RenderTarget が描画元として使われたとき（Window.draw に渡したときなど）、
  # または update / to_image を呼んだときに、z の順にまとめて描かれます。
  # 描くときには、まず全体が bgcolor で塗りつぶされます。
  #
  # 描画元として予約した RenderTarget は、その予約が実際に描かれるまで dispose や
  # resize をしないでください（何も描かれないか、別の画像が描かれることがあります）。
  #
  # == スレッドと複製
  #
  # RenderTarget のメソッドは、ウィンドウを作ったスレッドからだけ呼び出せます。
  # +dup+ / +clone+ は同じ画面を共有します（片方を dispose するともう片方も
  # 破棄済みになります）。参照がなくなれば自動的に解放されます。
  #
  # 描画オプションの意味は Window と同じです。オリジナルとの違いは
  # {doc/limitation.md}[rdoc-ref:doc/limitation.md] の「8. RenderTarget」を参照してください。
  class RenderTarget
    # :stopdoc:
    include NativeLifetime::SharedCopy
    # :startdoc:
    attr_reader :ptr # :nodoc:

    BLEND_SYMBOLS = DXRuby::Blend::SYMBOLS # :nodoc:

    def self._blend_to_int(blend) # :nodoc:
      DXRuby::Blend.to_int(blend)
    end

    # RenderTarget を作ります。
    #
    # width, height :: 幅と高さ（1 以上）
    # bgcolor :: 背景色（<tt>[R, G, B]</tt> または <tt>[A, R, G, B]</tt>）。既定は透明
    #
    # 大きさが 0 以下の場合は DXRubyError を送出します。
    def initialize(width, height, bgcolor = [0, 0, 0, 0])
      Window._ensure_initialized
      w = width.to_i
      h = height.to_i
      if w <= 0 || h <= 0
        raise DXRuby::DXRubyError, "Argument error(width<=0 or height<=0) - RenderTarget_initialize"
      end
      unless bgcolor.is_a?(Array)
        raise TypeError, "bgcolor must be an Array"
      end
      @ptr = DXRubyGL.rendertarget_new(w, h)
      raise DXRuby::DXRubyError, "Failed to create RenderTarget" if @ptr.nil? || @ptr.null?
      NativeLifetime.track(self, :rendertarget_free)
      self.bgcolor = bgcolor
      self
    end

    # Every RenderTarget operation may render (GL): window thread only.
    def _check_disposed! # :nodoc:
      Window._check_gl_thread!
      if DXRubyGL.rendertarget_is_disposed(@ptr) != 0
        raise DXRuby::DXRubyError, "disposed RenderTarget"
      end
    end
    private :_check_disposed!

    def _check_image!(image) # :nodoc:
      unless image.is_a?(Image) || image.is_a?(RenderTarget)
        raise TypeError, "wrong argument type #{image.class} (expected Image or RenderTarget)"
      end
      if image.is_a?(Image) && image.disposed?
        raise DXRuby::DXRubyError, "disposed Image"
      end
      if image.is_a?(RenderTarget) && image.disposed?
        raise DXRuby::DXRubyError, "disposed RenderTarget"
      end
    end
    private :_check_image!

    def _src_size(image) # :nodoc:
      [image.width, image.height]
    end
    private :_src_size

    # Keep draw sources alive until this target's picture queue is rendered
    # (the queue holds raw native pointers; see NativeLifetime).
    def _retain(*objs) # :nodoc:
      NativeLifetime.retain(self, *objs)
    end
    private :_retain

    # Option lookup with DXRuby / Window semantics: a key whose value is nil
    # counts as omitted (alpha: nil => 255, not 0). keys are tried in order
    # (canonical name first, then aliases); default when all are nil.
    def _opt(option, *keys, default: nil) # :nodoc:
      keys.each do |k|
        v = option[k]
        return v unless v.nil?
      end
      default
    end
    private :_opt

    # 破棄します。以後この RenderTarget を使うと DXRubyError になります。
    def dispose
      _check_disposed!
      DXRubyGL.rendertarget_dispose(@ptr)
      self
    end

    # 破棄済みなら +true+ を返します。
    def disposed?
      DXRubyGL.rendertarget_is_disposed(@ptr) != 0
    end

    # 幅を返します。
    def width
      _check_disposed!
      DXRubyGL.rendertarget_get_width(@ptr)
    end

    # 高さを返します。
    def height
      _check_disposed!
      DXRubyGL.rendertarget_get_height(@ptr)
    end

    # 背景色を設定します。描画のたびに全体がこの色で塗りつぶされます。
    # <tt>[R, G, B]</tt> または <tt>[A, R, G, B]</tt> の配列で指定します。
    def bgcolor=(color)
      _check_disposed!
      raise TypeError, "color must be an Array" unless color.is_a?(Array)
      DXRubyGL.rendertarget_set_bgcolor(@ptr, DXRuby._color_to_uint(color))
      color
    end

    # 背景色を <tt>[A, R, G, B]</tt> の配列で返します。
    def bgcolor
      _check_disposed!
      uint = DXRubyGL.rendertarget_get_bgcolor(@ptr)
      a = (uint >> 24) & 0xFF
      r = (uint >> 16) & 0xFF
      g = (uint >> 8) & 0xFF
      b = uint & 0xFF
      [a, r, g, b]
    end

    # 縮小して描くときの補間方法（<tt>TEXF_*</tt>）を返します。既定は TEXF_POINT です。
    def min_filter
      _check_disposed!
      DXRubyGL.rendertarget_get_min_filter(@ptr)
    end

    # この RenderTarget に縮小して描くときの補間方法を設定します。Window.min_filter= と同様です。
    def min_filter=(val)
      _check_disposed!
      DXRubyGL.rendertarget_set_min_filter(@ptr, val.to_i)
      val
    end

    # 拡大して描くときの補間方法（<tt>TEXF_*</tt>）を返します。既定は TEXF_POINT です。
    def mag_filter
      _check_disposed!
      DXRubyGL.rendertarget_get_mag_filter(@ptr)
    end

    # この RenderTarget に拡大して描くときの補間方法を設定します。Window.mag_filter= と同様です。
    def mag_filter=(val)
      _check_disposed!
      DXRubyGL.rendertarget_set_mag_filter(@ptr, val.to_i)
      val
    end

    # X 方向の描画位置の補正値を返します。既定値は 0 です。
    def ox
      _check_disposed!
      DXRubyGL.rendertarget_get_ox(@ptr)
    end

    # X 方向の描画位置の補正値を設定します。この RenderTarget への描画のすべての
    # X 座標からこの値が引かれます。設定した後に呼んだ描画から有効です。
    def ox=(val)
      _check_disposed!
      DXRubyGL.rendertarget_set_ox(@ptr, val.to_i)
      val
    end

    # Y 方向の描画位置の補正値を返します。既定値は 0 です。
    def oy
      _check_disposed!
      DXRubyGL.rendertarget_get_oy(@ptr)
    end

    # Y 方向の描画位置の補正値を設定します。ox= と同様です。
    def oy=(val)
      _check_disposed!
      DXRubyGL.rendertarget_set_oy(@ptr, val.to_i)
      val
    end

    # decide より後に予約した描画を取り消します。decide を呼んでいなければ、
    # 予約をすべて取り消します。+self+ を返します。
    def discard
      _check_disposed!
      DXRubyGL.rendertarget_discard(@ptr)
      self
    end

    # ここまでの描画の予約を確定します。以後 discard を呼んでも、ここまでの予約は
    # 取り消されません。+self+ を返します。
    def decide
      _check_disposed!
      DXRubyGL.rendertarget_decide(@ptr)
      self
    end

    # 全体を bgcolor で塗りつぶします（今すぐ実行されます）。+self+ を返します。
    def clear
      _check_disposed!
      DXRubyGL.rendertarget_clear(@ptr)
      self
    end

    # 予約されている描画を今すぐ実行します。+self+ を返します。
    def update
      _check_disposed!
      DXRubyGL.rendertarget_update(@ptr)
      self
    end

    # 大きさを変更します。描かれていた内容は消えます。大きさが 0 以下の場合は
    # DXRubyError を送出します。+self+ を返します。
    def resize(new_width, new_height)
      _check_disposed!
      w = new_width.to_i
      h = new_height.to_i
      if w <= 0 || h <= 0
        raise DXRuby::DXRubyError, "Argument error(width<=0 or height<=0) - RenderTarget_resize"
      end
      DXRubyGL.rendertarget_resize(@ptr, w, h)
      self
    end

    # --- primitives ---

    # 点を描きます。
    def draw_pixel(x, y, color, z = 0)
      _check_disposed!
      DXRubyGL.rendertarget_draw_pixel(@ptr, x.to_i, y.to_i, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # (x1, y1) から (x2, y2) へ線を描きます。
    def draw_line(x1, y1, x2, y2, color, z = 0)
      _check_disposed!
      DXRubyGL.rendertarget_draw_line(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # (x1, y1) と (x2, y2) を対角とする四角形の枠を描きます。
    def draw_box(x1, y1, x2, y2, color, z = 0)
      _check_disposed!
      DXRubyGL.rendertarget_draw_box(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # (x1, y1) と (x2, y2) を対角とする四角形を塗りつぶして描きます。
    def draw_box_fill(x1, y1, x2, y2, color, z = 0)
      _check_disposed!
      DXRubyGL.rendertarget_draw_box_fill(@ptr, x1.to_i, y1.to_i, x2.to_i, y2.to_i, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # 中心 (x, y)、半径 r の円の輪郭を描きます。
    def draw_circle(x, y, r, color, z = 0)
      _check_disposed!
      DXRubyGL.rendertarget_draw_circle(@ptr, x.to_i, y.to_i, r.to_i, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # 中心 (x, y)、半径 r の円を塗りつぶして描きます。
    def draw_circle_fill(x, y, r, color, z = 0)
      _check_disposed!
      DXRubyGL.rendertarget_draw_circle_fill(@ptr, x.to_i, y.to_i, r.to_i, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # --- image draws (Image|RenderTarget) ---

    # 画像を、左上が (x, y) になるように描きます。+image+ は Image または
    # RenderTarget（自分自身は不可）です。
    def draw(x, y, image, z = 0)
      _check_disposed!
      _check_image!(image)
      _retain(image)
      if image.is_a?(RenderTarget)
        DXRubyGL.rendertarget_draw_rendertarget(@ptr, x.to_i, y.to_i, image.ptr, z.to_f)
      else
        DXRubyGL.rendertarget_draw_image(@ptr, x.to_i, y.to_i, image.ptr, z.to_f)
      end
      nil
    end

    # 画像を半透明で描きます。+alpha+ は不透明度（0〜255）です。
    def draw_alpha(x, y, image, alpha, z = 0)
      _check_disposed!
      _check_image!(image)
      _retain(image)
      a = alpha.to_i
      if image.is_a?(RenderTarget)
        w, h = _src_size(image)
        DXRubyGL.rendertarget_draw_rendertarget_ex(@ptr, x.to_i, y.to_i, image.ptr,
          0.0, 1.0, 1.0, w / 2.0, h / 2.0, a, 0, 0xFFFFFFFF, z.to_f)
      else
        DXRubyGL.rendertarget_draw_image_alpha(@ptr, x.to_i, y.to_i, image.ptr, a, z.to_f)
      end
      nil
    end

    # 画像を加算合成で描きます。
    def draw_add(x, y, image, z = 0)
      _check_disposed!
      _check_image!(image)
      _retain(image)
      if image.is_a?(RenderTarget)
        w, h = _src_size(image)
        DXRubyGL.rendertarget_draw_rendertarget_ex(@ptr, x.to_i, y.to_i, image.ptr,
          0.0, 1.0, 1.0, w / 2.0, h / 2.0, 255, DXRubyGL::BLEND_ADD, 0xFFFFFFFF, z.to_f)
      else
        DXRubyGL.rendertarget_draw_image_add(@ptr, x.to_i, y.to_i, image.ptr, z.to_f)
      end
      nil
    end

    # 画像を減算合成で描きます。
    def draw_sub(x, y, image, z = 0)
      _check_disposed!
      _check_image!(image)
      _retain(image)
      if image.is_a?(RenderTarget)
        w, h = _src_size(image)
        DXRubyGL.rendertarget_draw_rendertarget_ex(@ptr, x.to_i, y.to_i, image.ptr,
          0.0, 1.0, 1.0, w / 2.0, h / 2.0, 255, DXRubyGL::BLEND_SUB, 0xFFFFFFFF, z.to_f)
      else
        DXRubyGL.rendertarget_draw_image_sub(@ptr, x.to_i, y.to_i, image.ptr, z.to_f)
      end
      nil
    end

    # 画像を Shader（GLSL）を通して描きます。Window.draw_shader と同様です。
    def draw_shader(x, y, image, shader, z = 0)
      _check_disposed!
      _check_image!(image)
      DXRuby._check_shader!(shader)
      shader._apply_to_native
      _retain(image, *NativeLifetime.shader_refs(shader))
      if image.is_a?(RenderTarget)
        DXRubyGL.rendertarget_draw_shader_rt(@ptr, x.to_i, y.to_i, image.ptr, shader.core.ptr, z.to_f)
      else
        DXRubyGL.rendertarget_draw_shader_image(@ptr, x.to_i, y.to_i, image.ptr, shader.core.ptr, z.to_f)
      end
      nil
    end

    # 画像を拡大・縮小して描きます。引数は Window.draw_scale と同じです。
    def draw_scale(x, y, image, scale_x, scale_y, center_x = nil, center_y = nil, z = 0)
      _check_disposed!
      _check_image!(image)
      _retain(image)
      sx = scale_x.to_f
      sy = scale_y.to_f
      cx = center_x.nil? ? -1.0 : center_x.to_f
      cy = center_y.nil? ? -1.0 : center_y.to_f
      if image.is_a?(RenderTarget)
        w, h = _src_size(image)
        rcx = center_x.nil? ? w / 2.0 : cx
        rcy = center_y.nil? ? h / 2.0 : cy
        DXRubyGL.rendertarget_draw_rendertarget_ex(@ptr, x.to_i, y.to_i, image.ptr,
          0.0, sx, sy, rcx, rcy, 255, 0, 0xFFFFFFFF, z.to_f)
      elsif cx < 0 && cy < 0
        DXRubyGL.rendertarget_draw_image_scale(@ptr, x.to_i, y.to_i, image.ptr, sx, sy, z.to_f)
      else
        DXRubyGL.rendertarget_draw_image_scale_c(@ptr, x.to_i, y.to_i, image.ptr, sx, sy, cx, cy, z.to_f)
      end
      nil
    end

    # 画像を回転して描きます。引数は Window.draw_rot と同じです。
    def draw_rot(x, y, image, angle, center_x = nil, center_y = nil, z = 0)
      _check_disposed!
      _check_image!(image)
      _retain(image)
      ag = angle.to_f
      cx = center_x.nil? ? -1.0 : center_x.to_f
      cy = center_y.nil? ? -1.0 : center_y.to_f
      if image.is_a?(RenderTarget)
        w, h = _src_size(image)
        rcx = center_x.nil? ? w / 2.0 : cx
        rcy = center_y.nil? ? h / 2.0 : cy
        DXRubyGL.rendertarget_draw_rendertarget_ex(@ptr, x.to_i, y.to_i, image.ptr,
          ag, 1.0, 1.0, rcx, rcy, 255, 0, 0xFFFFFFFF, z.to_f)
      elsif cx < 0 && cy < 0
        DXRubyGL.rendertarget_draw_image_rot(@ptr, x.to_i, y.to_i, image.ptr, ag, z.to_f)
      else
        DXRubyGL.rendertarget_draw_image_rot_c(@ptr, x.to_i, y.to_i, image.ptr, ag, cx, cy, z.to_f)
      end
      nil
    end

    # Offset (x,y) so (center_x,center_y) lands on (x,y) (extracted from
    # draw_ex: the offset_sync adjustment was inline).
    def _apply_offset_sync(x, y, image, cx_raw, cy_raw) # :nodoc:
      w, h = _src_size(image)
      dcx = cx_raw.nil? ? w / 2.0 : cx_raw.to_f
      dcy = cy_raw.nil? ? h / 2.0 : cy_raw.to_f
      [x.to_f - dcx, y.to_f - dcy]
    end
    private :_apply_offset_sync

    # Resolve FFI center args (extracted from draw_ex: the nil-to-default
    # ternaries were repeated in the offset, shader, and normal paths).
    # Returns [cx, cy, rcx, rcy]: cx/cy for Image sources (-1.0 = default),
    # rcx/rcy for RenderTarget sources (surface-center default).
    def _resolve_centers(image, cx_raw, cy_raw) # :nodoc:
      cx = cx_raw.nil? ? -1.0 : cx_raw.to_f
      cy = cy_raw.nil? ? -1.0 : cy_raw.to_f
      if image.is_a?(RenderTarget)
        w, h = _src_size(image)
        rcx = cx_raw.nil? ? w / 2.0 : cx
        rcy = cy_raw.nil? ? h / 2.0 : cy
      else
        rcx = cx
        rcy = cy
      end
      [cx, cy, rcx, rcy]
    end
    private :_resolve_centers

    # 画像を、回転・拡大縮小・半透明・合成方法などをまとめて指定して描きます。
    # 引数と +option+ は Window.draw_ex と同じです。
    def draw_ex(x, y, image, option = {})
      _check_disposed!
      _check_image!(image)
      _retain(image)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      z = _opt(option, :z, default: 0).to_f
      angle = _opt(option, :angle, default: 0).to_f
      sx = _opt(option, :scale_x, :scalex, default: 1).to_f
      sy = _opt(option, :scale_y, :scaley, default: 1).to_f
      cx_raw = _opt(option, :center_x, :centerx)
      cy_raw = _opt(option, :center_y, :centery)
      alpha = _opt(option, :alpha, default: 255).to_i
      blend = self.class._blend_to_int(option[:blend])
      color = DXRuby._color_to_uint(_opt(option, :color, default: [255, 255, 255]))
      # offset_sync: (x,y) is where (center_x,center_y) lands
      if option[:offset_sync]
        x, y = _apply_offset_sync(x, y, image, cx_raw, cy_raw)
      end
      cx, cy, rcx, rcy = _resolve_centers(image, cx_raw, cy_raw)
      shader = option.key?(:shader) ? option[:shader] : option["shader"]
      unless shader.nil?
        DXRuby._check_shader!(shader)
        shader._apply_to_native
        _retain(*NativeLifetime.shader_refs(shader))
        if image.is_a?(RenderTarget)
          DXRubyGL.rendertarget_draw_shader_ex_rt(@ptr, x.to_i, y.to_i, image.ptr, shader.core.ptr,
            angle, sx, sy, rcx, rcy, alpha, blend, color, z)
        else
          DXRubyGL.rendertarget_draw_shader_ex_image(@ptr, x.to_i, y.to_i, image.ptr, shader.core.ptr,
            angle, sx, sy, cx, cy, alpha, blend, color, z)
        end
        return nil
      end
      if image.is_a?(RenderTarget)
        DXRubyGL.rendertarget_draw_rendertarget_ex(@ptr, x.to_i, y.to_i, image.ptr,
          angle, sx, sy, rcx, rcy, alpha, blend, color, z)
      else
        DXRubyGL.rendertarget_draw_image_ex_c(@ptr, x.to_i, y.to_i, image.ptr,
          angle, sx, sy, cx, cy, alpha, blend, color, z)
      end
      nil
    end

    # 文字列を描きます。引数と +option+ は Window.draw_font と同じです。
    def draw_font(x, y, string, font, option = {})
      _check_disposed!
      raise TypeError, "string must be a String" unless string.is_a?(String)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      raise TypeError, "font must be a Font" unless font.is_a?(Font)
      z = _opt(option, :z, default: 0).to_f
      color = DXRuby._color_to_uint(_opt(option, :color, default: [255, 255, 255]))
      # scale/angle/center/alpha/blend are ignored (Window parity, see limitation)
      _retain(font)
      DXRubyGL.rendertarget_draw_font(@ptr, x.to_i, y.to_i, font.ptr, DXRuby._to_utf8(string), color, z)
      nil
    end

    # 文字列を、縁取りや影を付けて描きます。引数と +option+ は Window.draw_font_ex と同じです。
    def draw_font_ex(x, y, string, font, option = {})
      _check_disposed!
      raise TypeError, "string must be a String" unless string.is_a?(String)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      raise TypeError, "font must be a Font" unless font.is_a?(Font)
      flat = DXRuby._to_utf8(string).gsub(/\r?\n/, "")
      z = _opt(option, :z, default: 0).to_f
      color = DXRuby._color_to_uint(_opt(option, :color, default: [255, 255, 255]))
      edge_width = _opt(option, :edge_width, default: option[:edge] ? 2 : 0).to_i
      edge_color = DXRuby._color_to_uint(_opt(option, :edge_color, default: 0xFF000000))
      shadow_flag = option[:shadow] ? 1 : 0
      shadow_x = _opt(option, :shadow_x, default: 2).to_i
      shadow_y = _opt(option, :shadow_y, default: 2).to_i
      shadow_color = DXRuby._color_to_uint(_opt(option, :shadow_color, default: 0xFF000000))
      _retain(font)
      DXRubyGL.rendertarget_draw_font_ex(@ptr, x.to_i, y.to_i, font.ptr, flat, color,
        edge_width, edge_color, shadow_flag, shadow_x, shadow_y, shadow_color, z)
      nil
    end

    # マップチップを並べてマップを描きます。引数は Window.draw_tile と同じです。
    # +size_x+ / +size_y+ を +nil+ にした場合は、この RenderTarget の大きさから決めます。
    def draw_tile(base_x, base_y, map, image_array, start_x, start_y, size_x, size_y, z = 0)
      _check_disposed!
      base_x = 0 if base_x.nil?
      base_y = 0 if base_y.nil?
      start_x = 0 if start_x.nil?
      start_y = 0 if start_y.nil?
      raise TypeError, "map must be an Array" unless map.is_a?(Array)
      raise TypeError, "image_array must be an Array" unless image_array.is_a?(Array)
      flat_images = image_array.flatten
      flat_images.each do |img|
        next if img.nil?
        raise TypeError, "image_array must contain Image" unless img.is_a?(Image)
      end
      if map.is_a?(Array) && map[0].is_a?(Array)
        map_h = map.length
        map_w = map[0].length
        flat_map = map.flatten
      else
        flat_map = map
        map_w = nil
        map_h = nil
      end
      tile_w = flat_images.compact.first&.width || 32
      tile_h = flat_images.compact.first&.height || 32
      if size_x.nil? || size_y.nil?
        auto_sx = (width.to_i + tile_w - 1) / tile_w + 1
        auto_sy = (height.to_i + tile_h - 1) / tile_h + 1
        size_x = auto_sx if size_x.nil?
        size_y = auto_sy if size_y.nil?
      end
      if map_w.nil?
        map_w = size_x.to_i
        map_h = (flat_map.length + map_w - 1) / map_w
      end
      mapdata_ptrs = FFI::MemoryPointer.new(:pointer, flat_images.length)
      flat_images.each_with_index do |img, i|
        mapdata_ptrs.put_pointer(i * FFI::Pointer.size, img.nil? ? nil : img.ptr)
      end
      map_arr = FFI::MemoryPointer.new(:int, flat_map.length)
      flat_map.each_with_index do |v, i|
        map_arr.put_int32(i * 4, v.nil? ? -1 : v.to_i)
      end
      # The tile picture keeps raw pointers to both FFI buffers until rendered.
      _retain(*flat_images, mapdata_ptrs, map_arr)
      DXRubyGL.rendertarget_draw_tile(@ptr, base_x.to_i, base_y.to_i, size_x.to_i, size_y.to_i,
        start_x.to_i, start_y.to_i,
        mapdata_ptrs, flat_images.length, map_arr, map_w.to_i, map_h.to_i, z.to_f)
      nil
    end

    # 画像を、指定した 4 点に合わせて変形して描きます。引数と +option+ は
    # Window.draw_morph と同じです。
    def draw_morph(x1, y1, x2, y2, x3, y3, x4, y4, image, option = {})
      _check_disposed!
      _check_image!(image)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      z = _opt(option, :z, default: 0).to_f
      dividex = _opt(option, :dividex, :divide_x, default: 1).to_i
      dividey = _opt(option, :dividey, :divide_y, default: 1).to_i
      alpha = _opt(option, :alpha, default: 255).to_i
      blend = self.class._blend_to_int(option[:blend])
      # :color is accepted but ignored (Window parity)
      _retain(image)
      if image.is_a?(RenderTarget)
        DXRubyGL.rendertarget_draw_morph_rt(@ptr, x1.to_f, y1.to_f, x2.to_f, y2.to_f,
          x3.to_f, y3.to_f, x4.to_f, y4.to_f,
          image.ptr, dividex, dividey, alpha, blend, z)
      else
        DXRubyGL.rendertarget_draw_morph(@ptr, x1.to_f, y1.to_f, x2.to_f, y2.to_f,
          x3.to_f, y3.to_f, x4.to_f, y4.to_f,
          image.ptr, dividex, dividey, alpha, blend, z)
      end
      nil
    end

    # 今の内容を Image にして返します。予約されている描画は先に実行されます。
    def to_image
      _check_disposed!
      ptr = DXRubyGL.rendertarget_to_image(@ptr)
      return nil if ptr.nil? || ptr.null?
      Image._wrap(ptr)
    end
    alias toImage to_image

    # camelCase + legacy aliases (instance methods)
    alias drawPixel draw_pixel
    alias drawLine draw_line
    alias drawBox draw_box
    alias drawBoxFill draw_box_fill
    alias drawCircle draw_circle
    alias drawCircleFill draw_circle_fill
    alias drawAlpha draw_alpha
    alias drawAdd draw_add
    alias drawSub draw_sub
    alias drawShader draw_shader
    alias drawScale draw_scale
    alias drawRot draw_rot
    alias drawEx draw_ex
    alias drawFont draw_font
    alias drawFontEx draw_font_ex
    alias drawText draw_font
    alias drawTextEx draw_font_ex
    alias draw_text draw_font
    alias draw_text_ex draw_font_ex
    alias drawMorph draw_morph
    alias drawTile draw_tile
    alias drawTiles draw_tile
    alias draw_tiles draw_tile
    alias minFilter min_filter
    alias magFilter mag_filter
    alias minFilter= min_filter=
    alias magFilter= mag_filter=
  end
end
