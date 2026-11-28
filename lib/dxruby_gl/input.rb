#--
# input.rb - DXRuby::Input (Input API互換)
#++

module DXRuby
  # キーボード・マウス・ゲームパッドの入力を調べるモジュールです。
  #
  #   Window.loop do
  #     x += Input.x                                  # カーソルキーまたはパッドの左右（-1, 0, 1）
  #     shoot if Input.key_push?(K_Z)                 # 押した瞬間だけ
  #     dash  if Input.key_down?(K_LSHIFT)            # 押している間ずっと
  #     click(Input.mouse_x, Input.mouse_y) if Input.mouse_push?(M_LBUTTON)
  #   end
  #
  # 入力の状態は Window.loop が毎フレーム更新します。Window.loop を使わずに自分で
  # ループを組む場合は、毎フレーム Input.update を呼んでください。
  #
  # == 3 種類の問い合わせ
  #
  # <tt>*_down?</tt> :: 押されている間ずっと真
  # <tt>*_push?</tt>::
  #   押された最初のフレームだけ真（オートリピートを設定した場合は
  #   その間隔でも真）
  # <tt>*_release?</tt> :: 離されたフレームだけ真
  #
  # == キーとパッドの割り当て
  #
  # パッドのボタンとキーは対応づけられていて、どちらを押しても両方が押された扱いに
  # なります。既定では 0 番のパッドだけ、左スティック（P_LEFT など）とカーソルキー、
  # P_BUTTON0 と Z、P_BUTTON1 と X、P_BUTTON2 と C が対応しています。
  # Input.set_config で変更できます。
  #
  # キーコードは <tt>K_*</tt>、マウスボタンは <tt>M_*</tt>、パッドボタンは <tt>P_*</tt> の定数
  # （DXRubyGL を参照）で指定します。パッドは 2 個まで（番号 0, 1）扱えます。
  #
  # オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] の
  # 「1. Input」を参照してください。
  module Input
    # 扱えるパッドの数
    PADMAX = 2
    # パッドボタン番号の上限（<tt>P_*</tt> は 0 以上この値未満）
    PADBUTTON_MAX = 28
    # キーコードの上限（<tt>K_*</tt> は 0 以上この値未満）
    KEY_MAX = 256

    def self._check_key!(key) # :nodoc:
      unless key.is_a?(Integer) && key >= 0 && key < KEY_MAX
        raise DXRuby::DXRubyError, "invalid value - Input key (#{key.inspect})"
      end
    end

    def self._check_pad_number!(n) # :nodoc:
      unless n.is_a?(Integer) && n >= 0 && n < PADMAX
        raise DXRuby::DXRubyError, "invalid value - Input pad_number (#{n.inspect})"
      end
    end

    def self._check_pad_button!(b) # :nodoc:
      unless b.is_a?(Integer) && b >= 0 && b < PADBUTTON_MAX
        raise DXRuby::DXRubyError, "invalid value - Input pad_code (#{b.inspect})"
      end
    end

    def self._check_mouse!(button) # :nodoc:
      unless button.is_a?(Integer) && button >= 0 && button <= 2
        raise DXRuby::DXRubyError, "invalid value - Input mouse button (#{button.inspect})"
      end
    end

    # キー（または対応づけられたパッドのボタン）が押されていれば +true+ を返します。
    #
    # key :: キーコード（<tt>K_*</tt>）。範囲外の値は DXRubyError
    def self.key_down?(key)
      _check_key!(key)
      DXRubyGL.key_press(key) != 0
    end

    # キーが押された最初のフレームだけ +true+ を返します。Input.set_repeat /
    # Input.set_key_repeat でオートリピートを設定すると、押し続けている間も
    # その間隔で +true+ になります。
    def self.key_push?(key)
      _check_key!(key)
      DXRubyGL.key_push(key) != 0
    end

    # キーが離されたフレームだけ +true+ を返します。
    def self.key_release?(key)
      _check_key!(key)
      DXRubyGL.key_release_raw(key) != 0
    end

    # Input.key_down? と同じです（dxruby_gl の拡張）。
    def self.key_press?(key)
      key_down?(key)
    end

    # Input.key_release? と同じです（dxruby_gl の拡張）。
    def self.key_up?(key)
      key_release?(key)
    end

    # Input.key_push? と同じです。
    def self.keyPush?(key); key_push?(key); end
    # Input.key_down? と同じです。
    def self.keyDown?(key); key_down?(key); end
    # Input.key_release? と同じです。
    def self.keyRelease?(key); key_release?(key); end
    # Input.key_down? と同じです。
    def self.keyPress?(key); key_press?(key); end
    # Input.key_release? と同じです。
    def self.keyUp?(key); key_up?(key); end

    # キーを押し続けているフレーム数のカウンタを返します（オートリピートの判定に
    # 使っている値です。dxruby_gl の拡張）。
    def self.key_count(key)
      _check_key!(key)
      DXRubyGL.key_count(key)
    end

    # すべてのキーとパッドボタンのオートリピートを設定します。
    #
    # wait :: 押してからリピートが始まるまでのフレーム数
    # interval :: リピートの間隔（フレーム数）。0 でリピートなし（既定）
    #
    # Input.key_push? / Input.pad_push? の結果に影響します。
    def self.set_repeat(wait, interval)
      DXRubyGL.set_repeat_all(wait.to_i, interval.to_i)
      self
    end

    # キーを 1 つ指定してオートリピートを設定します。引数は Input.set_repeat と同じです。
    def self.set_key_repeat(key, wait, interval)
      _check_key!(key)
      if wait.to_i < 0 || interval.to_i < 0
        raise DXRuby::DXRubyError, "invalid value - Input_setKeyRepeat"
      end
      DXRubyGL.set_key_repeat_raw(key, wait.to_i, interval.to_i)
      self
    end

    # パッドのボタンを 1 つ指定してオートリピートを設定します。
    #
    # pad_code :: ボタン番号（<tt>P_*</tt>）
    # pad_number :: パッドの番号（0 または 1）
    def self.set_pad_repeat(pad_code, wait, interval, pad_number = 0)
      _check_pad_button!(pad_code)
      _check_pad_number!(pad_number)
      if wait.to_i < 0 || interval.to_i < 0
        raise DXRuby::DXRubyError, "invalid value - Input_setPadRepeat"
      end
      DXRubyGL.set_pad_repeat_raw(pad_code, wait.to_i, interval.to_i, pad_number)
      self
    end

    # パッドのボタンとキーの対応を設定します。
    #
    #   Input.set_config(P_BUTTON0, K_SPACE)   # ボタン 0 とスペースキーを対応させる
    #   Input.set_config(P_BUTTON0, nil)       # ボタン 0 の対応を解除する
    #   Input.set_config(nil, K_Z)             # Z キーの対応を解除する
    #
    # pad_code :: ボタン番号（<tt>P_*</tt>）。+nil+ でキー側の対応を解除
    # key_code :: キーコード（<tt>K_*</tt>）。+nil+ でボタン側の対応を解除
    # pad_number :: パッドの番号（0 または 1）
    def self.set_config(pad_code, key_code, pad_number = 0)
      _check_pad_number!(pad_number)
      # nil clears mapping (dxruby: nil => -1)
      pad = pad_code.nil? ? -1 : pad_code.to_i
      key = key_code.nil? ? -1 : key_code.to_i
      unless pad == -1 || (pad >= 0 && pad < PADBUTTON_MAX)
        raise DXRuby::DXRubyError, "invalid value - Input_setconfig"
      end
      unless key == -1 || (key >= 0 && key < KEY_MAX)
        raise DXRuby::DXRubyError, "invalid value - Input_setconfig"
      end
      DXRubyGL.set_config_raw(pad, key, pad_number)
      self
    end

    # マウスのボタンが押されていれば +true+ を返します。
    #
    # button :: M_LBUTTON, M_RBUTTON, M_MBUTTON のいずれか
    def self.mouse_down?(button)
      _check_mouse!(button)
      DXRubyGL.mouse_press(button) != 0
    end

    # マウスのボタンが押された最初のフレームだけ +true+ を返します。
    def self.mouse_push?(button)
      _check_mouse!(button)
      DXRubyGL.mouse_down(button) != 0
    end

    # マウスのボタンが離されたフレームだけ +true+ を返します。
    def self.mouse_release?(button)
      _check_mouse!(button)
      DXRubyGL.mouse_up(button) != 0
    end

    # Input.mouse_down? と同じです（dxruby_gl の拡張）。
    def self.mouse_press?(button)
      mouse_down?(button)
    end

    # Input.mouse_release? と同じです（dxruby_gl の拡張）。
    def self.mouse_up?(button)
      mouse_release?(button)
    end

    # マウスカーソルの X 座標（画面の左上が原点）を返します。
    def self.mouse_x
      DXRubyGL.mouse_pos_x
    end

    # マウスカーソルの Y 座標（画面の左上が原点）を返します。
    def self.mouse_y
      DXRubyGL.mouse_pos_y
    end

    # Input.mouse_x と同じです。
    def self.mouse_pos_x
      DXRubyGL.mouse_pos_x
    end

    # Input.mouse_y と同じです。
    def self.mouse_pos_y
      DXRubyGL.mouse_pos_y
    end

    # Input.mouse_x と同じです。
    def self.mousePosX
      DXRubyGL.mouse_pos_x
    end

    # Input.mouse_y と同じです。
    def self.mousePosY
      DXRubyGL.mouse_pos_y
    end

    # Input.mouse_x と同じです。
    def self.mouseX; mouse_x; end
    # Input.mouse_y と同じです。
    def self.mouseY; mouse_y; end

    # マウスカーソルを画面内の (x, y) に移動します。戻り値は +nil+ です。
    def self.set_mouse_pos(x, y)
      DXRubyGL.mouse_set_pos(x.to_i, y.to_i)
      nil
    end

    # Input.set_mouse_pos と同じです。
    def self.setMousePos(x, y)
      set_mouse_pos(x, y)
    end

    # マウスホイールの位置を返します。初期値は 0 で、ホイールを回すと増減します。
    def self.mouse_wheel_pos
      DXRubyGL.mouse_wheel_pos
    end

    # マウスホイールの位置を設定します（0 に戻すときなどに使います）。
    def self.mouse_wheel_pos=(pos)
      DXRubyGL.mouse_set_wheel_pos(pos.to_i)
      pos
    end

    # Input.mouse_wheel_pos と同じです。
    def self.mouseWheelPos
      mouse_wheel_pos
    end

    # Input.mouse_wheel_pos= と同じです。
    def self.mouseWheelPos=(pos)
      self.mouse_wheel_pos = pos
    end

    # ウィンドウ上でマウスカーソルを表示するか（+true+）隠すか（+false+）を設定します。
    def self.mouse_enable=(val)
      DXRubyGL.mouse_set_enable(val ? 1 : 0)
      val
    end

    # Input.mouse_enable= と同じです。
    def self.mouseEnable=(val)
      self.mouse_enable = val
    end

    # マウスカーソルの形を変えます。<tt>IDC_*</tt> 定数で指定します。対応する形が無いもの
    # （IDC_WAIT など）は矢印になります。
    def self.set_cursor(cursor_type)
      DXRubyGL.input_set_cursor(cursor_type.to_i)
      cursor_type
    end

    # Pad - DXRuby compatible: (pad_code, pad_number=0)
    # NOTE: doc order is (button, pad_number). Keyboard mapping is handled
    # in C++ via set_config, so Ruby just forwards.
    def self._parse_pad_args(args) # :nodoc:
      if args.length == 1
        button = args[0]
        number = 0
      elsif args.length == 2
        button = args[0]
        number = args[1]
      else
        raise ArgumentError, "wrong number of arguments (given #{args.length}, expected 1..2)"
      end
      _check_pad_button!(button)
      _check_pad_number!(number)
      [button, number]
    end

    # :call-seq:
    #   pad_down?(pad_code, pad_number = 0) -> true or false
    #
    # パッドのボタン（または対応づけられたキー）が押されていれば +true+ を返します。
    #
    # pad_code :: ボタン番号（<tt>P_*</tt>）
    # pad_number :: パッドの番号（0 または 1）
    def self.pad_down?(*args)
      button, number = _parse_pad_args(args)
      DXRubyGL.pad_press(number, button) != 0
    end

    # :call-seq:
    #   pad_push?(pad_code, pad_number = 0) -> true or false
    #
    # パッドのボタンが押された最初のフレームだけ +true+ を返します。オートリピートは
    # Input.set_repeat / Input.set_pad_repeat で設定します。
    def self.pad_push?(*args)
      button, number = _parse_pad_args(args)
      DXRubyGL.pad_push(number, button) != 0
    end

    # :call-seq:
    #   pad_release?(pad_code, pad_number = 0) -> true or false
    #
    # パッドのボタンが離されたフレームだけ +true+ を返します。
    def self.pad_release?(*args)
      button, number = _parse_pad_args(args)
      DXRubyGL.pad_release_raw(number, button) != 0
    end

    # :call-seq:
    #   pad_press?(pad_code, pad_number = 0) -> true or false
    #
    # Input.pad_down? と同じです（dxruby_gl の拡張）。
    def self.pad_press?(*args)
      pad_down?(*args)
    end

    # :call-seq:
    #   pad_up?(pad_code, pad_number = 0) -> true or false
    #
    # Input.pad_release? と同じです（dxruby_gl の拡張）。
    def self.pad_up?(*args)
      pad_release?(*args)
    end

    # 左スティックの X 軸の値を -1000〜1000 の整数で返します（dxruby_gl の拡張。
    # 通常は Input.pad_lstick か Input.pad_lx を使ってください）。
    def self.pad_x(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_axis_x(pad_number)
    end

    # 左スティックの Y 軸の値を -1000〜1000 の整数で返します（dxruby_gl の拡張）。
    def self.pad_y(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_axis_y(pad_number)
    end

    # 左スティックの左右を -1（左）, 0, 1（右）で返します。
    def self.pad_lx(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_lx_raw(pad_number)
    end

    # 左スティックの上下を -1（上）, 0, 1（下）で返します。
    def self.pad_ly(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_ly_raw(pad_number)
    end

    # 右スティックの左右を -1, 0, 1 で返します。
    def self.pad_rx(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_rx_raw(pad_number)
    end

    # 右スティックの上下を -1, 0, 1 で返します。
    def self.pad_ry(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_ry_raw(pad_number)
    end

    # 十字キー（POV）の左右を -1, 0, 1 で返します。
    def self.pad_pov_x(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_pov_x_raw(pad_number)
    end

    # 十字キー（POV）の上下を -1, 0, 1 で返します。
    def self.pad_pov_y(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_pov_y_raw(pad_number)
    end

    # パッドの 6 軸の値を <tt>[x, y, z, rz, rx, ry]</tt> の配列で返します。各値は 0.0〜1.0 で、
    # 中立は 0.5 付近です。パッドに無い軸は 0.0 になります。
    def self.pad_axis(pad_number = 0)
      _check_pad_number!(pad_number)
      mem = FFI::MemoryPointer.new(:float, 6)
      DXRubyGL.pad_get_axis(pad_number, mem)
      6.times.map { |i| mem.get_float(i * 4) }
    end

    # 左スティックの位置を <tt>[x, y]</tt>（各 0.0〜1.0、中立は 0.5 付近）で返します。
    def self.pad_lstick(pad_number = 0)
      a = pad_axis(pad_number)
      [a[0], a[1]]
    end

    # 右スティックの位置を <tt>[z, rz]</tt>（各 0.0〜1.0、中立は 0.5 付近）で返します。
    def self.pad_rstick(pad_number = 0)
      a = pad_axis(pad_number)
      [a[2], a[3]]
    end

    # 十字キー（POV）の向きを角度の 100 倍（上が 0、右が 9000、下が 18000、左が 27000。
    # 斜めはその中間）で返します。押されていなければ -1 です。
    def self.pad_pov(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.pad_get_pov(pad_number)
    end

    # 接続されているパッドの数（0〜2）を返します。
    def self.pad_num
      DXRubyGL.pad_get_count
    end

    # Input.pad_num と同じです（dxruby_gl の拡張）。
    def self.pad_count
      pad_num
    end

    # 押されているキーのキーコードを配列で返します。キーボードそのものの状態で、
    # 対応づけられたパッドのボタンは含みません。
    def self.keys
      ary = []
      KEY_MAX.times do |k|
        ary << k if DXRubyGL.key_press_raw(k) != 0
      end
      ary
    end

    # 押されているパッドのボタン番号を配列で返します。パッドそのものの状態で、
    # 対応づけられたキーは含みません。
    def self.pads(pad_number = 0)
      _check_pad_number!(pad_number)
      ary = []
      PADBUTTON_MAX.times do |b|
        ary << b if DXRubyGL.pad_press_raw(pad_number, b) != 0
      end
      ary
    end

    # 入力の状態を更新します。Window.loop を使わずに自分でループを組む場合に、
    # 毎フレーム呼びます（Window.loop の中では呼ぶ必要はありません）。
    # ウィンドウの閉じるボタンが押されていたら +true+ を返します。FPS に合わせた
    # 待ちは行いません。
    def self.update
      DXRubyGL.input_update != 0
    end

    # 左右の入力を -1（左）, 0, 1（右）で返します。指定したパッドの左スティックと
    # 十字キー、および左スティックに対応づけられたキー（既定ではカーソルキー）を見ます。
    def self.x(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.input_x(pad_number)
    end

    # 上下の入力を -1（上）, 0, 1（下）で返します。Input.x と同様です。
    def self.y(pad_number = 0)
      _check_pad_number!(pad_number)
      DXRubyGL.input_y(pad_number)
    end

    # ウィンドウの閉じるボタンが押されていたら +true+ を返します。1 回の操作につき
    # 1 度だけ +true+ になります。<tt>Window.loop(true)</tt> と組み合わせて、終了の確認などに
    # 使います。
    #
    #   Window.loop(true) do
    #     break if Input.requested_close? && confirm_quit
    #   end
    def self.requested_close?
      return false unless DXRuby::Window.class_variable_defined?(:@@initialized) &&
        DXRuby::Window.class_variable_get(:@@initialized)
      if DXRubyGL.window_is_close_requested != 0
        DXRubyGL.window_clear_close_request
        true
      else
        false
      end
    end

    # Input.requested_close? と同じです。
    def self.requestedClose?
      requested_close?
    end

    # Input.mouse_push? と同じです。
    def self.mousePush?(button);   mouse_push?(button);   end
    # Input.mouse_down? と同じです。
    def self.mouseDown?(button);   mouse_down?(button);   end
    # Input.mouse_release? と同じです。
    def self.mouseRelease?(button); mouse_release?(button); end
    # Input.mouse_down? と同じです。
    def self.mousePress?(button);  mouse_press?(button);  end
    # Input.mouse_release? と同じです。
    def self.mouseUp?(button);     mouse_up?(button);     end

    # Input.pad_push? と同じです。
    def self.padPush?(*args);      pad_push?(*args);      end
    # Input.pad_down? と同じです。
    def self.padDown?(*args);      pad_down?(*args);      end
    # Input.pad_release? と同じです。
    def self.padRelease?(*args);   pad_release?(*args);   end
    # Input.pad_down? と同じです。
    def self.padPress?(*args);     pad_press?(*args);     end
    # Input.pad_release? と同じです。
    def self.padUp?(*args);        pad_up?(*args);        end
    # :call-seq:
    #   padCount -> Integer
    #   padCount(pad_number) -> Array
    #
    # 引数なしでは Input.pad_num、引数ありでは Input.pads と同じです（dxruby_gl の拡張）。
    def self.padCount(*args)
      args.empty? ? pad_count : pads(args[0])
    end

    # Input.set_repeat と同じです。
    def self.setRepeat(wait, interval)
      set_repeat(wait, interval)
    end

    # Input.set_key_repeat と同じです。
    def self.setKeyRepeat(key, wait, interval)
      set_key_repeat(key, wait, interval)
    end

    # Input.set_pad_repeat と同じです。
    def self.setPadRepeat(pad_code, wait, interval, pad_number = 0)
      set_pad_repeat(pad_code, wait, interval, pad_number)
    end

    # Input.set_config と同じです。
    def self.setConfig(pad_code, key_code, pad_number = 0)
      set_config(pad_code, key_code, pad_number)
    end
  end
end
