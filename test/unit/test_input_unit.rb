# test/unit/test_input_unit.rb - Input API 単体テスト（ウィンドウ不要）
#
# 実行方法:
#   ruby -Ilib test/unit/test_input_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - doc/Input.md 記載メソッド・camelCase別名の存在
#   - K_*/P_*/M_*/IDC_* 定数値（Windows SDK dinput.h 準拠）
#   - 引数バリデーション（範囲外で DXRubyError、個数違いで ArgumentError）
#   - 無入力時の既定状態（keys/pads 空、x/y=0、pad_axis 形状等）
#   - setter 系の self 返却・往復・クラッシュ無し
# ハードウェア入力を伴う押下・トリガー・リピートの状態遷移は
# test/native/test_input_trigger.cpp（ヘッドレスC++ハーネス）で検証する。
# 実機の押下確認は test/interactive/test_input_interactive.rb（対話テスト）で行う。
#
# 注意: DXRuby の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_INPUT_LOADED = true
rescue LoadError
  DXRUBY_INPUT_LOADED = false
end

class TestInputUnit < Minitest::Test
  # doc/Input.md 記載のメソッド
  DOC_METHODS = %w[
    x y
    key_down? key_push? key_release?
    pad_down? pad_push? pad_release?
    set_repeat set_key_repeat set_pad_repeat set_config
    mouse_x mouse_y mouse_pos_x mouse_pos_y set_mouse_pos
    mouse_down? mouse_push? mouse_release?
    mouse_wheel_pos mouse_wheel_pos= mouse_enable=
    keys pads requested_close? update pad_num
    pad_axis pad_lstick pad_rstick pad_pov
    pad_lx pad_ly pad_rx pad_ry pad_pov_x pad_pov_y
    set_cursor
  ].freeze

  # dxruby オリジナルの camelCase 別名
  CAMEL_METHODS = %w[
    keyDown? keyPush? keyRelease?
    padDown? padPush? padRelease?
    mouseDown? mousePush? mouseRelease?
    setRepeat setKeyRepeat setPadRepeat setConfig
    setMousePos mousePosX mousePosY mouseX mouseY
    mouseWheelPos mouseWheelPos= mouseEnable=
    requestedClose?
  ].freeze

  # 定数値（Windows SDK dinput.h の DIK_*、Windows IDC_* と同一）
  EXPECTED_CONSTS = {
    'K_ESCAPE' => 0x01, 'K_Z' => 0x2C, 'K_SPACE' => 0x39,
    'K_OEM_102' => 0x56, 'K_F11' => 0x57, 'K_F12' => 0x58,
    'K_F13' => 0x64, 'K_F14' => 0x65, 'K_F15' => 0x66,
    'K_KANA' => 0x70, 'K_CONVERT' => 0x79, 'K_NOCONVERT' => 0x7B,
    'K_YEN' => 0x7D, 'K_NUMPADEQUALS' => 0x8D, 'K_PREVTRACK' => 0x90,
    'K_AT' => 0x91, 'K_COLON' => 0x92, 'K_UNDERLINE' => 0x93,
    'K_KANJI' => 0x94, 'K_STOP' => 0x95, 'K_AX' => 0x96,
    'K_UNLABELED' => 0x97, 'K_NEXTTRACK' => 0x99,
    'K_NUMPADENTER' => 0x9C, 'K_RCONTROL' => 0x9D,
    'K_MUTE' => 0xA0, 'K_CALCULATOR' => 0xA1, 'K_PLAYPAUSE' => 0xA2,
    'K_MEDIASTOP' => 0xA4, 'K_VOLUMEDOWN' => 0xAE, 'K_VOLUMEUP' => 0xB0,
    'K_WEBHOME' => 0xB2, 'K_NUMPADCOMMA' => 0xB3, 'K_DIVIDE' => 0xB5,
    'K_SYSRQ' => 0xB7, 'K_RMENU' => 0xB8, 'K_PAUSE' => 0xC5,
    'K_HOME' => 0xC7, 'K_UP' => 0xC8, 'K_PRIOR' => 0xC9,
    'K_LEFT' => 0xCB, 'K_RIGHT' => 0xCD, 'K_END' => 0xCF,
    'K_DOWN' => 0xD0, 'K_NEXT' => 0xD1, 'K_INSERT' => 0xD2,
    'K_DELETE' => 0xD3, 'K_LWIN' => 0xDB, 'K_RWIN' => 0xDC,
    'K_APPS' => 0xDD, 'K_POWER' => 0xDE, 'K_SLEEP' => 0xDF,
    'K_WAKE' => 0xE3, 'K_WEBSEARCH' => 0xE5, 'K_WEBFAVORITES' => 0xE6,
    'K_WEBREFRESH' => 0xE7, 'K_WEBSTOP' => 0xE8, 'K_WEBFORWARD' => 0xE9,
    'K_WEBBACK' => 0xEA, 'K_MYCOMPUTER' => 0xEB, 'K_MAIL' => 0xEC,
    'K_MEDIASELECT' => 0xED,
    'K_BACKSPACE' => 0x0E, 'K_LALT' => 0x38, 'K_CAPSLOCK' => 0x3A,
    'K_PGUP' => 0xC9, 'K_PGDN' => 0xD1, 'K_CIRCUMFLEX' => 0x90,
    'M_LBUTTON' => 0, 'M_RBUTTON' => 1, 'M_MBUTTON' => 2,
    'P_LEFT' => 0, 'P_RIGHT' => 1, 'P_UP' => 2, 'P_DOWN' => 3,
    'P_BUTTON0' => 4, 'P_BUTTON3' => 7, 'P_BUTTON15' => 19,
    'P_D_LEFT' => 20, 'P_D_RIGHT' => 21, 'P_D_UP' => 22, 'P_D_DOWN' => 23,
    'P_R_LEFT' => 24, 'P_R_RIGHT' => 25, 'P_R_UP' => 26, 'P_R_DOWN' => 27,
    'P_L_LEFT' => 0, 'P_L_UP' => 2,
    'IDC_ARROW' => 32512, 'IDC_IBEAM' => 32513, 'IDC_WAIT' => 32514,
    'IDC_CROSS' => 32515, 'IDC_HAND' => 32649, 'IDC_HELP' => 32651,
  }.freeze

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_INPUT_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    # 変更する可能性のある Input 状態を保存
    @saved_wheel = Input.mouse_wheel_pos
  end

  def teardown
    return unless DXRUBY_INPUT_LOADED
    # dxruby 互換デフォルトに戻す
    Input.set_repeat(0, 0)
    Input.set_config(P_LEFT, K_LEFT, 0)
    Input.set_config(P_RIGHT, K_RIGHT, 0)
    Input.set_config(P_UP, K_UP, 0)
    Input.set_config(P_DOWN, K_DOWN, 0)
    Input.set_config(P_BUTTON0, K_Z, 0)
    Input.set_config(P_BUTTON1, K_X, 0)
    Input.set_config(P_BUTTON2, K_C, 0)
    Input.mouse_wheel_pos = @saved_wheel
    Input.mouse_enable = true
    Input.set_cursor(IDC_ARROW)
  end

  # ----------------------------------------------------------
  # メソッドの存在
  # ----------------------------------------------------------

  def test_doc_methods_exist
    DOC_METHODS.each do |m|
      assert_respond_to Input, m, "Input.#{m}"
    end
  end

  def test_camelcase_aliases_exist
    CAMEL_METHODS.each do |m|
      assert_respond_to Input, m, "Input.#{m}"
    end
  end

  # ----------------------------------------------------------
  # 定数値
  # ----------------------------------------------------------

  def test_constant_values_match_dinput
    EXPECTED_CONSTS.each do |name, val|
      assert Object.const_defined?(name), "const #{name} defined"
      assert_equal val, Object.const_get(name), "const #{name}"
    end
  end

  # ----------------------------------------------------------
  # 引数バリデーション
  # ----------------------------------------------------------

  def test_key_argument_validation
    assert_raises(DXRuby::DXRubyError) { Input.key_down?(-1) }
    assert_raises(DXRuby::DXRubyError) { Input.key_down?(256) }
    assert_raises(DXRuby::DXRubyError) { Input.key_push?(999) }
    assert_raises(DXRuby::DXRubyError) { Input.key_release?(256) }
    assert_raises(DXRuby::DXRubyError) { Input.set_key_repeat(256, 0, 0) }
    assert_raises(DXRuby::DXRubyError) { Input.set_key_repeat(K_A, -1, 0) }
  end

  def test_pad_argument_validation
    assert_raises(DXRuby::DXRubyError) { Input.pad_down?(28, 0) }
    assert_raises(DXRuby::DXRubyError) { Input.pad_down?(0, 2) }
    assert_raises(DXRuby::DXRubyError) { Input.pad_push?(-1) }
    assert_raises(DXRuby::DXRubyError) { Input.pad_release?(0, -1) }
    assert_raises(ArgumentError) { Input.pad_down? }
    assert_raises(ArgumentError) { Input.pad_down?(0, 0, 0) }
    assert_raises(DXRuby::DXRubyError) { Input.pads(2) }
    assert_raises(DXRuby::DXRubyError) { Input.pad_axis(2) }
    assert_raises(DXRuby::DXRubyError) { Input.pad_pov(99) }
    assert_raises(DXRuby::DXRubyError) { Input.set_pad_repeat(28, 0, 0, 0) }
    assert_raises(DXRuby::DXRubyError) { Input.set_pad_repeat(0, 0, 0, 2) }
    assert_raises(DXRuby::DXRubyError) { Input.set_config(0, K_A, 2) }
  end

  def test_misc_argument_validation
    assert_raises(DXRuby::DXRubyError) { Input.x(2) }
    assert_raises(DXRuby::DXRubyError) { Input.y(-1) }
    assert_raises(DXRuby::DXRubyError) { Input.mouse_down?(3) }
    assert_raises(DXRuby::DXRubyError) { Input.mouse_push?(-1) }
  end

  # ----------------------------------------------------------
  # 無入力時の既定状態
  # ----------------------------------------------------------

  def test_no_input_default_state
    assert_equal [], Input.keys
    assert_equal [], Input.pads
    assert_equal 0, Input.x
    assert_equal 0, Input.y
    assert_equal 0, Input.x(1)
    assert_kind_of Integer, Input.pad_num
    assert_operator Input.pad_num, :>=, 0
    assert_equal Input.pad_num, Input.pad_count
    refute Input.key_down?(K_A)
    refute Input.key_push?(K_A)
    refute Input.key_release?(K_A)
    refute Input.pad_down?(P_BUTTON0)
    refute Input.pad_push?(P_BUTTON0, 0)
    refute Input.mouse_down?(M_LBUTTON)
    assert_kind_of Integer, Input.mouse_x
    assert_kind_of Integer, Input.mouse_wheel_pos
    refute Input.requested_close?
    refute Input.update
  end

  def test_axis_stick_pov_shapes
    axis = Input.pad_axis
    assert_kind_of Array, axis
    assert_equal 6, axis.length
    axis.each { |v| assert_kind_of Float, v; assert_operator v, :>=, 0.0; assert_operator v, :<=, 1.0 }
    assert_equal 2, Input.pad_lstick.length
    assert_equal [axis[2], axis[3]], Input.pad_rstick
    pov = Input.pad_pov
    assert_kind_of Integer, pov
    assert(pov == -1 || (pov >= 0 && pov <= 35999), "pad_pov #{pov.inspect}")
    [Input.pad_lx, Input.pad_ly, Input.pad_rx, Input.pad_ry,
     Input.pad_pov_x, Input.pad_pov_y].each do |v|
      assert_includes [-1, 0, 1], v
    end
  end

  # ----------------------------------------------------------
  # setter 系
  # ----------------------------------------------------------

  def test_setters_return_self
    assert_same Input, Input.set_repeat(0, 0)
    assert_same Input, Input.set_key_repeat(K_A, 0, 0)
    assert_same Input, Input.set_pad_repeat(P_BUTTON0, 0, 0, 0)
    assert_same Input, Input.set_config(P_BUTTON0, K_Z, 0)
  end

  def test_set_config_nil_clears_without_crash
    Input.set_config(nil, K_Z, 0)
    Input.set_config(P_BUTTON0, nil, 0)
  end

  def test_mouse_wheel_pos_roundtrip
    Input.mouse_wheel_pos = @saved_wheel + 7
    assert_equal @saved_wheel + 7, Input.mouse_wheel_pos
  end

  def test_mouse_enable_cursor_pos_without_crash
    Input.mouse_enable = false
    Input.mouse_enable = true
    Input.set_cursor(IDC_ARROW)
    Input.set_cursor(IDC_HAND)
    Input.set_mouse_pos(10, 20)
  end
end
