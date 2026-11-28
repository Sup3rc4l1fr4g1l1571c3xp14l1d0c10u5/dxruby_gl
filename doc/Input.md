# `module Input`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::Input` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「1. Input」を参照してください。

## Description
- キーボード・ゲームパッド・マウスの入力を扱います。
## Module Methods
### `Input#x(pad_number=0)`

#### Description

- カーソルキー・パッドの方向キーの入力をX座標の増分(-1, 0, 1のいずれか)で返します。
- pad_numberを省略すると0(パッド０もしくはキーボード）とみなします。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#y(pad_number=0)`

#### Description

- カーソルキー・パッドの方向キーの入力をY座標の増分(-1, 0, 1のいずれか)で返します。
- pad_numberを省略すると0(パッド０もしくはキーボード）とみなします。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#key_down?(key_code)`

#### Description

- キーボードのキーが押されているあいだ真を返します。

#### Parameters

- `key_code`: `Constant`
  - キーコード定数K_ESCAPEK_TABK_RETURN（フルキーのEnter）K_LCONTROL（左Ctrol）K_LSHIFT（左Shift）K_LMENU（左Alt）K_SPACEK_A - K_Z（アルファベット）K_0 - K_9（メインキーボードの数字）K_F1 - K_F12（ファンクションキー）K_NUMPAD0 - K_NUMPAD9（テンキーの数字）K_NUMPADENTER（テンキーのEnter）K_PGUP（PageUp）K_PGDN（PageDown）K_UPK_LEFTK_RIGHTK_DOWNすべての定数はキーコード定数を参照してください

#### Returns

- `bool`

#### See Also

- `Input#key_push?`
- `Input#key_release?`

### `Input#key_push?(key_code)`

#### Description

- キーボードのキーが押された瞬間のみ真を返します。

#### Parameters

- `key_code`: `Constant`
  - キーコード定数K_ESCAPEK_TABK_RETURN（フルキーのEnter）K_LCONTROL（左Ctrol）K_LSHIFT（左Shift）K_LMENU（左Alt）K_SPACEK_A - K_Z（アルファベット）K_0 - K_9（メインキーボードの数字）K_F1 - K_F12（ファンクションキー）K_NUMPAD0 - K_NUMPAD9（テンキーの数字）K_NUMPADENTER（テンキーのEnter）K_PGUP（PageUp）K_PGDN（PageDown）K_UPK_LEFTK_RIGHTK_DOWNすべての定数はキーコード定数を参照してください

#### Returns

- `bool`

#### See Also

- `Input#key_down?`
- `Input#key_release?`

### `Input#key_release?(key_code)`

#### Description

- キーボードのキーが離された瞬間のみ真を返します。

#### Parameters

- `key_code`: `Constant`
  - キーコード定数K_ESCAPEK_TABK_RETURN（フルキーのEnter）K_LCONTROL（左Ctrol）K_LSHIFT（左Shift）K_LMENU（左Alt）K_SPACEK_A - K_Z（アルファベット）K_0 - K_9（メインキーボードの数字）K_F1 - K_F12（ファンクションキー）K_NUMPAD0 - K_NUMPAD9（テンキーの数字）K_NUMPADENTER（テンキーのEnter）K_PGUP（PageUp）K_PGDN（PageDown）K_UPK_LEFTK_RIGHTK_DOWNすべての定数はキーコード定数を参照してください

#### Returns

- `bool`

#### See Also

- `Input#key_down?`
- `Input#key_push?`

### `Input#pad_down?(pad_code, pad_number=0)`

#### Description

- パッドのボタンが押されているあいだ真を返します。
- pad_numberが0の場合、デフォルトでは十字ボタンとカーソルキー、P_BUTTON0とZ、P_BUTTON1とX、P_BUTTON2とCを割り当てます。

#### Parameters

- `pad_code`: `Constant`
  - ボタン定数P_UPP_LEFTP_RIGHTP_DOWNP_BUTTON0（ボタン１５まで）P_L_UP(アナログ左スティックのデジタル入力)P_L_LEFTP_L_RIGHTP_L_DOWNP_R_UP(アナログ右スティックのデジタル入力)P_R_LEFTP_R_RIGHTP_R_DOWNP_D_UP(アナログPOVのデジタル入力)P_D_LEFTP_D_RIGHTP_D_DOWN
- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `bool`

#### See Also

- `Input#pad_push?`
- `Input#pad_release?`

### `Input#pad_push?(pad_code, pad_number=0)`

#### Description

- パッドのボタンが押された瞬間のみ真を返します。
- pad_numberが0の場合、デフォルトでは十字ボタンとカーソルキー、P_BUTTON0とZ、P_BUTTON1とX、P_BUTTON2とCを割り当てます。

#### Parameters

- `pad_code`: `Constant`
  - ボタン定数P_UPP_LEFTP_RIGHTP_DOWNP_BUTTON0（ボタン１５まで）P_L_UP(アナログ左スティックのデジタル入力)P_L_LEFTP_L_RIGHTP_L_DOWNP_R_UP(アナログ右スティックのデジタル入力)P_R_LEFTP_R_RIGHTP_R_DOWNP_D_UP(アナログPOVのデジタル入力)P_D_LEFTP_D_RIGHTP_D_DOWN
- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `bool`

#### See Also

- `Input#pad_down?`
- `Input#pad_release?`

### `Input#pad_release?(pad_code, pad_number=0)`

#### Description

- パッドのボタンが離された瞬間のみ真を返します。
- pad_numberが0の場合、デフォルトでは十字ボタンとカーソルキー、P_BUTTON0とZ、P_BUTTON1とX、P_BUTTON2とCを割り当てます。

#### Parameters

- `pad_code`: `Constant`
  - ボタン定数P_UPP_LEFTP_RIGHTP_DOWNP_BUTTON0（ボタン１５まで）P_L_UP(アナログ左スティックのデジタル入力)P_L_LEFTP_L_RIGHTP_L_DOWNP_R_UP(アナログ右スティックのデジタル入力)P_R_LEFTP_R_RIGHTP_R_DOWNP_D_UP(アナログPOVのデジタル入力)P_D_LEFTP_D_RIGHTP_D_DOWN
- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `bool`

#### See Also

- `Input#pad_down?`
- `Input#pad_push?`

### `Input#set_repeat(wait, interval)`

#### Description

- key_push?、pad_push?メソッドを、オートリピートモードに変更します。
- wait, intervalともに1にすると毎フレーム入力、つまりkey_down?/pad_down?と同じ動作になります。
- ともに0にすると解除です。

#### Parameters

- `wait`: `Integer`
  - 初めの入力があってからリピートを開始するまでのフレーム数
- `interval`: `Integer`
  - リピート開始してから入力がONになるまでのフレーム数

#### See Also

- `Input#set_key_repeat`
- `Input#set_pad_repeat`

### `Input#set_key_repeat(key_code, wait, interval)`

#### Description

- 特定のキーのみkey_push?メソッドをオートリピートモードに変更します。

#### Parameters

- `key_code`: `Constant`
  - キーコード定数K_ESCAPEK_TABK_RETURN（フルキーのEnter）K_LCONTROL（左Ctrol）K_LSHIFT（左Shift）K_LMENU（左Alt）K_SPACEK_A - K_Z（アルファベット）K_0 - K_9（メインキーボードの数字）K_F1 - K_F12（ファンクションキー）K_NUMPAD0 - K_NUMPAD9（テンキーの数字）K_NUMPADENTER（テンキーのEnter）K_PGUP（PageUp）K_PGDN（PageDown）K_UPK_LEFTK_RIGHTK_DOWNすべての定数はキーコード定数を参照してください
- `wait`: `Integer`
  - 初めの入力があってからリピートを開始するまでのフレーム数
- `interval`: `Integer`
  - リピート開始してから入力がONになるまでのフレーム数

#### See Also

- `Input#set_repeat`

### `Input#set_pad_repeat(pad_code, wait, interval, pad_number=0)`

#### Description

- 特定のパットボタンのみkey_push?メソッドをオートリピートモードに変更します。

#### Parameters

- `pad_code`: `Constant`
  - ボタン定数P_UPP_LEFTP_RIGHTP_DOWNP_BUTTON0（ボタン１５まで）P_L_UP(アナログ左スティックのデジタル入力)P_L_LEFTP_L_RIGHTP_L_DOWNP_R_UP(アナログ右スティックのデジタル入力)P_R_LEFTP_R_RIGHTP_R_DOWNP_D_UP(アナログPOVのデジタル入力)P_D_LEFTP_D_RIGHTP_D_DOWN
- `wait`: `Integer`
  - 初めの入力があってからリピートを開始するまでのフレーム数
- `interval`: `Integer`
  - リピート開始してから入力がONになるまでのフレーム数
- `pad_number`: `Integer`
  - パッド番号

#### See Also

- `Input#set_repeat`

### `Input#set_config(pad_code, key_code, pad_number=0)`

#### Description

- パッドとキーの割り当てを変更します。
- この設定はkey_push?/key_down?/pad_push?/pad_down?メソッドを使った際、一方が押されていると対応したもう一方も押されたものとして扱うために用いられます。
- pad_codeないしkey_codeへnilを指定することで、そのパッドボタンやキーへ割り当てられたもの全てを解除します。
- デフォルトでは十字ボタンとカーソルキー、P_BUTTON0とZ、P_BUTTON1とX、P_BUTTON2とCを割り当てています。

#### Parameters

- `pad_code`: `Constant`
  - ボタン定数P_UPP_LEFTP_RIGHTP_DOWNP_BUTTON0（ボタン１５まで）P_L_UP(アナログ左スティックのデジタル入力)P_L_LEFTP_L_RIGHTP_L_DOWNP_R_UP(アナログ右スティックのデジタル入力)P_R_LEFTP_R_RIGHTP_R_DOWNP_D_UP(アナログPOVのデジタル入力)P_D_LEFTP_D_RIGHTP_D_DOWN
- `key_code`: `Constant`
  - キーコード定数K_ESCAPEK_TABK_RETURN（フルキーのEnter）K_LCONTROL（左Ctrol）K_LSHIFT（左Shift）K_LMENU（左Alt）K_SPACEK_A - K_Z（アルファベット）K_0 - K_9（メインキーボードの数字）K_F1 - K_F12（ファンクションキー）K_NUMPAD0 - K_NUMPAD9（テンキーの数字）K_NUMPADENTER（テンキーのEnter）K_PGUP（PageUp）K_PGDN（PageDown）K_UPK_LEFTK_RIGHTK_DOWNすべての定数はキーコード定数を参照してください
- `pad_number`: `Integer`
  - パッド番号

### `Input#mouse_x`

#### Description

- マウスのX座標を返します。
- 座標はウィンドウの左上を(0,0)としたスクリーン座標です。

#### Returns

- `Integer`

#### See Also

- `Input#mouse_y`
- `Input#mouse_pos_x`

### `Input#mouse_y`

#### Description

- マウスのY座標を返します。
- 座標はウィンドウの左上を(0,0)としたスクリーン座標です。

#### Returns

- `Integer`

#### See Also

- `Input#mouse_x`
- `Input#mouse_pos_y`

### `Input#mouse_pos_x`

#### Description

- マウスのX座標を返します。mouse_xの古い名称です。

#### Returns

- `Integer`

#### See Also

- `Input#mouse_x`
- `Input#set_mouse_pos`

### `Input#mouse_pos_y`

#### Description

- マウスのY座標を返します。mouse_yの古い名称です。

#### Returns

- `Integer`

#### See Also

- `Input#mouse_y`
- `Input#set_mouse_pos`

### `Input#set_mouse_pos(x, y)`

#### Description

- マウスの座標を変更します。
- 座標はウィンドウの左上を(0,0)としたスクリーン座標です。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標

#### See Also

- `Input#mouse_pos_x`
- `Input#mouse_pos_y`

### `Input#mouse_down?(mouse_code)`

#### Description

- マウスのボタンが押されているあいだ真を返します。

#### Parameters

- `mouse_code`: `Constant`
  - マウスボタン定数M_LBUTTON 左ボタンM_MBUTTON 中ボタンM_RBUTTON 右ボタン

#### Returns

- `bool`

#### See Also

- `Input#mouse_push?`
- `Input#mouse_release?`

### `Input#mouse_push?(mouse_code)`

#### Description

- マウスのボタンが押された瞬間のみ真を返します。

#### Parameters

- `mouse_code`: `Constant`
  - マウスボタン定数M_LBUTTON 左ボタンM_MBUTTON 中ボタンM_RBUTTON 右ボタン

#### Returns

- `bool`

#### See Also

- `Input#mouse_down?`
- `Input#mouse_release?`

### `Input#mouse_release?(mouse_code)`

#### Description

- マウスのボタンが離された瞬間のみ真を返します。

#### Parameters

- `mouse_code`: `Constant`
  - マウスボタン定数M_LBUTTON 左ボタンM_MBUTTON 中ボタンM_RBUTTON 右ボタン

#### Returns

- `bool`

#### See Also

- `Input#mouse_down?`
- `Input#mouse_push?`

### `Input#mouse_wheel_pos`

#### Description

- マウスのホイール位置を返します。

#### Returns

- `Integer`

#### See Also

- `Input#mouse_wheel_pos=`

### `Input#mouse_wheel_pos=(pos)`

#### Description

- マウスのホイール位置を変更します。

#### Parameters

- `pos`: `Integer`
  - ホイール位置

#### See Also

- `Input#mouse_wheel_pos`

### `Input#mouse_enable=(val)`

#### Description

- マウスカーソルがウィンドウ上にある際、カーソルを描画するどうかを変更します。

#### Parameters

- `val`: `bool`
  - trueで描画、falseで描画しません。初期値はtrueです。

### `Input#keys`

#### Description

- 現在押されているキーのキーボード定数を配列で返します。

#### Returns

- `Array`

### `Input#pads(pad_number=0)`

#### Description

- 現在押されているパッドのボタン定数を配列で返します。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Array`

### `Input#requested_close?`

#### Description

- そのフレームの前にウィンドウが閉じられた場合にtrueを返します。
- ユーザの閉じる操作でウィンドウが閉じられないようにしたい場合に、Window.loopの引数にtrueを渡すのと合わせて使います。

#### Returns

- `bool`

### `Input#update`

#### Description

- 入力情報を更新します。
- Window.loopの中で同じ処理がされていますので、Window.loopを使わずに自分でゲームループを組み立てるときにのみ使ってください。
- 通常は偽を返しますが、ウィンドウを閉じる操作がされたときのみ真を返します。
- これを無視するとウィンドウを閉じる操作（右上のxボタンやALT+F4）が無視されます。

#### Returns

- `bool`

### `Input#pad_num`

#### Description

- 現在接続されているパッドの数を返します。

#### Returns

- `Integer`

### `Input#pad_axis(pad_number=0)`

#### Description

- アナログパッドの軸の入力を[x, y, z, rx, ry, rz]の配列で返します。
- 値はそれぞれ0.0～1.0のFloatオブジェクトです。
- 存在しない軸については0.0とみなします。
- DirectInputデバイスの場合、デフォルトでは左スティックがxとy、右スティックがzとrzに入ります。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Array`

### `Input#pad_lstick(pad_number=0)`

#### Description

- アナログパッドの左スティックの入力を-1.0～1.0に補正して返します。
- デバイスの定義により中心がちょうど0にならない場合があります。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Float`

### `Input#pad_rstick(pad_number=0)`

#### Description

- アナログパッドの右スティックの入力を-1.0～1.0に補正して返します。
- デバイスの定義により中心がちょうど0にならない場合があります。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Float`

### `Input#pad_pov(pad_number=0)`

#### Description

- アナログパッドのPOV(ハットスイッチ、通常のスティック付パッドの場合は十字ボタン)の入力を角度の100倍の値(0～335999)で返します。
- 十字ボタンの場合は4500ごとの値になります。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#pad_lx(pad_number=0)`

#### Description

- アナログパッドの左スティックのX軸入力を-1、0、1の値で返します。
- アナログ入力デバイスのデジタル入力用です。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#pad_ly(pad_number=0)`

#### Description

- アナログパッドの左スティックのY軸入力を-1、0、1の値で返します。
- アナログ入力デバイスのデジタル入力用です。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#pad_rx(pad_number=0)`

#### Description

- アナログパッドの右スティックのX軸入力を-1、0、1の値で返します。
- アナログ入力デバイスのデジタル入力用です。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#pad_ry(pad_number=0)`

#### Description

- アナログパッドの右スティックのY軸入力を-1、0、1の値で返します。
- アナログ入力デバイスのデジタル入力用です。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#pad_pov_x(pad_number=0)`

#### Description

- POVのX軸入力を-1、0、1の値で返します。
- アナログ入力デバイスのデジタル入力用です。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#pad_pov_y(pad_number=0)`

#### Description

- POVのY軸入力を-1、0、1の値で返します。
- アナログ入力デバイスのデジタル入力用です。

#### Parameters

- `pad_number`: `Integer`
  - パッド番号

#### Returns

- `Integer`

### `Input#set_cursor(cursor_type)`

#### Description

- マウスカーソルの形状を変更します。

#### Parameters

- `cursor_type`: `Constant`
  - マウスカーソル定数IDC_APPSTARTING 標準の矢印カーソルと小さい砂時計カーソルIDC_ARROW 標準の矢印カーソルIDC_CROSS 十字カーソルIDC_HAND ハンドカーソルIDC_HELP 矢印と疑問符IDC_IBEAM アイビーム（ 縦線）カーソルIDC_NO 禁止カーソル（ 円に左上から右下への斜線）IDC_SIZEALL 4 方向の矢印カーソルIDC_SIZENESW 右上と左下を指す両方向矢印カーソルIDC_SIZENS 上下を指す両方向矢印カーソルIDC_SIZENWSE 左上と右下を指す両方向矢印カーソルIDC_SIZEWE 左右を指す両方向矢印カーソルIDC_UPARROW 上を指す垂直の矢印カーソルIDC_WAIT 砂時計カーソル

