#--
# constants.rb - DXRubyGL constant definitions
# (DIK key codes, mouse/pad buttons, cursor IDs, wave types, blend modes, image formats, colors)
# Pure Ruby; no native library required.
#++

# 定数の一覧です（キーコード、マウス・パッドのボタン、色、ブレンド、画像形式など）。
#
# ここにある定数は、DXRuby モジュールの下（<tt>DXRuby::K_ESCAPE</tt>）と、
# <tt>require 'dxruby'</tt> した場合はトップレベル（+K_ESCAPE+）からも同じ名前で
# 参照できます。通常は DXRubyGL を付けずに使ってください。
#
# このモジュールはネイティブライブラリの呼び出し口も兼ねていますが、そちらは
# 内部用で、このリファレンスには載せていません。
#
# == 定数の区分
#
# キーコード（<tt>K_*</tt>）::
#   Input.key_down? などに渡すキーコードです（DirectInput の DIK_* と同じ値）。
#   日本語キーボード固有のキーやメディアキーなど、一部は定数だけがあり反応しません
#   （各定数の説明に記載しています）。
# マウスボタン（<tt>M_*</tt>）::
#   Input.mouse_down? などに渡すボタン番号です。
# パッドボタン（<tt>P_*</tt>）::
#   Input.pad_down? などに渡すボタン番号です。P_LEFT〜P_DOWN は左スティック、
#   P_D_* は十字キー（POV）、P_R_* は右スティックの各方向をボタンとして扱うものです。
#   P_L_* は P_LEFT などの別名です。
# マウスカーソル（<tt>IDC_*</tt>）::
#   Input.set_cursor に渡すカーソルの種類です（Windows の IDC_* と同じ値）。
# 波形の種類（<tt>WAVE_*</tt>）::
#   SoundEffect.new と SoundEffect#add に渡す波形です。
# 音声データの種類（<tt>TYPE_*</tt>）::
#   Sound.load_from_memory に渡すデータの種類です。
# ブレンド（<tt>BLEND_*</tt>）::
#   描画オプション <tt>:blend</tt> に渡せる値です。シンボル（<tt>:alpha</tt>, <tt>:none</tt>,
#   <tt>:add</tt>, <tt>:add2</tt>, <tt>:sub</tt>, <tt>:sub2</tt>）でも指定できます。
# 画像ファイルの形式（<tt>FORMAT_*</tt>）::
#   Image#save と Window.get_screen_shot に渡す保存形式です。
# 色（<tt>C_*</tt>）::
#   <tt>[A, R, G, B]</tt> の配列で表した色です（オリジナルと同じく配列で、整数では
#   ありません）。色を受け取る引数にはそのまま渡せます。
# テクスチャフィルタ（<tt>TEXF_*</tt>）::
#   Window.min_filter= / Window.mag_filter= と RenderTarget の同名メソッドに渡す、
#   拡大・縮小時の補間方法です（Direct3D の D3DTEXF_* と同じ値）。
module DXRubyGL
  # :section: キーコード

  # Esc キー
  K_ESCAPE     = 0x01
  # 1 キー
  K_1          = 0x02
  # 2 キー
  K_2          = 0x03
  # 3 キー
  K_3          = 0x04
  # 4 キー
  K_4          = 0x05
  # 5 キー
  K_5          = 0x06
  # 6 キー
  K_6          = 0x07
  # 7 キー
  K_7          = 0x08
  # 8 キー
  K_8          = 0x09
  # 9 キー
  K_9          = 0x0A
  # 0 キー
  K_0          = 0x0B
  # <tt>-</tt> キー（メインキー側）
  K_MINUS      = 0x0C
  # <tt>=</tt> キー（日本語 109 キーボードには無いキー）
  K_EQUALS     = 0x0D
  # Backspace キー
  K_BACK       = 0x0E
  # Tab キー
  K_TAB        = 0x0F
  # Q キー
  K_Q          = 0x10
  # W キー
  K_W          = 0x11
  # E キー
  K_E          = 0x12
  # R キー
  K_R          = 0x13
  # T キー
  K_T          = 0x14
  # Y キー
  K_Y          = 0x15
  # U キー
  K_U          = 0x16
  # I キー
  K_I          = 0x17
  # O キー
  K_O          = 0x18
  # P キー
  K_P          = 0x19
  # <tt>[</tt> キー
  K_LBRACKET   = 0x1A
  # <tt>]</tt> キー
  K_RBRACKET   = 0x1B
  # Enter キー
  K_RETURN     = 0x1C
  # 左Ctrl キー
  K_LCONTROL   = 0x1D
  # A キー
  K_A          = 0x1E
  # S キー
  K_S          = 0x1F
  # D キー
  K_D          = 0x20
  # F キー
  K_F          = 0x21
  # G キー
  K_G          = 0x22
  # H キー
  K_H          = 0x23
  # J キー
  K_J          = 0x24
  # K キー
  K_K          = 0x25
  # L キー
  K_L          = 0x26
  # <tt>;</tt> キー
  K_SEMICOLON  = 0x27
  # <tt>'</tt> キー（日本語 109 キーボードには無いキー）
  K_APOSTROPHE = 0x28
  # <tt>`</tt> キー（日本語 109 キーボードには無いキー）
  K_GRAVE      = 0x29
  # 左Shift キー
  K_LSHIFT     = 0x2A
  # <tt>\</tt> キー
  K_BACKSLASH  = 0x2B
  # Z キー
  K_Z          = 0x2C
  # X キー
  K_X          = 0x2D
  # C キー
  K_C          = 0x2E
  # V キー
  K_V          = 0x2F
  # B キー
  K_B          = 0x30
  # N キー
  K_N          = 0x31
  # M キー
  K_M          = 0x32
  # <tt>,</tt> キー
  K_COMMA      = 0x33
  # <tt>.</tt> キー
  K_PERIOD     = 0x34
  # <tt>/</tt> キー（メインキー側）
  K_SLASH      = 0x35
  # 右Shift キー
  K_RSHIFT     = 0x36
  # <tt>*</tt> キー（テンキー側）
  K_MULTIPLY   = 0x37
  # 左Alt キー
  K_LMENU      = 0x38
  # Space キー
  K_SPACE      = 0x39
  # CapsLock キー
  K_CAPITAL    = 0x3A
  # F1 キー
  K_F1         = 0x3B
  # F2 キー
  K_F2         = 0x3C
  # F3 キー
  K_F3         = 0x3D
  # F4 キー
  K_F4         = 0x3E
  # F5 キー
  K_F5         = 0x3F
  # F6 キー
  K_F6         = 0x40
  # F7 キー
  K_F7         = 0x41
  # F8 キー
  K_F8         = 0x42
  # F9 キー
  K_F9         = 0x43
  # F10 キー
  K_F10        = 0x44
  # NumLock キー（テンキー側）
  K_NUMLOCK    = 0x45
  # ScrollLock キー
  K_SCROLL     = 0x46
  # 7 キー（テンキー側）
  K_NUMPAD7    = 0x47
  # 8 キー（テンキー側）
  K_NUMPAD8    = 0x48
  # 9 キー（テンキー側）
  K_NUMPAD9    = 0x49
  # <tt>-</tt> キー（テンキー側）
  K_SUBTRACT   = 0x4A
  # 4 キー（テンキー側）
  K_NUMPAD4    = 0x4B
  # 5 キー（テンキー側）
  K_NUMPAD5    = 0x4C
  # 6 キー（テンキー側）
  K_NUMPAD6    = 0x4D
  # <tt>+</tt> キー（テンキー側）
  K_ADD        = 0x4E
  # 1 キー（テンキー側）
  K_NUMPAD1    = 0x4F
  # 2 キー（テンキー側）
  K_NUMPAD2    = 0x50
  # 3 キー（テンキー側）
  K_NUMPAD3    = 0x51
  # 0 キー（テンキー側）
  K_NUMPAD0    = 0x52
  # <tt>.</tt> キー（テンキー側）
  K_DECIMAL    = 0x53
  # OEM 102 キー。dxruby_gl では反応しません
  K_OEM_102    = 0x56
  # F11 キー
  K_F11        = 0x57
  # F12 キー
  K_F12        = 0x58
  # F13 キー（日本語 109 キーボードには無いキー）
  K_F13        = 0x64
  # F14 キー（日本語 109 キーボードには無いキー）
  K_F14        = 0x65
  # F15 キー（日本語 109 キーボードには無いキー）
  K_F15        = 0x66
  # カタカナひらがな キー。dxruby_gl では反応しません
  K_KANA       = 0x70
  # ブラジル配列（ABNT）の <tt>/</tt> キー。dxruby_gl では反応しません
  K_ABNT_C1    = 0x73
  # <tt>変換</tt> キー。dxruby_gl では反応しません
  K_CONVERT    = 0x79
  # 無変換 キー。dxruby_gl では反応しません
  K_NOCONVERT  = 0x7B
  # <tt>￥</tt> キー。dxruby_gl では反応しません
  K_YEN        = 0x7D
  # ブラジル配列（ABNT）のテンキー <tt>.</tt> キー。dxruby_gl では反応しません
  K_ABNT_C2    = 0x7E
  # =` `*3 キー（日本語 109 キーボードには無いキー）
  K_NUMPADEQUALS = 0x8D
  # <tt>^</tt> キー（日本語キーボード。メディアキー「前のトラック」と同じコード）。dxruby_gl では反応しません
  K_PREVTRACK  = 0x90
  # <tt>@</tt> キー。dxruby_gl では反応しません
  K_AT         = 0x91
  # <tt>:</tt> キー。dxruby_gl では反応しません
  K_COLON      = 0x92
  # <tt>_</tt> キー（日本語 109 キーボードには無いキー）。dxruby_gl では反応しません
  K_UNDERLINE  = 0x93
  # 半角/全角 キー。dxruby_gl では反応しません
  K_KANJI      = 0x94
  # Stop キー（NEC PC-98 配列）。dxruby_gl では反応しません
  K_STOP       = 0x95
  # AX キー（AX 配列）。dxruby_gl では反応しません
  K_AX         = 0x96
  # 無刻印キー（J3100 配列）。dxruby_gl では反応しません
  K_UNLABELED  = 0x97
  # メディアキー（次のトラック）。dxruby_gl では反応しません
  K_NEXTTRACK  = 0x99
  # Enter キー（テンキー側）
  K_NUMPADENTER = 0x9C
  # 右Ctrl キー
  K_RCONTROL   = 0x9D
  # メディアキー（ミュート）。dxruby_gl では反応しません
  K_MUTE       = 0xA0
  # 電卓キー。dxruby_gl では反応しません
  K_CALCULATOR = 0xA1
  # メディアキー（再生／一時停止）。dxruby_gl では反応しません
  K_PLAYPAUSE  = 0xA2
  # メディアキー（停止）。dxruby_gl では反応しません
  K_MEDIASTOP  = 0xA4
  # メディアキー（音量を下げる）。dxruby_gl では反応しません
  K_VOLUMEDOWN = 0xAE
  # メディアキー（音量を上げる）。dxruby_gl では反応しません
  K_VOLUMEUP   = 0xB0
  # Web ホームキー。dxruby_gl では反応しません
  K_WEBHOME    = 0xB2
  # ,` `*3 キー（日本語 109 キーボードには無いキー）。dxruby_gl では反応しません
  K_NUMPADCOMMA = 0xB3
  # <tt>/</tt> キー（テンキー側）
  K_DIVIDE     = 0xB5
  # SysRq キー。dxruby_gl では反応しません
  K_SYSRQ      = 0xB7
  # 右Alt キー
  K_RMENU      = 0xB8
  # PauseBreak キー
  K_PAUSE      = 0xC5
  # Home キー
  K_HOME       = 0xC7
  # <tt>↑</tt> キー
  K_UP         = 0xC8
  # PageUp キー
  K_PRIOR      = 0xC9
  # <tt>←</tt> キー
  K_LEFT       = 0xCB
  # <tt>→</tt> キー
  K_RIGHT      = 0xCD
  # End キー
  K_END        = 0xCF
  # <tt>↓</tt> キー
  K_DOWN       = 0xD0
  # PageDown キー
  K_NEXT       = 0xD1
  # Insert キー
  K_INSERT     = 0xD2
  # Delete キー
  K_DELETE     = 0xD3
  # 左Windows キー
  K_LWIN       = 0xDB
  # 右Windows キー
  K_RWIN       = 0xDC
  # アプリケーション キー
  K_APPS       = 0xDD
  # 電源キー。dxruby_gl では反応しません
  K_POWER      = 0xDE
  # スリープキー。dxruby_gl では反応しません
  K_SLEEP      = 0xDF
  # ウェイクキー。dxruby_gl では反応しません
  K_WAKE       = 0xE3
  # Web 検索キー。dxruby_gl では反応しません
  K_WEBSEARCH  = 0xE5
  # Web お気に入りキー。dxruby_gl では反応しません
  K_WEBFAVORITES = 0xE6
  # Web 更新キー。dxruby_gl では反応しません
  K_WEBREFRESH = 0xE7
  # Web 中止キー。dxruby_gl では反応しません
  K_WEBSTOP    = 0xE8
  # Web 進むキー。dxruby_gl では反応しません
  K_WEBFORWARD = 0xE9
  # Web 戻るキー。dxruby_gl では反応しません
  K_WEBBACK    = 0xEA
  # マイコンピュータキー。dxruby_gl では反応しません
  K_MYCOMPUTER = 0xEB
  # メールキー。dxruby_gl では反応しません
  K_MAIL       = 0xEC
  # メディア選択キー。dxruby_gl では反応しません
  K_MEDIASELECT = 0xED

  # --- 別名（オリジナル互換） ---

  # Backspace キー
  K_BACKSPACE  = 0x0E
  # <tt>*</tt> キー（テンキー側）
  K_NUMPADSTAR = 0x37
  # 左Alt キー
  K_LALT       = 0x38
  # CapsLock キー
  K_CAPSLOCK   = 0x3A
  # <tt>-</tt> キー（テンキー側）
  K_NUMPADMINUS = 0x4A
  # <tt>+</tt> キー（テンキー側）
  K_NUMPADPLUS = 0x4E
  # <tt>.</tt> キー（テンキー側）
  K_NUMPADPERIOD = 0x53
  # <tt>/</tt> キー（テンキー側）
  K_NUMPADSLASH = 0xB5
  # 右Alt キー
  K_RALT       = 0xB8
  # <tt>↑</tt> キー
  K_UPARROW    = 0xC8
  # PageUp キー
  K_PGUP       = 0xC9
  # <tt>←</tt> キー
  K_LEFTARROW  = 0xCB
  # <tt>→</tt> キー
  K_RIGHTARROW = 0xCD
  # <tt>↓</tt> キー
  K_DOWNARROW  = 0xD0
  # PageDown キー
  K_PGDN       = 0xD1
  # <tt>^</tt> キー（日本語キーボード）。dxruby_gl では反応しません
  K_CIRCUMFLEX = 0x90

  # :section: マウスボタン

  # 左ボタン
  M_LBUTTON = 0
  # 右ボタン
  M_RBUTTON = 1
  # 中ボタン（ホイール）
  M_MBUTTON = 2

  # :section: パッドボタン

  # 左スティックの左（既定でカーソルキーの左に対応）
  P_LEFT     = 0
  # 左スティックの右（既定でカーソルキーの右に対応）
  P_RIGHT    = 1
  # 左スティックの上（既定でカーソルキーの上に対応）
  P_UP       = 2
  # 左スティックの下（既定でカーソルキーの下に対応）
  P_DOWN     = 3
  # ボタン 0（既定で Z キーに対応）
  P_BUTTON0  = 4
  # ボタン 1（既定で X キーに対応）
  P_BUTTON1  = 5
  # ボタン 2（既定で C キーに対応）
  P_BUTTON2  = 6
  # ボタン 3
  P_BUTTON3  = 7
  # ボタン 4
  P_BUTTON4  = 8
  # ボタン 5
  P_BUTTON5  = 9
  # ボタン 6
  P_BUTTON6  = 10
  # ボタン 7
  P_BUTTON7  = 11
  # ボタン 8
  P_BUTTON8  = 12
  # ボタン 9
  P_BUTTON9  = 13
  # ボタン 10
  P_BUTTON10 = 14
  # ボタン 11
  P_BUTTON11 = 15
  # ボタン 12
  P_BUTTON12 = 16
  # ボタン 13
  P_BUTTON13 = 17
  # ボタン 14
  P_BUTTON14 = 18
  # ボタン 15
  P_BUTTON15 = 19
  # 十字キー（POV）の左
  P_D_LEFT   = 20
  # 十字キー（POV）の右
  P_D_RIGHT  = 21
  # 十字キー（POV）の上
  P_D_UP     = 22
  # 十字キー（POV）の下
  P_D_DOWN   = 23
  # 右スティックの左
  P_R_LEFT   = 24
  # 右スティックの右
  P_R_RIGHT  = 25
  # 右スティックの上
  P_R_UP     = 26
  # 右スティックの下
  P_R_DOWN   = 27

  # --- 左スティックの別名（P_LEFT などと同じ値） ---

  # P_LEFT と同じ
  P_L_LEFT   = 0
  # P_RIGHT と同じ
  P_L_RIGHT  = 1
  # P_UP と同じ
  P_L_UP     = 2
  # P_DOWN と同じ
  P_L_DOWN   = 3

  # :section: マウスカーソル

  # 矢印（標準）
  IDC_ARROW       = 32512
  # I ビーム（文字入力）
  IDC_IBEAM       = 32513
  # dxruby_gl では矢印になります（オリジナルでは砂時計）
  IDC_WAIT        = 32514
  # 十字
  IDC_CROSS       = 32515
  # dxruby_gl では矢印になります（オリジナルでは上向き矢印）
  IDC_UPARROW     = 32516
  # dxruby_gl では矢印になります（オリジナルではサイズ変更）
  IDC_SIZE        = 32640
  # dxruby_gl では矢印になります（オリジナルではアイコン）
  IDC_ICON        = 32641
  # dxruby_gl では矢印になります（オリジナルでは斜めのサイズ変更）
  IDC_SIZENWSE    = 32642
  # dxruby_gl では矢印になります（オリジナルでは斜めのサイズ変更）
  IDC_SIZENESW    = 32643
  # 左右のサイズ変更
  IDC_SIZEWE      = 32644
  # 上下のサイズ変更
  IDC_SIZENS      = 32645
  # dxruby_gl では矢印になります（オリジナルでは移動）
  IDC_SIZEALL     = 32646
  # dxruby_gl では矢印になります（オリジナルでは禁止）
  IDC_NO          = 32648
  # 指さし
  IDC_HAND        = 32649
  # dxruby_gl では矢印になります（オリジナルでは矢印と砂時計）
  IDC_APPSTARTING = 32650
  # dxruby_gl では矢印になります（オリジナルでは矢印と疑問符）
  IDC_HELP        = 32651

  # :section: 波形の種類

  # 矩形波
  WAVE_RECT = 0
  # サイン波
  WAVE_SIN = 1
  # ノコギリ波
  WAVE_SAW = 2
  # 三角波
  WAVE_TRI = 3

  # :section: 音声データの種類

  # MIDI（SMF）
  TYPE_MIDI = 0
  # WAV など miniaudio が読める音声データ
  TYPE_WAV = 1

  # :section: ブレンド

  # 通常のアルファ合成（<tt>:alpha</tt>）
  BLEND_DEFAULT = 0
  # 合成せず上書き（<tt>:none</tt>）
  BLEND_NONE    = 1
  # 加算合成。描画元のアルファを掛けて足す（<tt>:add</tt>）
  BLEND_ADD     = 4
  # 加算合成。アルファを掛けずにそのまま足す（<tt>:add2</tt>）
  BLEND_ADD2    = 5
  # 減算合成。描画元の色が明るいほど描画先を暗くする（<tt>:sub</tt>）
  BLEND_SUB     = 6
  # 減算合成。色は BLEND_SUB と同じで、描画先のアルファを変えない（<tt>:sub2</tt>）
  BLEND_SUB2    = 7

  # :section: 画像ファイルの形式

  # JPEG
  FORMAT_JPEG = 0
  # JPEG（FORMAT_JPEG と同じ）
  FORMAT_JPG  = 0
  # PNG
  FORMAT_PNG  = 1
  # BMP
  FORMAT_BMP  = 2
  # DDS（未対応のため PNG で保存します）
  FORMAT_DDS  = 3

  # :section: 色

  # 黒
  C_BLACK   = [255, 0, 0, 0]
  # 赤
  C_RED     = [255, 255, 0, 0]
  # 緑
  C_GREEN   = [255, 0, 255, 0]
  # 青
  C_BLUE    = [255, 0, 0, 255]
  # 黄
  C_YELLOW  = [255, 255, 255, 0]
  # シアン
  C_CYAN    = [255, 0, 255, 255]
  # マゼンタ
  C_MAGENTA = [255, 255, 0, 255]
  # 白
  C_WHITE   = [255, 255, 255, 255]
  # 透明な黒（アルファ 0）。Image.new の既定の色
  C_DEFAULT = [0, 0, 0, 0]

  # :section: テクスチャフィルタ

  # 補間なし（最近傍）。ドットがくっきり出ます。既定値
  TEXF_POINT  = 1
  # 線形補間。なめらかに拡大・縮小します
  TEXF_LINEAR = 2
  # オリジナルのガウシアン補間に当たる値。線形補間として扱います
  TEXF_GAUSSIANQUAD = 7
end
