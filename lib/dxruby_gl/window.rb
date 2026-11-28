#--
# window.rb - DXRuby::Window (Window API互換)
#++

require 'rbconfig'

module DXRuby
  # ウィンドウとメインループ、画面への描画を受け持つモジュールです。
  #
  #   require 'dxruby'
  #
  #   Window.caption = "サンプル"
  #   Window.width  = 640
  #   Window.height = 480
  #   image = Image.new(32, 32, C_WHITE)
  #
  #   Window.loop do
  #     break if Input.key_push?(K_ESCAPE)
  #     Window.draw(100, 100, image)
  #   end
  #
  # == ウィンドウが作られるタイミング
  #
  # ウィンドウは Window.loop、Window.create、または Image.new など OpenGL を使う最初の
  # 呼び出しで自動的に作られます。それより前に設定した +width+ / +height+ /
  # +caption+ などは、作られるときに反映されます。作れない環境（ディスプレイが無い、
  # OpenGL 3.3 非対応）では DXRubyError を送出します。
  #
  # == 描画の予約と z
  #
  # <tt>draw_*</tt> メソッドはその場では描かず、予約だけを行います。予約はフレームの
  # 終わり（Window.loop のブロックを抜けた後）に z の小さい順に描かれます。z が同じ
  # ものは呼び出した順です。<tt>draw_*</tt> の戻り値は +nil+ です。
  #
  # == 描画オプション
  #
  # draw_ex / draw_morph / draw_font / draw_font_ex の +option+ に渡す Hash の
  # 主なキーです。値が +nil+ のキーは省略と同じ扱いです。
  #
  # <tt>:z</tt> :: 描画順（既定 0）
  # <tt>:alpha</tt> :: 不透明度 0〜255（既定 255）
  # <tt>:blend</tt>::
  #   合成方法。<tt>:alpha</tt>（既定）, <tt>:none</tt>, <tt>:add</tt>,
  #   <tt>:add2</tt>, <tt>:sub</tt>, <tt>:sub2</tt> または <tt>BLEND_*</tt> 定数
  # <tt>:color</tt> :: 乗算する色（既定は白＝そのまま）
  #
  # オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] の
  # 「2. Window」を参照してください。
  module Window
    # Pending settings (applied on first initialization)
    # x/y are nil until explicitly set: with no position request the window
    # opens at the OS default position (do NOT move it to (0,0)).
    @@initialized    = false
    @@pending_x       = nil
    @@pending_y       = nil
    @@pending_width   = 640
    @@pending_height  = 480
    @@pending_caption = "DXRubyGL Application"
    @@pending_fps     = 60
    @@pending_windowed = true
    @@pending_bgcolor = nil  # nil = use backend default (uint)
    @@pending_scale   = 1.0
    @@pending_frameskip = false
    @@pending_min_filter = DXRubyGL::TEXF_POINT
    @@pending_mag_filter = DXRubyGL::TEXF_POINT
    @@pending_ox = 0
    @@pending_oy = 0

    # one-shot autocall hashes (DXRuby: before_call/after_call)
    @@before_call = {}
    @@after_call  = {}

    BLEND_SYMBOLS = DXRuby::Blend::SYMBOLS # :nodoc:

    def self._blend_to_int(blend) # :nodoc:
      DXRuby::Blend.to_int(blend)
    end

    # Strict validation for image-taking draw_* (type + disposed).
    # RenderTarget keeps its own message, matching RenderTarget#_check_image!.
    def self._check_image!(image) # :nodoc:
      unless image.is_a?(DXRuby::Image) || image.is_a?(DXRuby::RenderTarget)
        raise TypeError, "image must be an Image or RenderTarget"
      end
      if image.disposed?
        raise DXRuby::DXRubyError, image.is_a?(DXRuby::RenderTarget) ? "disposed RenderTarget" : "disposed Image"
      end
    end

    # Keep draw sources alive until the screen queue is rendered
    # (the queue holds raw native pointers; see NativeLifetime).
    def self._retain(*objs) # :nodoc:
      NativeLifetime.retain(self, *objs)
    end

    def self._check_font!(font) # :nodoc:
      raise TypeError, "font must be a Font" unless font.is_a?(DXRuby::Font)
      raise DXRuby::DXRubyError, "disposed Font" if font.disposed?
    end

    # Internal: apply pending settings to the native backend (extracted:
    # _ensure_initialized and create shared this block verbatim).
    #
    # Raises DXRubyError when GLFW or the window / GL context cannot be
    # created (no display, no OpenGL 3.3). Continuing would mark the window
    # initialized and the next GL call (Image.new etc.) would call unloaded
    # GL functions and crash the process.
    def self._apply_pending_settings! # :nodoc:
      _check_gl_thread!
      # macOS (Cocoa) can create a window on the main thread only; elsewhere
      # the OS kills the process.
      if MACOS && !Thread.current.equal?(Thread.main)
        raise DXRuby::DXRubyError, "the window must be created from the main thread on macOS"
      end
      if DXRubyGL.window_init == 0
        raise DXRuby::DXRubyError, "Failed to initialize GLFW - Window_create"
      end
      DXRubyGL.window_set_scale(@@pending_scale.to_f)
      if DXRubyGL.window_create(@@pending_width, @@pending_height, @@pending_windowed ? 1 : 0) == 0
        raise DXRuby::DXRubyError, "Failed to create window (OpenGL 3.3 context) - Window_create"
      end
      DXRubyGL.window_set_caption(DXRuby._to_utf8(@@pending_caption))
      DXRubyGL.window_set_fps(@@pending_fps.nil? ? 0 : @@pending_fps.to_i)
      DXRubyGL.window_set_frameskip(@@pending_frameskip ? 1 : 0)
      DXRubyGL.window_set_min_filter(@@pending_min_filter.to_i)
      DXRubyGL.window_set_mag_filter(@@pending_mag_filter.to_i)
      DXRubyGL.window_set_ox(@@pending_ox.to_i)
      DXRubyGL.window_set_oy(@@pending_oy.to_i)
      # Move only when the user requested a position - otherwise the
      # window stays at the OS default position.
      DXRubyGL.window_set_x(@@pending_x.to_i) unless @@pending_x.nil?
      DXRubyGL.window_set_y(@@pending_y.to_i) unless @@pending_y.nil?
      unless @@pending_bgcolor.nil?
        DXRubyGL.window_set_bgcolor_argb(@@pending_bgcolor)
      end
      DXRubyGL.audio_init
      @@gl_thread = Thread.current
      _arm_exit_hook
    end

    # Internal: destroy the window at process exit. Armed when a window is
    # created (not at require time) because at_exit handlers run in reverse
    # order: the require-time handlers run before handlers registered
    # earlier (e.g. minitest/autorun, which runs the tests at exit), so a
    # window created there would reach process teardown alive. One-shot,
    # re-armed after it fires (a window created after _shutdown is covered).
    @@exit_hook_armed = false

    def self._arm_exit_hook # :nodoc:
      return if @@exit_hook_armed
      @@exit_hook_armed = true
      at_exit do
        @@exit_hook_armed = false
        begin
          _shutdown
        rescue StandardError
        end
      end
    end
    private_class_method :_arm_exit_hook

    # The thread that created the window. The GL context belongs to it:
    # GL calls from any other thread have no current context and crash the
    # process (SIGSEGV), so they raise instead.
    @@gl_thread = nil
    MACOS = RbConfig::CONFIG['host_os'].match?(/darwin/) # :nodoc:
    private_constant :MACOS

    # Internal: raise unless the caller runs on the window's thread (no-op
    # while no window exists). Fibers of that thread are fine.
    def self._check_gl_thread! # :nodoc:
      t = @@gl_thread
      return if t.nil? || t.equal?(Thread.current)
      raise DXRuby::DXRubyError,
        "OpenGL operations must be called from the thread that created the window"
    end

    # Internal: ensure GL context exists before OpenGL-dependent operations.
    # The window is reused across loops (DXRuby parity): if it was hidden by
    # Close()/loop-exit, window_create reshows the same window/context.
    def self._ensure_initialized # :nodoc:
      _check_gl_thread!
      if @@initialized && DXRubyGL.window_is_created != 0
        NativeLifetime.release_pending if NativeLifetime.pending_count > 0
        return
      end
      _apply_pending_settings!
      @@initialized = true
    end

    # ウィンドウを今すぐ作ります。呼ばなくても Window.loop などが自動的に作るので、
    # 通常は不要です（dxruby_gl の拡張で引数を受け取れます）。
    #
    # width, height :: 画面の幅と高さ（ピクセル）
    # windowed_or_caption::
    #   +true+ でウィンドウ表示、+false+ でフルスクリーン。
    #   文字列を渡すとウィンドウ表示でそれをキャプションにします
    #
    # 作れない環境では DXRubyError を送出します。戻り値は +nil+ です。
    def self.create(width = 640, height = 480, windowed_or_caption = true)
      @@pending_width   = width
      @@pending_height  = height
      @@pending_windowed = windowed_or_caption.is_a?(String) ? true : windowed_or_caption
      @@pending_caption = windowed_or_caption if windowed_or_caption.is_a?(String)
      _apply_pending_settings!
      @@initialized = true
      nil
    end

    # FPS / frame load tracking (Ruby-side measurement for get_load)
    @@frame_load     = 0.0
    @@fps_count      = 0
    @@fps_sec_start  = nil

    # Run before_call/after_call hooks, isolating callback errors (extracted
    # from loop: the two blocks were verbatim duplicates apart from the label).
    def self._run_hooks(hooks, label) # :nodoc:
      hooks.each_value do |cb|
        begin
          cb.call
        rescue => e
          warn "Window.#{label}: #{e.class}: #{e.message}"
        end
      end
    end

    # Update frame-load estimate and fps window (extracted from loop).
    def self._record_frame(frame_start, process_end, frame_end) # :nodoc:
      base_fps = (@@pending_fps.nil? || @@pending_fps.to_i <= 0) ? 60 : @@pending_fps.to_i
      target_ft = 1.0 / base_fps
      process_ft = process_end - frame_start
      @@frame_load = [[process_ft / target_ft * 100.0, 0.0].max, 100.0].min

      @@fps_count += 1
      elapsed = frame_end - @@fps_sec_start
      if elapsed >= 1.0
        @@fps_count  = 0
        @@fps_sec_start = frame_end
      end
    end

    # メインループです。毎フレーム、入力を更新してからブロックを呼び、ブロックの中で
    # 予約された描画を画面に出して、Window.fps に合わせて待ちます。
    #
    #   Window.loop do
    #     break if Input.key_push?(K_ESCAPE)
    #     Window.draw(0, 0, image)
    #   end
    #
    # close_cancel::
    #   +true+ にすると、ウィンドウの閉じるボタンが押されてもループを
    #   終了しません。押されたことは Input.requested_close? で調べます
    #
    # ループは、閉じるボタンが押されたとき（+close_cancel+ が偽の場合）、ブロックの中で
    # +break+ したとき、Window.close を呼んだときに終わります。ループを抜けても
    # ウィンドウは残り、次の Window.loop は同じウィンドウを使います。
    #
    # 毎フレーム、ブロックの前に Window.before_call、後に Window.after_call に登録した
    # 処理を呼びます。戻り値は +true+ です。ブロックが無いと LocalJumpError になります。
    def self.loop(close_cancel = false, &block)
      raise LocalJumpError, "no block given" unless block_given?
      _ensure_initialized
      @@fps_sec_start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      @@fps_count = 0
      begin
        while DXRubyGL.window_loop_tick != 0
          # X-button close request handling (checked at top, like the original)
          if DXRubyGL.window_is_close_requested != 0
            unless close_cancel
              DXRubyGL.window_close
              break
            end
            # close_cancel=true: keep looping; user observes via Input.requested_close?
          end

          frame_start = Process.clock_gettime(Process::CLOCK_MONOTONIC)

          _run_hooks(@@before_call, "before_call")

          block.call

          # Window.close inside the block hides the window -> end this loop
          if DXRubyGL.window_is_created == 0
            break
          end

          _run_hooks(@@after_call, "after_call")

          process_end = Process.clock_gettime(Process::CLOCK_MONOTONIC)

          DXRubyGL.window_update
          # delayed_dispose予約分を描画終了後に解放
          begin
            DXRuby::Image._flush_delayed
          rescue
          end
          # GC release: drop keep-alive refs of rendered queues, then free
          # native objects whose Ruby owners were collected.
          NativeLifetime.end_frame

          frame_end = Process.clock_gettime(Process::CLOCK_MONOTONIC)

          _record_frame(frame_start, process_end, frame_end)
        end
      rescue Interrupt
        # Ctrl+C: 正常終了（ウィンドウは維持し、プロセス終了時に破棄）
      end
      true
    end

    # Internal: cleanup audio + window (process exit only)
    def self._shutdown # :nodoc:
      return unless @@initialized
      @@initialized = false
      @@gl_thread = nil
      begin
        # Free collected objects while GL/audio still exist; afterwards
        # finalizers no longer reach native code.
        NativeLifetime.shutdown!
      rescue
      end
      begin
        DXRubyGL.audio_shutdown
      rescue
      end
      begin
        DXRubyGL.window_shutdown
      rescue
      end
    end

    # ウィンドウを閉じます（非表示にします）。実行中の Window.loop はそのフレームで
    # 終了します。その後 Window.loop や描画メソッドを呼ぶと、同じウィンドウがもう一度
    # 表示されます。ウィンドウが作られていなければ何もしません。
    def self.close
      # No window yet: no-op (original parity).
      # Otherwise hides the window immediately (context kept for reuse).
      unless @@initialized
        return nil
      end
      DXRubyGL.window_close
      nil
    end

    # ウィンドウが作られて表示されていれば +true+ を返します。
    def self.created?
      @@initialized ? DXRubyGL.window_is_created != 0 : false
    end

    # ウィンドウがまだ作られていないか、閉じられていれば +true+ を返します。
    def self.closed?
      @@initialized ? DXRubyGL.window_is_closed != 0 : true
    end

    # --- position / size ---

    # ウィンドウの X 座標（タイトルバーを含むウィンドウ全体の左上）を返します。
    def self.x
      @@initialized ? DXRubyGL.window_get_x : (@@pending_x || 0)
    end

    # ウィンドウの X 座標を設定します。ウィンドウを作った後でも変更できます。
    # 一度も位置を指定しなければ、ウィンドウは OS の既定の位置に表示されます。
    def self.x=(val)
      @@pending_x = val.to_i
      DXRubyGL.window_set_x(@@pending_x) if @@initialized
      val
    end

    # ウィンドウの Y 座標（タイトルバーを含むウィンドウ全体の左上）を返します。
    def self.y
      @@initialized ? DXRubyGL.window_get_y : (@@pending_y || 0)
    end

    # ウィンドウの Y 座標を設定します。Window.x= と同様です。
    def self.y=(val)
      @@pending_y = val.to_i
      DXRubyGL.window_set_y(@@pending_y) if @@initialized
      val
    end

    # 画面（描画領域）の幅を返します。既定値は 640 です。
    def self.width
      @@initialized ? DXRubyGL.window_get_width : @@pending_width
    end

    # 画面の幅を設定します。ウィンドウを作った後でも変更できます。
    def self.width=(val)
      @@pending_width = val.to_i
      DXRubyGL.window_resize(@@pending_width, @@pending_height) if @@initialized
      val
    end

    # 画面（描画領域）の高さを返します。既定値は 480 です。
    def self.height
      @@initialized ? DXRubyGL.window_get_height : @@pending_height
    end

    # 画面の高さを設定します。ウィンドウを作った後でも変更できます。
    def self.height=(val)
      @@pending_height = val.to_i
      DXRubyGL.window_resize(@@pending_width, @@pending_height) if @@initialized
      val
    end

    # 画面の幅と高さをまとめて変更します。戻り値は +nil+ です。
    def self.resize(width, height)
      @@pending_width = width.to_i
      @@pending_height = height.to_i
      DXRubyGL.window_resize(@@pending_width, @@pending_height) if @@initialized
      nil
    end

    # タイトルバーの文字列を返します。
    def self.caption
      if @@initialized
        buf = FFI::MemoryPointer.new(:char, 1024)
        DXRubyGL.window_get_caption(buf, 1024)
        buf.get_string(0).force_encoding(Encoding::UTF_8)
      else
        @@pending_caption
      end
    end

    # タイトルバーの文字列を設定します。
    def self.caption=(val)
      @@pending_caption = val.to_s
      DXRubyGL.window_set_caption(DXRuby._to_utf8(@@pending_caption)) if @@initialized
      val
    end

    # 画面の表示倍率を返します。既定値は 1.0 です。
    def self.scale
      @@initialized ? DXRubyGL.window_get_scale : @@pending_scale
    end

    # 画面の表示倍率を設定します。描画の座標系（Window.width × Window.height）は
    # そのままで、ウィンドウが <tt>width * scale</tt> × <tt>height * scale</tt> の大きさになり、
    # 画面全体が拡大して表示されます。拡大の補間方法は Window.mag_filter に従います。
    def self.scale=(val)
      @@pending_scale = val.to_f
      DXRubyGL.window_set_scale(@@pending_scale) if @@initialized
      val
    end

    # ウィンドウ表示なら +true+、フルスクリーンなら +false+ を返します。
    def self.windowed?
      @@initialized ? DXRubyGL.window_is_windowed != 0 : !!@@pending_windowed
    end

    # +true+ でウィンドウ表示、+false+ でフルスクリーンにします。実行中にも切り替えられます。
    # フルスクリーンはプライマリモニタに表示します。
    def self.windowed=(val)
      @@pending_windowed = !!val
      DXRubyGL.window_set_windowed(@@pending_windowed ? 1 : 0) if @@initialized
      val
    end

    # フルスクリーンなら +true+ を返します。
    def self.full_screen?
      @@initialized ? DXRubyGL.window_is_fullscreen != 0 : !@@pending_windowed
    end

    # +true+ でフルスクリーン、+false+ でウィンドウ表示にします。
    def self.full_screen=(val)
      @@pending_windowed = !val
      DXRubyGL.window_set_windowed(@@pending_windowed ? 1 : 0) if @@initialized
      val
    end

    # --- fps ---

    # 設定されている FPS（1 秒あたりのフレーム数）を返します。既定値は 60 です。
    # +nil+ を設定した場合は +nil+ を返します。実際に出ている FPS は Window.real_fps で調べます。
    def self.fps
      @@pending_fps.nil? ? nil : @@pending_fps.to_i
    end

    # 直近 1 秒間に実際に処理できたフレーム数を返します。
    def self.real_fps
      @@initialized ? DXRubyGL.window_get_real_fps : 0
    end

    # FPS を設定します。+nil+ または 0 にすると待たずに最高速で動きます。
    # 垂直同期が常に有効なので、ディスプレイのリフレッシュレートを超える値を設定しても
    # 実際の FPS はそこで頭打ちになります。
    def self.fps=(val)
      @@pending_fps = val.nil? ? nil : val.to_i
      DXRubyGL.window_set_fps(@@pending_fps.nil? ? 0 : @@pending_fps) if @@initialized
      val
    end

    # フレームスキップが有効なら +true+ を返します。既定は無効です。
    def self.frameskip?
      @@initialized ? DXRubyGL.window_get_frameskip != 0 : !!@@pending_frameskip
    end

    # 処理が間に合わなかったときの動作を設定します。偽（既定）では、遅れた分を
    # 取り戻すまで待ち時間なしで動き続けます。真にすると、遅れを取り戻そうとせず、
    # 次のフレームから通常の間隔に戻します。どちらの場合も描画は省略しません
    # （オリジナルは描画を 1 フレーム省きます）。
    def self.frameskip=(val)
      @@pending_frameskip = !!val
      DXRubyGL.window_set_frameskip(@@pending_frameskip ? 1 : 0) if @@initialized
      val
    end

    # --- bgcolor ---

    # 背景色を <tt>[R, G, B]</tt> の配列で返します。既定は黒です。
    def self.bgcolor
      uint = @@initialized ? DXRubyGL.window_get_bgcolor : (@@pending_bgcolor || 0xFF000000)
      a = (uint >> 24) & 0xFF
      r = (uint >> 16) & 0xFF
      g = (uint >> 8) & 0xFF
      b = uint & 0xFF
      [r, g, b]
    end

    # 背景色を設定します。毎フレーム、画面はこの色で塗りつぶしてから描画されます。
    # <tt>[R, G, B]</tt> / <tt>[A, R, G, B]</tt> の配列か、0xAARRGGBB の整数で指定します。
    def self.bgcolor=(val)
      uint = DXRuby._color_to_uint(val)
      # DXRuby: 3要素配列はalpha=255扱い。内部はARGB uintで保持
      @@pending_bgcolor = uint
      DXRubyGL.window_set_bgcolor_argb(uint) if @@initialized
      val
    end

    # --- filters ---

    # 縮小して描くときの補間方法（<tt>TEXF_*</tt>）を返します。既定は TEXF_POINT です。
    def self.min_filter
      @@initialized ? DXRubyGL.window_get_min_filter : @@pending_min_filter
    end

    # 縮小して描くときの補間方法を設定します。TEXF_POINT（補間なし）か
    # TEXF_LINEAR（線形補間）を指定します。文字と、シェーダを使う描画には影響しません。
    def self.min_filter=(val)
      @@pending_min_filter = val.to_i
      DXRubyGL.window_set_min_filter(@@pending_min_filter) if @@initialized
      val
    end

    # 拡大して描くときの補間方法（<tt>TEXF_*</tt>）を返します。既定は TEXF_POINT です。
    def self.mag_filter
      @@initialized ? DXRubyGL.window_get_mag_filter : @@pending_mag_filter
    end

    # 拡大して描くときの補間方法を設定します。既定の TEXF_POINT ではドットがくっきり
    # 拡大されます。なめらかにしたい場合は TEXF_LINEAR を指定します
    # （オリジナルの既定は線形補間です）。
    def self.mag_filter=(val)
      @@pending_mag_filter = val.to_i
      DXRubyGL.window_set_mag_filter(@@pending_mag_filter) if @@initialized
      val
    end

    # --- ox/oy ---

    # X 方向の描画位置の補正値を返します。既定値は 0 です。
    def self.ox
      @@initialized ? DXRubyGL.window_get_ox : @@pending_ox
    end

    # X 方向の描画位置の補正値を設定します。画面への描画のすべての X 座標から
    # この値が引かれます。広いマップの中で、画面の左上がどこにあるかを指定する使い方です。
    # 設定した後に呼んだ描画から有効です。
    def self.ox=(val)
      @@pending_ox = val.to_i
      DXRubyGL.window_set_ox(@@pending_ox) if @@initialized
      val
    end

    # Y 方向の描画位置の補正値を返します。既定値は 0 です。
    def self.oy
      @@initialized ? DXRubyGL.window_get_oy : @@pending_oy
    end

    # Y 方向の描画位置の補正値を設定します。Window.ox= と同様です。
    def self.oy=(val)
      @@pending_oy = val.to_i
      DXRubyGL.window_set_oy(@@pending_oy) if @@initialized
      val
    end

    # --- misc ---

    # 直前のフレームの処理負荷を 0.0〜100.0 で返します。Window.fps で決まる 1 フレームの
    # 時間のうち、ブロックの処理に使った時間の割合です。
    def self.get_load
      @@frame_load
    end

    # ウィンドウがアクティブ（入力を受け取る状態）なら +true+ を返します。
    def self.active?
      @@initialized ? DXRubyGL.window_is_active != 0 : false
    end

    # ウィンドウを作ってからの経過時間をミリ秒（Float）で返します。
    # ウィンドウが無いときは 0.0 を返します。
    def self.running_time
      @@initialized ? DXRubyGL.window_running_time : 0.0
    end

    # プライマリモニタで使える画面モードの一覧を <tt>[[幅, 高さ, リフレッシュレート], ...]</tt> で
    # 返します。モニタが認識されていない場合は空の配列を返します。
    def self.get_screen_modes
      DXRubyGL.window_init unless @@initialized
      n = DXRubyGL.window_get_screen_modes(nil, 0)
      return [] if n <= 0
      buf = FFI::MemoryPointer.new(:int, n * 3)
      DXRubyGL.window_get_screen_modes(buf, n)
      modes = []
      n.times do |i|
        modes << [buf.get_int32(i * 12), buf.get_int32(i * 12 + 4), buf.get_int32(i * 12 + 8)]
      end
      modes
    end

    # 現在の画面モードを <tt>[幅, 高さ, リフレッシュレート]</tt> で返します。
    # モニタが認識されていない場合は <tt>[画面の幅, 画面の高さ, 60]</tt> を返します。
    def self.get_current_modes
      DXRubyGL.window_init unless @@initialized
      wp = FFI::MemoryPointer.new(:int, 1)
      hp = FFI::MemoryPointer.new(:int, 1)
      rp = FFI::MemoryPointer.new(:int, 1)
      DXRubyGL.window_get_current_mode(wp, hp, rp)
      [wp.get_int32(0), hp.get_int32(0), rp.get_int32(0)]
    end

    # 毎フレーム、Window.loop のブロックより前に呼ぶ処理を登録する Hash を返します。
    # 値に +call+ できるオブジェクトを入れます。キーは区別のためだけに使われます。
    #
    #   Window.before_call[:scene] = -> { scene.update }
    #
    # 登録した処理の中で例外が起きた場合は、警告を表示して続行します。
    def self.before_call
      @@before_call
    end

    # 毎フレーム、Window.loop のブロックより後（描画の前）に呼ぶ処理を登録する Hash を
    # 返します。使い方は Window.before_call と同じです。
    def self.after_call
      @@after_call
    end

    # ウィンドウのアイコンを画像ファイルから設定します。PNG / JPG / BMP などを指定できます。
    # 読み込めなかった場合は何もしません（例外になりません）。戻り値は +nil+ です。
    def self.load_icon(path)
      _ensure_initialized
      DXRubyGL.window_load_icon(DXRuby._to_utf8(path))
      nil
    end

    # --- screenshot ---

    # 現在の画面を画像ファイルに保存します。
    #
    # path :: 保存先のファイル名
    # format::
    #   FORMAT_JPG（既定）, FORMAT_PNG, FORMAT_BMP。拡張子からの自動判定は
    #   しないので、JPEG 以外で保存するときは必ず指定してください
    #
    # 戻り値は +nil+ です。
    def self.get_screen_shot(path, format = DXRubyGL::FORMAT_JPG)
      _ensure_initialized
      fmt = format.nil? ? DXRubyGL::FORMAT_JPG : format.to_i
      DXRubyGL.window_screenshot_ex(DXRuby._to_utf8(path), fmt)
      nil
    end

    # --- dialogs (NFD) ---

    # filter: [["表示名", "*.ext;*.ext2"], ...] DXRuby形式
    # NFD spec ("ext,ext2") に変換して1グループとして渡す
    def self._filter_to_nfd_spec(filter) # :nodoc:
      return "" if filter.nil?
      raise TypeError, "filter must be an Array" unless filter.is_a?(Array)
      exts = []
      filter.each do |pair|
        raise TypeError, "filter entry must be [name, pattern]" unless pair.is_a?(Array) && pair.length >= 2
        pattern = DXRuby._to_utf8(pair[1])
        # "*.jpg;*.png" / "*.jpg *.png" / "*.jpg,*.png" -> ["jpg","png"]
        pattern.split(/[;, ]+/).each do |tok|
          tok = tok.strip.sub(/\A\*\./, "").sub(/\A\./, "")
          next if tok.empty? || tok == "*"
          exts << tok
        end
      end
      exts.uniq.join(",")
    end

    def self._dialog_outbuf # :nodoc:
      FFI::MemoryPointer.new(:char, 4096)
    end

    # ファイルを開くダイアログを表示し、選ばれたファイルのパスを返します。
    # キャンセルされた場合は +nil+ を返します。
    #
    # filter::
    #   <tt>[["画像", "*.png;*.jpg"], ...]</tt> の形で拡張子を指定します。
    #   +nil+ ですべてのファイル。拡張子はまとめて 1 つのグループとして扱います
    # title :: 互換のための引数です（ダイアログには反映されません）
    def self.open_filename(filter, title)
      _ensure_initialized
      spec = _filter_to_nfd_spec(filter)
      buf = _dialog_outbuf
      ok = DXRubyGL.window_open_filename(spec, DXRuby._to_utf8(title), buf, 4096)
      return nil if ok == 0
      buf.get_string(0).force_encoding(Encoding::UTF_8)
    end

    # ファイルを保存するダイアログを表示し、指定されたパスを返します。
    # キャンセルされた場合は +nil+ を返します。引数は Window.open_filename と同じです。
    def self.save_filename(filter, title)
      _ensure_initialized
      spec = _filter_to_nfd_spec(filter)
      buf = _dialog_outbuf
      ok = DXRubyGL.window_save_filename(spec, DXRuby._to_utf8(title), buf, 4096)
      return nil if ok == 0
      buf.get_string(0).force_encoding(Encoding::UTF_8)
    end

    # フォルダを選ぶダイアログを表示し、選ばれたフォルダのパスを返します。
    # キャンセルされた場合は +nil+ を返します。
    #
    # title :: 互換のための引数です（ダイアログには反映されません）
    # default_dir :: 最初に表示するフォルダ
    def self.folder_dialog(title = nil, default_dir = nil)
      _ensure_initialized
      buf = _dialog_outbuf
      ok = DXRubyGL.window_folder_dialog(title ? DXRuby._to_utf8(title) : "",
        default_dir ? DXRuby._to_utf8(default_dir) : "", buf, 4096)
      return nil if ok == 0
      buf.get_string(0).force_encoding(Encoding::UTF_8)
    end

    # --- draw ---

    # 点を描きます。
    def self.draw_pixel(x, y, color, z = 0)
      _ensure_initialized
      DXRubyGL.draw_pixel(x, y, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # (x1, y1) から (x2, y2) へ線を描きます。
    def self.draw_line(x1, y1, x2, y2, color, z = 0)
      _ensure_initialized
      DXRubyGL.draw_line(x1, y1, x2, y2, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # (x1, y1) と (x2, y2) を対角とする四角形の枠を描きます。
    def self.draw_box(x1, y1, x2, y2, color, z = 0)
      _ensure_initialized
      DXRubyGL.draw_box(x1, y1, x2, y2, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # (x1, y1) と (x2, y2) を対角とする四角形を塗りつぶして描きます。
    def self.draw_box_fill(x1, y1, x2, y2, color, z = 0)
      _ensure_initialized
      DXRubyGL.draw_box_fill(x1, y1, x2, y2, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # 中心 (x, y)、半径 r の円の輪郭を描きます。
    def self.draw_circle(x, y, r, color, z = 0)
      _ensure_initialized
      DXRubyGL.draw_circle(x, y, r, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # 中心 (x, y)、半径 r の円を塗りつぶして描きます。
    def self.draw_circle_fill(x, y, r, color, z = 0)
      _ensure_initialized
      DXRubyGL.draw_circle_fill(x, y, r, DXRuby._color_to_uint(color), z.to_f)
      nil
    end

    # 画像を、左上が (x, y) になるように描きます。
    #
    # image :: Image または RenderTarget
    # z :: 描画順。小さいほど奥（先に描かれる）
    def self.draw(x, y, image, z = 0)
      _ensure_initialized
      _check_image!(image)
      _retain(image)
      if image.is_a?(RenderTarget)
        DXRubyGL.draw_rendertarget_image(x, y, image.ptr, z.to_f)
      else
        DXRubyGL.draw_image(x, y, image.ptr, z.to_f)
      end
      nil
    end

    # 画像を半透明で描きます。+alpha+ は不透明度（0〜255）です。+image+ は Image に限ります。
    def self.draw_alpha(x, y, image, alpha, z = 0)
      _ensure_initialized
      _check_image!(image)
      raise TypeError, "image must be an Image" if image.is_a?(RenderTarget)
      _retain(image)
      DXRubyGL.draw_image_alpha(x, y, image.ptr, alpha.to_i, z.to_f)
      nil
    end

    # 画像を加算合成で描きます。+image+ は Image に限ります。
    def self.draw_add(x, y, image, z = 0)
      _ensure_initialized
      _check_image!(image)
      raise TypeError, "image must be an Image" if image.is_a?(RenderTarget)
      _retain(image)
      DXRubyGL.draw_image_add(x, y, image.ptr, z.to_f)
      nil
    end

    # 画像を減算合成で描きます。+image+ は Image に限ります。
    def self.draw_sub(x, y, image, z = 0)
      _ensure_initialized
      _check_image!(image)
      raise TypeError, "image must be an Image" if image.is_a?(RenderTarget)
      _retain(image)
      DXRubyGL.draw_image_sub(x, y, image.ptr, z.to_f)
      nil
    end

    # 画像を Shader（GLSL）を通して描きます。シェーダのパラメータは、このメソッドを
    # 呼んだ時点の値が使われます。
    #
    # image :: Image または RenderTarget
    # shader :: Shader
    def self.draw_shader(x, y, image, shader, z = 0)
      _ensure_initialized
      _check_image!(image)
      DXRuby._check_shader!(shader)
      shader._apply_to_native
      _retain(image, *NativeLifetime.shader_refs(shader))
      if image.is_a?(DXRuby::RenderTarget)
        DXRubyGL.window_draw_shader_rt(x.to_i, y.to_i, image.ptr, shader.core.ptr, z.to_f)
      else
        DXRubyGL.window_draw_shader_image(x.to_i, y.to_i, image.ptr, shader.core.ptr, z.to_f)
      end
      nil
    end

    # Internal: RenderTarget source with rotation/scale (draw_scale/draw_rot).
    # center nil => surface center, as RenderTarget#draw_scale/draw_rot.
    def self._draw_rendertarget_transformed(x, y, rt, angle, sx, sy, center_x, center_y, z) # :nodoc:
      rcx = center_x.nil? ? rt.width / 2.0 : center_x.to_f
      rcy = center_y.nil? ? rt.height / 2.0 : center_y.to_f
      DXRubyGL.window_draw_rendertarget_ex(x.to_i, y.to_i, rt.ptr,
        angle, sx, sy, rcx, rcy, 255, 0, 0xFFFFFFFF, z.to_f)
    end
    private_class_method :_draw_rendertarget_transformed

    # 画像を拡大・縮小して描きます。
    #
    # scale_x, scale_y :: 横・縦の倍率（負の値で反転）
    # center_x, center_y :: 拡大・縮小の中心（画像内の座標）。省略すると画像の中心
    def self.draw_scale(x, y, image, scale_x, scale_y, center_x = nil, center_y = nil, z = 0)
      _ensure_initialized
      _check_image!(image)
      _retain(image)
      cx = center_x.nil? ? -1.0 : center_x.to_f
      cy = center_y.nil? ? -1.0 : center_y.to_f
      if image.is_a?(RenderTarget)
        # RenderTarget source: RT path with scale (RenderTarget#draw_scale
        # parity; center defaults to the surface center).
        _draw_rendertarget_transformed(x, y, image, 0.0, scale_x.to_f, scale_y.to_f,
          center_x, center_y, z)
      elsif cx < 0 && cy < 0
        DXRubyGL.draw_image_scale(x, y, image.ptr, scale_x.to_f, scale_y.to_f, z.to_f)
      else
        DXRubyGL.draw_image_scale_c(x, y, image.ptr, scale_x.to_f, scale_y.to_f, cx, cy, z.to_f)
      end
      nil
    end

    # 画像を回転して描きます。
    #
    # angle :: 回転角（度。時計回り）
    # center_x, center_y :: 回転の中心（画像内の座標）。省略すると画像の中心
    def self.draw_rot(x, y, image, angle, center_x = nil, center_y = nil, z = 0)
      _ensure_initialized
      _check_image!(image)
      _retain(image)
      cx = center_x.nil? ? -1.0 : center_x.to_f
      cy = center_y.nil? ? -1.0 : center_y.to_f
      if image.is_a?(RenderTarget)
        # RenderTarget source: RT path with rotation (RenderTarget#draw_rot parity).
        _draw_rendertarget_transformed(x, y, image, angle.to_f, 1.0, 1.0,
          center_x, center_y, z)
      elsif cx < 0 && cy < 0
        DXRubyGL.draw_image_rot(x, y, image.ptr, angle.to_f, z.to_f)
      else
        DXRubyGL.draw_image_rot_c(x, y, image.ptr, angle.to_f, cx, cy, z.to_f)
      end
      nil
    end

    # 画像を、回転・拡大縮小・半透明・合成方法などをまとめて指定して描きます。
    #
    #   Window.draw_ex(100, 100, image, angle: 45, scale_x: 2, scale_y: 2, alpha: 128, z: 10)
    #
    # +option+ のキー（共通のものはモジュールの説明を参照）:
    #
    # <tt>:angle</tt> :: 回転角（度。既定 0）
    # <tt>:scale_x</tt>, <tt>:scale_y</tt> :: 横・縦の倍率（既定 1）。<tt>:scalex</tt>, <tt>:scaley</tt> でも可
    # <tt>:center_x</tt>, <tt>:center_y</tt>::
    #   回転・拡大縮小の中心（既定は画像の中心）。
    #   <tt>:centerx</tt>, <tt>:centery</tt> でも可
    # <tt>:alpha</tt>, <tt>:blend</tt>, <tt>:color</tt>, <tt>:z</tt> :: 共通の描画オプション
    # <tt>:shader</tt> :: Shader を指定すると、そのシェーダを通して描きます
    # <tt>:offset_sync</tt>::
    #   真にすると、(x, y) が画像の左上ではなく <tt>:center_x</tt>, <tt>:center_y</tt> の
    #   位置を指すようになります
    def self.draw_ex(x, y, image, option = {})
      _ensure_initialized
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      _check_image!(image)
      _retain(image)
      z = (option[:z] || 0).to_f
      angle = (option[:angle] || 0).to_f
      scalex = (option[:scale_x].nil? ? (option[:scalex].nil? ? 1.0 : option[:scalex]) : option[:scale_x]).to_f
      scaley = (option[:scale_y].nil? ? (option[:scaley].nil? ? 1.0 : option[:scaley]) : option[:scale_y]).to_f
      cx = (option[:center_x].nil? ? (option[:centerx] || -1) : option[:center_x]).to_f
      cy = (option[:center_y].nil? ? (option[:centery] || -1) : option[:center_y]).to_f
      alpha = (option[:alpha].nil? ? 255 : option[:alpha]).to_i
      blend = _blend_to_int(option[:blend])
      color = DXRuby._color_to_uint(option[:color] || [255, 255, 255])
      # offset_sync: (x, y) is where (center_x, center_y) lands
      # (RenderTarget#draw_ex parity; center defaults to the image center).
      if option[:offset_sync]
        ocx = option[:center_x].nil? ? option[:centerx] : option[:center_x]
        ocy = option[:center_y].nil? ? option[:centery] : option[:center_y]
        x = (x.to_f - (ocx.nil? ? image.width / 2.0 : ocx.to_f)).to_i
        y = (y.to_f - (ocy.nil? ? image.height / 2.0 : ocy.to_f)).to_i
      end
      shader = option.key?(:shader) ? option[:shader] : option["shader"]
      unless shader.nil?
        DXRuby._check_shader!(shader)
        shader._apply_to_native
        _retain(*NativeLifetime.shader_refs(shader))
        if image.is_a?(DXRuby::RenderTarget)
          DXRubyGL.window_draw_shader_ex_rt(x.to_i, y.to_i, image.ptr, shader.core.ptr,
            angle, scalex, scaley, cx, cy, alpha, blend, color, z)
        else
          DXRubyGL.window_draw_shader_ex_image(x.to_i, y.to_i, image.ptr, shader.core.ptr,
            angle, scalex, scaley, cx, cy, alpha, blend, color, z)
        end
        return nil
      end
      if image.is_a?(DXRuby::RenderTarget)
        # RenderTarget source: dedicated native path (passing a RenderTarget*
        # to the Image-only draw_image_ex_c is undefined behavior).
        # Center defaults to the surface center (RenderTarget#draw_ex parity).
        cx_raw = option[:center_x].nil? ? option[:centerx] : option[:center_x]
        cy_raw = option[:center_y].nil? ? option[:centery] : option[:center_y]
        rcx = cx_raw.nil? ? image.width / 2.0 : cx
        rcy = cy_raw.nil? ? image.height / 2.0 : cy
        DXRubyGL.window_draw_rendertarget_ex(x.to_i, y.to_i, image.ptr,
          angle, scalex, scaley, rcx, rcy, alpha, blend, color, z)
        return nil
      end
      DXRubyGL.draw_image_ex_c(x, y, image.ptr, angle, scalex, scaley, cx, cy, alpha, blend, color, z)
      nil
    end

    # 文字列を描きます。(x, y) は文字列の左上です。
    #
    #   Window.draw_font(10, 10, "SCORE: #{score}", font, color: C_YELLOW, z: 100)
    #
    # string :: 描く文字列。改行は無視されます。UTF-8 で 255 バイトを超える分は描かれません
    # font :: Font
    # option::
    #   <tt>:color</tt>（文字の色。既定は白）と <tt>:z</tt> が有効です。
    #   拡大縮小・回転・合成方法の指定は無視されます
    #
    # オリジナルの古い形式（色や z を引数で並べる形）は使えません。
    def self.draw_font(x, y, string, font, option = {})
      _ensure_initialized
      raise TypeError, "string must be a String" unless string.is_a?(String)
      _check_font!(font)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      z = (option[:z] || 0).to_f
      color = DXRuby._color_to_uint(option[:color] || [255, 255, 255])
      # font描画の拡縮/回転/blendはGLバックエンドのdraw_fontが未対応のため、
      # optionのうちcolor/zのみ適用する (他は無視)
      _retain(font)
      DXRubyGL.draw_font(x, y, font.ptr, DXRuby._to_utf8(string), color, z)
      nil
    end

    # 文字列を、縁取りや影を付けて描きます。
    #
    #   Window.draw_font_ex(10, 10, "GAME OVER", font, edge: true, edge_color: C_RED, shadow: true)
    #
    # +option+ のキー:
    #
    # <tt>:color</tt> :: 文字の色（既定は白）
    # <tt>:z</tt> :: 描画順
    # <tt>:edge</tt> :: 真で縁取りを付ける
    # <tt>:edge_width</tt> :: 縁取りの太さ（既定 2）
    # <tt>:edge_color</tt> :: 縁取りの色（既定は黒）
    # <tt>:shadow</tt> :: 真で影を付ける
    # <tt>:shadow_x</tt>, <tt>:shadow_y</tt> :: 影のずれ（既定は 2, 2）
    # <tt>:shadow_color</tt> :: 影の色（既定は黒）
    #
    # 改行は無視されます。拡大縮小・回転の指定は無視されます。
    def self.draw_font_ex(x, y, string, font, option = {})
      _ensure_initialized
      raise TypeError, "string must be a String" unless string.is_a?(String)
      _check_font!(font)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      flat = DXRuby._to_utf8(string).gsub(/\r?\n/, "")
      z = (option[:z] || 0).to_f
      color = DXRuby._color_to_uint(option[:color] || [255, 255, 255])
      edge_width = (option[:edge_width] || (option[:edge] ? 2 : 0)).to_i
      edge_color = DXRuby._color_to_uint(option[:edge_color] || 0xFF000000)
      shadow_flag = option[:shadow] ? 1 : 0
      shadow_x = (option[:shadow_x] || 2).to_i
      shadow_y = (option[:shadow_y] || 2).to_i
      shadow_color = DXRuby._color_to_uint(option[:shadow_color] || 0xFF000000)
      _retain(font)
      DXRubyGL.draw_font_ex(x, y, font.ptr, flat, color,
        edge_width, edge_color, shadow_flag, shadow_x, shadow_y, shadow_color, z)
      nil
    end

    # マップチップを並べてマップを描きます。
    #
    #   map = [[0, 1, 0],
    #          [1, 0, 1]]
    #   Window.draw_tile(0, 0, map, [grass, wall], scroll_x, scroll_y, 20, 15)
    #
    # base_x, base_y :: 描き始める画面上の位置（+nil+ は 0）
    # map :: +image_array+ の番号を並べた 2 次元配列。+nil+ の所には描きません
    # image_array::
    #   マップチップの Image の配列（入れ子の配列は平らにして番号を振ります）。
    #   すべて同じ大きさにしてください。RenderTarget は指定できません
    # start_x, start_y::
    #   マップ内の描画開始位置（ピクセル。+nil+ は 0）。この値を変えて
    #   スクロールさせます
    # size_x, size_y :: 描くチップの数（横、縦）。+nil+ にすると画面の大きさから決めます
    # z :: 描画順
    #
    # 描く範囲がマップからはみ出した部分は、マップの反対側につながります（ループ）。
    # ピクセル単位でスクロールすると、上下左右に最大 1 枚分はみ出して描かれます。
    def self.draw_tile(base_x, base_y, map, image_array, start_x, start_y, size_x, size_y, z = 0)
      _ensure_initialized
      base_x = 0 if base_x.nil?
      base_y = 0 if base_y.nil?
      start_x = 0 if start_x.nil?
      start_y = 0 if start_y.nil?
      # image_arrayの入れ子をflatten (doc: flatten的な処理)
      flat_images = image_array.flatten
      flat_images.each do |img|
        next if img.nil?
        # The native tile path takes Image* only (RenderTarget#draw_tile parity):
        # a RenderTarget here would be reinterpreted as an Image.
        raise TypeError, "image_array must contain Image" if img.is_a?(DXRuby::RenderTarget)
        _check_image!(img)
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
      # tile size from first image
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
      DXRubyGL.draw_tile(base_x.to_i, base_y.to_i, size_x.to_i, size_y.to_i,
        start_x.to_i, start_y.to_i,
        mapdata_ptrs, flat_images.length, map_arr, map_w.to_i, map_h.to_i, z.to_f)
      nil
    end

    # 画像を、指定した 4 点に合わせて変形して描きます。4 点は画像の左上・右上・右下・左下に
    # 対応し、左上から右回りの順に指定します。
    #
    # +option+ のキー:
    #
    # <tt>:dividex</tt>, <tt>:dividey</tt>::
    #   横・縦の分割数（既定 1）。大きく変形させるときは
    #   増やすと見た目がなめらかになります
    # <tt>:alpha</tt>, <tt>:blend</tt>, <tt>:z</tt> :: 共通の描画オプション
    #
    # <tt>:color</tt> は無視されます。
    def self.draw_morph(x1, y1, x2, y2, x3, y3, x4, y4, image, option = {})
      _ensure_initialized
      _check_image!(image)
      option = {} if option.nil?
      raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
      z = (option[:z] || 0).to_f
      dividex = (option[:dividex] || option[:divide_x] || 1).to_i
      dividey = (option[:dividey] || option[:divide_y] || 1).to_i
      alpha = (option[:alpha].nil? ? 255 : option[:alpha]).to_i
      blend = _blend_to_int(option[:blend])
      _retain(image)
      # RenderTarget source needs its own native path (RenderTarget#draw_morph parity).
      morph = image.is_a?(DXRuby::RenderTarget) ? :window_draw_morph_rt : :draw_morph
      DXRubyGL.public_send(morph, x1.to_f, y1.to_f, x2.to_f, y2.to_f,
        x3.to_f, y3.to_f, x4.to_f, y4.to_f,
        image.ptr, dividex, dividey, alpha, blend, z)
      nil
    end

    # RenderTarget を画面に描きます（dxruby_gl の拡張）。<tt>Window.draw(x, y, rt, z)</tt> と
    # 同じ結果です。引数の順序が異なる点に注意してください。
    def self.draw_render_target(rt, x, y, z = 0.0)
      _ensure_initialized
      raise TypeError, "rt must be a RenderTarget" unless rt.is_a?(DXRuby::RenderTarget)
      raise DXRuby::DXRubyError, "disposed RenderTarget" if rt.disposed?
      _retain(rt)
      DXRubyGL.window_draw_rendertarget(rt.ptr, x, y, z.to_f)
      nil
    end

    # --- camelCase aliases (doc: camelCaseはsnakeCaseのエイリアス) ---
    class << self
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
      alias getLoad get_load
      alias getScreenShot get_screen_shot
      alias openFilename open_filename
      alias saveFilename save_filename
      alias folderDialog folder_dialog
      alias getScreenModes get_screen_modes
      alias getCurrentModes get_current_modes
      alias getCurrentMode get_current_modes
      alias get_current_mode get_current_modes
      alias runningTime running_time
      alias realFps real_fps
      alias minFilter min_filter
      alias magFilter mag_filter
      alias minFilter= min_filter=
      alias magFilter= mag_filter=
    end

    # fps=? camelCaseは存在しないが、参考までにfps/real_fpsのエイリアスは作らない
  end
end
