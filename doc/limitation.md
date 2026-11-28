# 既知の制約（dxruby との差異）

dxruby_gl は GLFW / miniaudio / stb を用いて dxruby と API レベル互換を目指す
ライブラリです。下記はオリジナル dxruby（DirectInput / DirectX ベース）との
既知の差異・制約です。

## 共通: 文字列の扱い（エンコーディング）

- テキスト（`draw_font` 系・`Font#get_width`/`info`）、フォント名、
  `Window.caption`、ダイアログのタイトル・フィルタ、ファイルパス
  （画像・音声・フォント・アイコン・スクリーンショット・SoundFont）は、
  どのエンコーディングの String でも受け付け、内部で UTF-8 に変換して扱います。
  Shift_JIS（Windows-31J）で書かれた既存のスクリプトもそのまま動きます。
- `ASCII-8BIT`（バイナリ）の文字列は、中身を UTF-8 のバイト列とみなします。
- UTF-8 に変換できない文字・不正なバイト列を含む場合は
  `Encoding::UndefinedConversionError`／`InvalidByteSequenceError` を送出します。
- Windows では UTF-8 のパスを UTF-16 に変換して開くため、
  ANSI コードページ（CP932）で表せない文字を含むパスも扱えます。
- 戻り値の文字列（`Window.caption`、ダイアログの選択結果、`Font#name`）は UTF-8 です。

## 1. Input

### 1.1 全般

- dxruby 本体は DirectInput を使用しますが、dxruby_gl は GLFW
  （キーボード・マウス・ジョイスティック）を使用します。
  デバイスの列挙方法・軸の正規化・POV の取得方法が異なるため、
  完全一致ではなく「最善努力（best-effort）」の再現です。
- `Window.loop` 内では毎フレーム `Input` が自動更新されます。
  `Window.loop` を使わず自前ループを組む場合は `Input.update` を
  毎フレーム呼んでください（戻り値は閉じる操作時に真）。
  `Input.update` はイベントポーリング＋入力更新のみ行い、
  FPS 同期は行いません（`Window.loop` の FPS 制御とは異なります）。

### 1.2 キーボード

- キーコード定数（`K_*`）の値は Windows SDK `dinput.h` の `DIK_*` と
  同一です。GLFW に該当キーが存在しない定数（日本語キーボード固有キー、
  メディアキー等：`K_KANA`, `K_CONVERT`, `K_NOCONVERT`, `K_YEN`,
  `K_MUTE`, `K_CALCULATOR`, `K_PLAYPAUSE`, `K_MEDIASTOP`,
  `K_VOLUMEDOWN`, `K_VOLUMEUP`, `K_WEBHOME`, `K_WEBSEARCH` 等）は
  定数として存在しますが、GLFW 経由では発火しません（常に偽）。
- マッピング済みキーの例：左右修飾キー（`K_RCONTROL`, `K_RMENU`）、
  テンキー Enter（`K_NUMPADENTER`）、テンキー `/`（`K_DIVIDE`）、
  `K_HOME` / `K_END` / `K_INSERT` / `K_DELETE` / `K_PRIOR`（PgUp）/
  `K_NEXT`（PgDn）/ `K_PAUSE` / `K_LWIN` / `K_RWIN` / `K_APPS` /
  `K_F13`-`K_F15` / `K_NUMPADEQUALS`。
- `key_push?` のオートリピートは dxruby 互換の
  `wait` / `interval` モジュロ判定で再現しています。
  デフォルトは `wait=0, interval=0`（リピート無し、初回のみ真）です。
- `key_down?` / `key_push?` / `key_release?` は `set_config` の
  キー←→パッド割り当てを考慮します（どちらかが押されていれば押下扱い）。
  `keys` はキーボード単体の押下状態のみ返します（割り当て先パッドは含みません）。
- `key_push?` / `key_release?`（および `pad_push?` / `pad_release?` /
  `mouse_push?` / `mouse_release?`）は、押下・解放したフレームのみ真を
  返す単発トリガーです（約1/60秒）。ライブ表示では目視できないため、
  対話テスト（`test/interactive/test_input_interactive.rb`）では検出回数をラッチ表示
  します。取りこぼしを疑う場合は `test/native/test_input_trigger.cpp`
  （ヘッドレス状態遷移テスト）の結果を参照してください。
- dxruby_gl 拡張（オリジナルにない API）：
  `key_press?`（`key_down?` の別名）、`key_up?`（`key_release?` の別名）、
  `key_count`（押下フレームカウンタ。本体内部にもカウンタはありますが
  Ruby に公開されていません）、および camelCase の `keyPress?` / `keyUp?`
  に対応しています。`doc/Input.md` には含まれません。

### 1.3 パッド（ジョイスティック／ゲームパッド）

- dxruby 本体は DirectInput の `DIJOYSTATE`（軸 `x, y, z, rx, ry, rz`、
  POV 4基、ボタン32基）を前提とします。dxruby_gl は GLFW の
  `glfwGetJoystickAxes / Buttons / Hats` を使用します。
  - 接続判定は `glfwJoystickPresent` で行い、ゲームパッドプロファイル
    でなくても一般ジョイスティックとして受け付けます。
    `pad_num` は `GLFW_JOYSTICK_1/2` の存在数を返します（最大2）。
  - 軸の対応付け：`axes[0]=x, [1]=y, [2]=z, [3]=rz, [4]=rx, [5]=ry`。
    存在しない軸の `pad_axis` 成分は `0.0` です。
    `pad_axis` の値は dxruby 互換の `0.0-1.0`（`(raw+1)/2`）です。
    `pad_lstick` は `[x, y]`、`pad_rstick` は `[z, rz]` を返します。
    （dxruby 本体と同じ組み合わせです。`rx, ry` ではありません）
  - 左スティック → `P_LEFT/RIGHT/UP/DOWN`、
    右スティック → `P_R_*`、ハットスイッチ → POV角度＋`P_D_*` の
    デジタル化はしきい値 `0.5` のデッドゾーンで判定します。
    DirectInput の軸範囲正規化（min/center/max）とは厳密には一致しません。
  - POV（`pad_pov`）は最初のハット（hats[0]）のみ使用します。
    中立時は `-1` を返します。押下角度は `0, 4500, 9000, ... 31500`
    のいずれかです（斜めは合成角度）。第2ハット以降は無視します。
  - `P_L_*` は `P_LEFT/RIGHT/UP/DOWN` と同一値のエイリアスです
    （dxruby 本体と同じ定義）。
- `pad_push?` のオートリピートはキーと同様の `wait` / `interval` 方式です。
  デフォルトはリピート無しです。
- `pads` はパッド単体のボタン押下状態のみ返します
  （割り当て先キーは含みません）。
- dxruby_gl 拡張（オリジナルにない API）：
  `pad_press?`（`pad_down?` の別名。camelCase `padPress?` あり）、
  `pad_up?`（`pad_release?` の別名。camelCase `padUp?` あり）、
  `pad_x` / `pad_y`（`pad_axis_x/y` 相当のレガシー互換値。
  `pad_axis` の `0.0-1.0` float とは形式が異なります）、
  `pad_count`（`pad_num` の別名）および `padCount`（引数なし時は
  `pad_count`、引数あり時は `pads(n)` を返す変則仕様）に対応しています。
  `doc/Input.md` には含まれません。

### 1.4 マウス

- ボタン定数は `M_LBUTTON=0, M_RBUTTON=1, M_MBUTTON=2` で、
  GLFW（`GLFW_MOUSE_BUTTON_LEFT=0, RIGHT=1, MIDDLE=2`）と一致します。
- `mouse_x / mouse_y`（`mouse_pos_x / mouse_pos_y`）は
  ウィンドウ左上原点のクライアント座標です。
- `mouse_wheel_pos` の初期値は `0`、ホイール操作で加算されます。
  `mouse_wheel_pos=` で任意値に設定できます。
- `mouse_enable=` は `GLFW_CURSOR_NORMAL` / `GLFW_CURSOR_HIDDEN` の
  切り替えで再現します。Windows の `ShowCursor` カウント方式とは
  意味が異なるため、表示／非表示のみ保証します。
- `set_cursor` は Windows の `IDC_*` を受け付けますが、GLFW 標準カーソル
  （arrow / ibeam / crosshair / hand / hresize / vresize）に
  マッピングできるもののみ形状が変わります。
  該当なし（`IDC_WAIT`, `IDC_APPSTARTING`, `IDC_SIZEALL` 等）は
  矢印カーソルにフォールバックします。
- dxruby_gl 拡張（オリジナルにない API）：
  `mouse_press?`（`mouse_down?` の別名。camelCase `mousePress?` あり）、
  `mouse_up?`（`mouse_release?` の別名。camelCase `mouseUp?` あり）に
  対応しています。`doc/Input.md` には含まれません。

### 1.5 パッド／キーの割り当て（`set_config`）

- dxruby 本体互換の双方向割り当て（`pad_config` / `key_config`）を実装し、
  デフォルトはパッド0のみ
  `P_LEFT/RIGHT/UP/DOWN`←→カーソルキー、`P_BUTTON0→Z`、`P_BUTTON1→X`、
  `P_BUTTON2→C` です（本体と同じ7件）。
- `set_config(nil, key)` / `set_config(pad, nil)` の解除形式に対応します。
  Ruby 層で `nil` を `-1` に変換して C++ 層へ渡します
  （キーコード `0` も解除扱いです）。

### 1.6 備考

- 非アクティブ時（フォーカス喪失時）の入力クリアは dxruby 本体ほど
  厳密には再現していません。
- 振動（フォースフィードバック）には対応していません。
- `Input::IME` モジュール（dxruby 1.5 系の日本語入力系 API）は
  `doc/Input.md` の対象外のため未実装です。

## 2. Window

`Window` モジュールは `doc/Window.md` に準拠します。
下記はオリジナル dxruby（DirectX ベース）との意図的な差異と、
GL バックエンド由来の制限です。

### 2.1 ウィンドウ生成後のサイズ・位置変更

- オリジナルは生成後の `x=` / `y=` / `width=` / `height=` を
  例外にしますが、dxruby_gl は生成後も反映します
  （GLFW の `glfwSetWindowPos` / `glfwSetWindowSize` を使用）。
  `resize` も同様に生成前後どちらでも有効です。
- `x` / `y` はタイトルバーを含めたウィンドウ全体の左上座標です。
  `glfwSetWindowPos` はコンテンツ領域基準のため、内部で
  `glfwGetWindowFrameSize` の枠分を補正しています。
  位置未指定のまま生成した場合は移動せず OS デフォルト位置になります。
  なお Ruby 層・ネイティブ層とも `0` は「未指定」と同じ扱いのため、
  `x=0, y=0` の明示指定でも移動しません。
- `scale=` は実ウィンドウサイズ（`width*scale` × `height*scale`）に
  反映されます。画面拡大ブリットには描画先 RT の `min_filter` /
  `mag_filter` が反映されます（`TEXF_POINT` 設定時は `GL_NEAREST`）。
- High-DPI（macOS Retina 等）では、フレームバッファは物理ピクセル
  （`glfwGetFramebufferSize`）で確保し、描画座標系（`width`／`height`、
  `uProjection`）は論理サイズのままです（`Renderer::BeginScreenTarget`＋
  `RenderTarget::RenderScreen`）。

### 2.2 FPS

- `fps` は**設定値**を返します（`nil` のまま設定した場合は `nil`）。
  オリジナル C 実装は `fps` / `real_fps` ともに実測値（`fpscheck`）を
  返す不具合互換ですが、dxruby_gl は文書通り
  「`fps`＝設定値、`real_fps`＝実測値」としています。
- `fps=` に `nil` / `0` を指定するとウェイト無しの最高速動作です
  （オリジナルと同義）。
- `frameskip=` は描画を省略しません。真にすると、処理が遅れたときに遅れを取り戻そうと
  せず次のフレームから通常の間隔に戻します（偽では遅れを取り戻すまでウェイト無しで
  動きます）。オリジナルは描画を 1 フレーム省きます。
- VSync は常に有効（`glfwSwapInterval(1)`）のため、実 FPS は
  ディスプレイのリフレッシュレートが上限になります。
  `fps=` にそれ以上の値を設定しても到達しません。

### 2.3 テクスチャフィルタ

- `min_filter` / `mag_filter`（および `minFilter` / `magFilter` 等の
  camelCase）は描画先 RT ごとに保持され、画像・RT ソースの通常の GL 描画
  （`draw` / `draw_ex` / `tile` / `morph` / RT 間ブリット、拡大ブリット含む）
  に反映されます。`TEXF_POINT`（および `0`）は `GL_NEAREST`、
  `TEXF_LINEAR` / `TEXF_GAUSSIANQUAD` は `GL_LINEAR` として扱います
  （`GAUSSIANQUAD` はミップマップを生成しないため同等物がなく、
  `LINEAR` にフォールバックします）。
  対象外: フォントグリフ（常に `GL_LINEAR` で可読性を維持）と
  `draw_shader` 系（シェーダの `sampler_opts` が優先）。
  `TEXF_*` 定数値はオリジナル互換です
  （`TEXF_POINT=1`, `TEXF_LINEAR=2`, `TEXF_GAUSSIANQUAD=7`）。
- テクスチャのデフォルトサンプリングは `TEXF_POINT`（`GL_NEAREST`）です
  （オリジナルは `TEXF_LINEAR` がデフォルト）。
  ドット絵の拡大がくっきり表示されます。
  滑らかにしたい場合は `Window.min_filter = TEXF_LINEAR` /
  `Window.mag_filter = TEXF_LINEAR`（または RT ごと）を設定してください。

### 2.4 フォント描画

- `draw_font(x, y, string, font, option={})` は doc 厳密仕様のみ対応し、
  旧来の位置引数形式（`color` / `z` の第5・第6引数）は受け付けません。
  6引数で呼ぶと Ruby の引数エラー（`ArgumentError`）になり、
  第5引数に Hash 以外を渡した場合は `TypeError` です。
  リポジトリ内のテスト・サンプルは新形式へ移行済みです。
- `option` のうち有効なのは `:color` と `:z` のみです。
  `:scale_x` / `:scale_y` / `:angle` / `:center_x` / `:center_y` /
  `:blend` は無視されます。
- `draw_font_ex` は `draw_font` と同様に文字を描画しますが、
  改行文字は無視されます（仕様通り）。
  `:edge` / `:edge_width` / `:edge_color` / `:shadow` / `:shadow_x` /
  `:shadow_y` / `:shadow_color` に対応します。
  拡縮・回転系の指定は無視されます。

### 2.5 draw_ex / draw_morph / draw_scale / draw_rot
（以下は `Window.draw_*` の説明です）

- 描画オプションの値が `nil` のキーは、省略したのと同じ扱いになります
  （例: `alpha: nil` は 255、`scale_x: nil` は 1.0。`center_x: nil, centerx: 5`
  のように別名に値があればそちらを使います）。`Window.draw_*` と
  `RenderTarget#draw_*`（`draw_ex` / `draw_font` / `draw_font_ex` / `draw_morph`）
  で同じ解釈です。
- `draw_ex` の `:blend` はシンボル（`:alpha` / `:none` / `:add` /
  `:add2` / `:sub` / `:sub2`）と整数の両方を受け付けます。
  `:color` はティントとして適用されます。
- `:shader` オプションに対応しています（`Shader` オブジェクトを指定すると
  GLSL シェーダで描画します。`Image`／`RenderTarget` の両対応）。
- `:offset_sync` オプションに対応しています（真にすると `x, y` が画像の左上ではなく
  `:center_x` / `:center_y` の位置を指します。`RenderTarget#draw_ex` と同じ）。
  `Sprite#offset_sync` を真にしたシェーダ付きスプライトもこの経路で描画されます。
- `draw_morph` の `:color` オプションは無視されます
  （`:alpha` / `:blend` / `:dividex` / `:dividey` / `:z` は有効）。
- `draw_scale` / `draw_rot` に `RenderTarget` を渡した場合も拡縮・回転します。
  中心を省略すると `RenderTarget` の中心が基準になります
  （`RenderTarget#draw_scale` / `#draw_rot` と同じ）。

### 2.6 スクリーンショット

- `get_screen_shot(path, format=FORMAT_JPG)` のみ対応します。
  オリジナルの「省略時は拡張子から自動判定」は行いません
  （`format=nil` を明示した場合も JPG 固定です。本体は拡張子から
  JPG / PNG / BMP / DDS を判定し、不明時は PNG になります）。
  `FORMAT_DDS` を指定した場合は PNG 形式で保存します。
- 戻り値は `nil` です（オリジナルは `Window` モジュール自身を返します）。
- 取込は `glReadPixels` によるため、 multisample 等の拡張設定は
  反映されません。

### 2.7 ファイル・フォルダダイアログ

- `open_filename` / `save_filename` / `folder_dialog` は
  `nativefiledialog-extended` を使用します（クロスプラットフォーム）。
- `filter`（`[["表示名", "*.jpg;*.png"], ...]` 形式）は拡張子の集合に
  変換して1グループとして渡します。表示名の区別や複数グループの
  分離は再現されません。
- `open_filename` / `save_filename` の `title`、
  `folder_dialog` の `title` はダイアログに反映されません。
- キャンセル時は `nil` を返します（仕様通り）。

### 2.8 アイコン

- `load_icon(path)` は `.ico` 以外（PNG / JPG / BMP 等、stb で読める
  形式）も受け付け、サイズも 16x16 に限りません（仕様の拡張）。
- 読込失敗時は例外にせず黙って無視します
  （オリジナルは 16x16 ICO 限定で、失敗時は例外を送出します）。

### 2.8.1 bgcolor 設定値の拡張

- `Window.bgcolor=` はオリジナル通りの `[r, g, b]` / `[a, r, g, b]`
  配列に加え、整数（`0xAARRGGBB`）も受け付けます（dxruby_gl の拡張）。
  取得値はオリジナルと同じ `[r, g, b]` 3要素配列です。

### 2.9 開閉状態・ループとウィンドウの寿命

- `running_time` はウィンドウ生成前は例外でなく `0.0` を返します。
- `loop` を `break` で抜けてもウィンドウは維持されます。
  連続する `loop` 呼び出しは同一ウィンドウ・同一コンテキストを再利用し、
  閉じることなく描画を切り替えられます（オリジナルと同義）。
- `close` はウィンドウを即時に非表示化します（コンテキストは維持）。
  次回 `loop` / `create` / 描画呼び出しで同一ウィンドウが再表示されます。
  破棄（コンテキスト・GLFW 終了）はプロセス終了時（`at_exit`）のみです。
- 上記により `Image` / `Font` 等の GL リソースは `loop` をまたいで有効です。
- `loop(true)`（close_cancel）と組み合わせた場合は閉じる操作でも
  ウィンドウを開いたまま継続し、`Input.requested_close?` で検出できます。
- `loop` の戻り値は `true` です（オリジナルは `nil`）。
- 注意：`require 'dxruby_gl'` を直接使う場合も、終了時の後始末
  （オーディオ停止→ウィンドウ破棄）は `at_exit` で自動実行されます。
  オーディオ起動中に破棄だけ行うと終了処理が完了しないため、
  必ずオーディオ停止を先に行います。

### 2.10 before_call / after_call

- 登録した処理内で例外が発生した場合、警告を表示して継続します
  （オリジナルは例外が伝播します）。

### 2.11 フルスクリーン

- フルスクリーンはプライマリモニタのみ対応します。
  切替は `glfwSetWindowMonitor` による動的切替です
  （オリジナルはウィンドウを作り直します）。
- `resize` はウィンドウを作り直さず `glfwSetWindowSize` で変更します
  （オリジナルは作り直します）。
  未対応解像度の検証・例外送出は行いません。
  対応解像度は `get_screen_modes` で取得できます。
- `get_current_mode`（単数）は `get_current_modes`（複数）の
  エイリアスです（`getCurrentMode` / `getCurrentModes` を含む）。
  戻り値はいずれも `[width, height, refresh_rate]` の単一配列で、
  オリジナルと同形式です。

### 2.12 未実装（doc 対象外のオリジナル API）

- `Window.update` / `Window.sync` /
  `Window.decide` / `Window.discard` / `Window.hWnd` /
  `Window.test_device_lost`（デバッグ専用）は未実装です。
  `doc/Window.md` に含まれないため対応予定はありません。
  （`draw_text` / `draw_text_ex` / `draw_tiles` 等の別名は
  `draw_font` / `draw_font_ex` / `draw_tile` のエイリアスとして利用可能。
  `draw_text` / `draw_text_ex` の snake_case 形を含む）
- `Window` に `to_image` / `toImage` はありません
  （オリジナルでもコメントアウトされており存在しません。
  `RenderTarget#to_image` のみ利用可能です）。

### 2.13 戻り値・引数の差異

- `Window.draw_*` 系の戻り値は `nil` です
  （オリジナルは `Window` モジュール自身を返します）。
- `Window.create` は `create(width=640, height=480, windowed_or_caption=true)`
  の引数を受け付けます（オリジナルは引数なしの拡張）。
  第3引数に文字列を渡すとキャプションとして扱います。
- ウィンドウ（OpenGL 3.3 コンテキスト）を生成できない環境
  （ディスプレイ無し・OpenGL 3.3 非対応など）では、`Window.create` /
  `Window.loop` および最初の `Image.new` などウィンドウを自動生成する呼び出しが
  `DXRuby::DXRubyError` を送出します。
- OpenGL を使う操作は、ウィンドウを生成したスレッドからのみ呼び出せます
  （macOS ではウィンドウの生成自体がメインスレッド限定です）。別スレッドから
  `Image.new` / `RenderTarget` の各メソッド / `Font.new` / `Window.draw_*` /
  `Window.loop` / `Sprite#draw` / `dispose` などを呼ぶと `DXRuby::DXRubyError` を
  送出します。`Image` のピクセル操作（`[]=`、`box_fill` など）や `Sound` は
  別スレッドからも使えます。同じスレッド上の Fiber は対象外です。
- モニタが1台も認識されていない状態（ディスプレイのスリープ中など）では
  `Window.get_screen_modes` は空配列、`Window.get_current_modes` は
  `[ウィンドウ幅, ウィンドウ高さ, 60]` を返します。
- `Window.get_load` は Ruby 側で計測した処理時間比（0.0〜100.0）を返します。
  `fps=nil` / `0`（最高速）時は分母を 60 として計算します
  （オリジナルは `fps==0` 時に `0` を返します）。
- `Window.draw_*` 系は描画元を検証します：`Image`／`RenderTarget` 以外は
  `TypeError`、破棄済みの画像・フォント・シェーダは `DXRubyError`
  （`"disposed Image"` 等）です。`draw_alpha`／`draw_add`／`draw_sub` は
  `Image` のみ受け付けます（`RenderTarget` は `TypeError`）。

## 3. Image

`Image` モジュールは `doc/Image.md` に準拠します。
下記はオリジナル dxruby（DirectX ベース）との意図的な差異と、
GL バックエンド由来の制限です。

### 3.1 共有テクスチャビュー

- `load` の切出し形式（`x, y, width, height` 指定）、
  `load_tiles` / `slice_tiles` の `share_switch=true` は
  テクスチャ共有ビュー（参照カウント＋オフセット）で再現します。
  描画時の UV 計算は共有を考慮しています。
- `slice` / `dup` / `clone` および `slice_tiles(share=false)` は
  ディープコピー（ピクセル複製）です。オリジナルと同じ使い分けです。
- 共有時は Shader 利用時のテクスチャ座標が `(0.0, 0.0)`〜`(1.0, 1.0)`
  にならない点もオリジナルと同様です。
- `Fill` / `Clear` / `Get/SetPixel` / `CopyRect` / 図形描画等の
  CPU 操作は共有オフセットを考慮しています。

### 3.2 CPU ピクセル操作は低速・GL コンテキスト必須

- 全ピクセル操作は CPU 側ミラーへの直接操作＋遅延アップロード
  （`glTexSubImage2D`）方式です（GPU からの読み戻しは行いません。
  `RenderTarget` 系のみ GPU 常駐です）。
  初回の `Image` 生成時に `Window` が自動生成されます。
  ウィンドウなしでの単体テストは API 形状の確認に留め、
  ピクセル操作の検証は `test/interactive/test_image_interactive.rb`（要ウィンドウ）
  で行います。
- `flush` / `change_hls` 等の全画素ループは低速です。
  ゲームループ内での毎フレーム使用は推奨しません。

### 3.3 フォント系スタブ

- `Image#draw_font_ex` は `:edge` / `:shadow` 系オプションを無視し、
  `draw_font` へのフォールバックです。
- `Image#effect_image_font` は `:color` による `flush` 相当の色付けのみ行う
  最小実装です。エッジぼかし・影処理は未対応です。
  （今回スコープ外としてスタブ維持することを合意済み）

### 3.4 perlin_seed の乱数源

- C 実行時ライブラリの `srand` / `rand` を使用します。
  Windows ではオリジナルと同一 CRT のため同一 seed で同一系列です。
  Mac / Linux では CRT が異なるため原本との一致は保証しません。
- 負座標の扱いはオリジナルの `(int)` キャスト切捨てを再現しています。

### 3.5 save 形式

- `FORMAT_DDS` を指定した場合は PNG 形式で保存します
  （DDS エンコーダなし。`stb_image_write` の PNG / JPG / BMP のみ対応）。
- `format=nil` 時は拡張子から自動判定し（オリジナル通り）、
  不明時は PNG になります。
- `save` の戻り値は `self` です（オリジナル通り）。
  旧 dxruby_gl の真偽値返却とは異なります。

### 3.6 load 対応形式

- `stb_image` 経由です（PNG / JPG / BMP / TGA / GIF 等）。
  D3DX 固有形式（DDS 等）や GIF アニメーションには対応していません。
- 読込時にカラーキーは適用されません。
  透過化したい場合は `set_color_key` を別途呼んでください。

### 3.7 delayed_dispose

- `Window.loop` 内でのみ描画終了後（`window_update` 直後）に解放します。
  `loop` を使わない自前ループでは解放されません。

### 3.7.1 GC による解放のタイミング

- オリジナルと同様、参照されなくなった `Image`／`RenderTarget`／`Font`／
  `Sprite`／`Shader::Core` は GC で解放されます（`dispose` は任意）。
- ただし実際のネイティブ解放は GC の時点ではなく、`Window.loop` の
  フレーム終了時（または次の描画・生成呼び出し時）にメインスレッドで行います
  （GL コンテキストが必要なため）。
- 描画キューに積まれた画像などは、その描画先（Window／RenderTarget）が
  描画を終えるまで保持されます。描画前に変数を手放しても安全です。
- `RenderTarget`／`Font`／`Shader::Core` の `dup`／`clone` は
  元と同じネイティブオブジェクトを共有します（片方を `dispose` すると
  もう片方も破棄済みになります）。
- `Image#dup` はピクセルを複製します。`Sprite#dup`／`clone` は独立した
  スプライトを作ります（位置・衝突判定・`vanish`・`dispose` は互いに影響
  しません。`image`・`target`・`shader`・`collision` の配列は Ruby の通常の
  浅いコピーとして同じオブジェクトを参照します）。
- `Sound`／`SoundEffect` は GC では解放されません（参照を持たずに再生中の
  音が GC で止まらないようにするため）。不要になったら `dispose` してください。

### 3.8 厳格化した引数型

- `Image#[]` は 2 引数必須です。
  旧 dxruby_gl 拡張の `image[y][x]`（`RowProxy`）は廃止しました。
- `Image#[]=` / `fill` / `compare` / `set_color_key` / `flush` は
  `Array` を要求します（オリジナル通り）。
- `box` / `line` / `circle` 系の図形描画と `draw_font` の色は
  整数（`0xAARRGGBB`）も受け付けます（dxruby_gl の拡張）。

### 3.9 同一オブジェクト転送の禁止

- `copy_rect` / `draw` の転送元・転送先が同一オブジェクトの場合は
  `DXRubyError` を送出します（オリジナル通り）。

### 3.10 dxruby_gl 拡張（オリジナルにない API）

- `Image.new(filename)` / `Image.new(w, h, filename)`、
  `get_pixel` / `set_pixel`（整数系ピクセル操作）は
  dxruby_gl 独自の拡張です。`doc/Image.md` には含まれません。

### 3.11 フォントサイズの対応

- サイズ換算は GDI セル高セマンティクス（正の `lfHeight`＝`tmHeight`）に
  合わせています。セル高・`tmAscent` には OS/2 `usWinAscent`＋
  `usWinDescent` を優先し、ない場合は hhea 上昇部−下降部
  （外部レディングを除く）を使います。
- 既定フォント（名前省略時）は dxruby と同じ `MS Pゴシック` です
  （`msgothic.ttc` の P-variant フェイスを選択）。
  GDI ヒンティングは再現しないため、一部グリフの幅・送りに ±1〜2px の
  差が出ます（例：`Arial` の `d`）。
- `MS Pゴシック` / `MS ゴシック` では GDI 真値（`GetGlyphOutlineW`）と
  一致することを確認済み（例：`H` size 24 で `13x17`・原点・送り・上端
  位置まで一致、`d` size 18 は幅のみ 1px 差）。
- TTC 指定時は要求名に合うフェイスを選択します
  （例：`MS Pゴシック`→`MS PGothic`フェイス。`MS ゴシック`とのP variant
  対応を含む）。既定フォント解決時は該当なしの場合に先頭フェイスに
  フォールバックします。明示名では一致するフェイスがない候補を
  スキップして次候補を試し、最終的に §4.3 の既定フォントに
  フォールバックします。
- `Image#effect_image_font` の入力は白文字・透明背景のグリフ画像を想定
  しています。不透明背景の画像に適用すると全面が置換されて文字が
  見えなくなるため、`test/interactive/test_image_interactive.rb` の該当ページでは
  透明背景の入力を別パネルで表示しています。

### 3.12 dispose 後の使用禁止

- `dispose` 後の問合せ・命令（`width`／`height`／`get_pixel`／`set_pixel`／
  `save`／描画系／二重 `dispose` を含む）は `DXRubyError`
  （`"disposed Image"`）を送出します。`disposed?` 自体は例外を送出しません。
  `slice`／`flush`／`change_hls` の生成失敗時も `nil` ではなく例外です。

## 4. Font

`Font` モジュールは `doc/Font.md` に準拠します。
バックエンドは `stb_truetype` による自前ラスタライズであり、オリジナル
dxruby（GDI `CreateFontIndirect`＋`D3DXCreateFontIndirect`）とは
フォント選択・メトリクス・描画のいずれも厳密には一致しません。
下記は意図的な差異と近似の内容です。

### 4.1 ラスタライズ方式

- GDI ヒンティング・ClearType・D3DX のフィルタ処理は再現しません。
  アンチエイリアスは `stbtt_MakeCodepointBitmap` の 8bit カバレッジです。
- このためグリフの幅・送り・原点に ±1〜2px の差が出ます
  （§3.11 の Image 側の確認例と同様）。
- グリフビットマップは `Font` オブジェクト単位でキャッシュします
  （AA／非AA の2系統）。
- 改行文字（`\r`／`\n`）は描画時も無視されます（幅計算・`info` と同様）。
  `.notdef` の豆腐文字は表示されません。

### 4.2 サイズ換算（`auto_fitting`）

- `auto_fitting=false`（既定）は GDI の正の `lfHeight`
  （セル高＝`tmHeight`、外部レディングを除く）に合わせ、
  `size / セル高` をスケールとします。セル高は OS/2
  `usWinAscent＋usWinDescent` を優先し、取得できない場合は
  hhea 上昇部−下降部を使います。
- `auto_fitting=true` は `stbtt_ScaleForPixelHeight(size)`
  （文字高＝hhea 上昇部−下降部が `size` になるスケール）を使い、
  余白を除いた部分が指定サイズになるよう補正した近似です。
  オリジナルの負の `lfHeight` と厳密には一致しません。
- `size` の有効範囲は 1〜512 です。範囲外は `DXRubyError`
  （`"invalid font size"`）を送出します。
  `Font.new` の引数個数が 0 または 4 以上も `ArgumentError` です
  （dxruby 本体の `rb_scan_args` 相当）。

### 4.3 既定フォント

- フォント名省略時（`Font.new(size)`／`nil`／`""`）は dxruby と同じ
  `MS Pゴシック` を使用します（`msgothic.ttc` の P-variant フェイスを
  名称一致で選択。§3.11 参照）。
  ロケールを考慮した OS 標準フォントの検出
  （`ext/dxruby_gl/system_font.*`：Windows はメッセージフォント名を
  レジストリ解決、macOS は CoreText、Linux は fontconfig）も行い、
  Windows ではハードコード済み候補の後ろの最終手段に、
  Mac／Linux ではハードコード済み候補より先に試します。
  Windows の既定（`MS Pゴシック`）は変わりません。
  Mac／Linux の日本語ロケールではヒラギノ／Noto CJK 等が選ばれるため、
  Latin 専用フォントによる豆腐文字を回避できます。
- 和文名エイリアス（`ＭＳ 明朝`→`msmincho.ttc`、
  `ＭＳ ゴシック`／`ＭＳ Ｐゴシック`→`msgothic.ttc`、
  `メイリオ`／`Meiryo`→`meiryo.ttc`、
  `游ゴシック`／`Yu Gothic`→`YuGothM.ttc`、
  `Yu Gothic UI`→`YuGothM.ttc` face 1、
  `Meiryo UI`→`meiryo.ttc` face 2、
  `MS UI Gothic`→`msgothic.ttc` face 1 等）に対応します。
  上記以外は `C:/Windows/Fonts/<名前>.ttf/.ttc/.otf` を順に試し、
  さらに Fonts レジストリで一致するファミリ名を探します。
  いずれも見つからなければ警告（`warn`）を出した上で既定フォント
  （名前省略時と同一の解決順＝`MS Pゴシック`相当）にフォールバックします
  （DirectWrite のシステムフォールバック相当）。
  存在しない名前を指定しても dxruby 本体同様に例外にはなりません。
  フォールバック後は `Font#name` で実際の書体名を取得できます
  （`Font#fontname` は指定名を返します）。
- Mac / Linux ではフォント名の直接パス指定か、一般的な
  システムパス（DejaVu／Liberation／Helvetica／Arial）を使用します。
  名前解決できない場合も警告の上で既定フォントにフォールバックします
  （`Font.install` で登録した名前は警告なく使用できます）。

### 4.4 TTC のフェイス選択

- TTC 指定時は要求名に合うフェイスを名称一致で選択します
  （P-variant の区別、太さ（OS/2 `usWeightClass`）と斜体の一致を含む。
  例：`MS Pゴシック`→`MS PGothic` フェイス、
  `Yu Gothic UI`（weight 400）→`YuGothM.ttc` face 1）。
  明示名で一致するフェイスがない候補はスキップして次候補を試します
  （既定フォント解決時は従来通り先頭フェイスにフォールバックします）。
- OS 標準フォント（§4.3、Windows）もファイル＋フェイス番号で解決します
  （例：メッセージフォント `Yu Gothic UI`→`YuGothM.ttc` face 1）。
  macOS／Linux の `.ttc` は face 0 のままです。

### 4.5 太字・斜体（`:weight`／`:italic`）

- `stb_truetype` には太字・斜体フェイスがないため疑似処理です。
  - `weight >= 700`：ビットマップを右方向に 1px 膨張
    （dilate）し、送り幅と `get_width` に +1px/文字を加算します。
    400〜699 では描画上の差はありません。
  - `italic=true`：slant 0.2 のシアー変形でビットマップを傾けます。
    送り幅は変えません。
- `weight`／`italic`／`auto_fitting` の参照は生成時に渡した
  元の値（`bool`／`Integer`、`false` が既定）を返します
  （dxruby 本体と同義）。`option` のキーはシンボル・文字列の
  両方を受け付けます（本体はシンボルのみ。dxruby_gl の拡張）。

### 4.6 `Font.install`

- Windows の `AddFontResourceEx` による一時インストールではなく、
  ファイルパスの登録（存在確認＋ `stbtt_InitFont` による妥当性検証）です。
  TTC は全フェイスを検証し、ファイル内のファミリ名での解決にも対応します
  （例：`YuGothB.ttc` 登録後の `Yu Gothic UI Bold`）。
  登録済みパスは `Font.new` の名前解決（ベース名／ステム／ファイル内
  ファミリ名の一致）で優先的に使用されます。
  なお既定フォント（名前省略時）および未知名のフォールバック先には
  影響しません（DXRuby 本体と同義）。
- 戻り値は新規登録したファイルのベース名配列です
  （本体は列挙フォントのフェイス名配列の差分を返すため、
  要素の内容が異なります）。
  重複登録は `[]`、存在しない・不正なファイルは `DXRubyError`
  （`"Font install error - Font_install"`）です。
- `mmm|pfb|pfm` 形式（`|` 区切り）は各部分を個別に登録します。
  Type1 グリフ自体の描画には対応していません。
- `Font.default=` に `Font` 以外を渡すと `TypeError` です
  （オリジナルは無検査で受け付けます。dxruby_gl の拡張）。
- 登録はプロセス内のみ有効で、システムへのインストールは行いません。
  生成済み `Font` には影響しません（生成後に `install` しても
  既存オブジェクトの書体は変わりません）。

### 4.7 `Font#name`

- GDI の `GetTextFace` ではなく、TTF／OTF の name テーブルから
  取得したファミリ名（取得できない場合はファイルのステム）を返します。
  表記（`MS PGothic` 等の ASCII 名）が本体と異なる場合があります。

### 4.8 `Font#info`

- Windows の `GetGlyphOutlineW`／`TEXTMETRIC` 値の近似です。
  `stbtt_GetCodepointBitmapBox`（blackbox・原点）、
  `stbtt_GetCodepointHMetrics`（送り）、VMetrics＋OS/2（ascent／descent）
  から 7 値を算出します。ピクセル完全一致は保証しません。
- 対象は渡された文字列の**先頭の1文字**のみです（本体と同義）。
  dxruby_gl では先頭の改行（`\r`／`\n`）を読み飛ばします
  （本体にない拡張です）。
  空文字列は `DXRubyError`（`"String is empty - info"`）です。

### 4.9 `Font#get_width`

- UTF-8 文字列の送り幅＋カーニングの合計です（本体と同義）。
  改行文字（`\r`／`\n`）は無視されます。
- `getWidth` は `get_width` のエイリアスです（本体と同義）。

### 4.10 `dispose`／`disposed?`

- `dispose` 後の `size`／`get_width`／`fontname`／`name`／`italic`／
  `weight`／`auto_fitting`／`info` 呼び出しは `DXRubyError`
  （`"disposed Font"`）を送出します（本体と同義）。
  `disposed?` 自体は例外を送出しません。
  二重 `dispose` も `DXRubyError` です。

### 4.11 GL コンテキスト

- `Font.new` は内部で `Window` を自動生成します
  （`Window._ensure_initialized`）。ウィンドウなしでの単体テストは
  API 形状の確認に留め、生成・描画の検証は
  `test/interactive/test_font_interactive.rb`（要ウィンドウ）で行います。
  詳細は `test/README.md` を参照。

### 4.12 dxruby_gl 拡張（オリジナルにない API）

- `Font.new(font_name, size, option={})` の引数順も受け付けます
  （後方互換のための拡張。`doc/Font.md` には含まれません）。

## 5. Sprite

`Sprite` モジュールは `doc/Sprite.md` に準拠します。
下記はオリジナル dxruby との意図的な差異です。

### 5.1 シェーダ連携

- `shader` / `shader=` に対応しています（既定 `nil`）。
  設定時は `draw_ex`（`:shader` 付き）経由で描画します。
  `param_hash` には `:shader` キーを含みます。
  `shader` に `Shader` 以外を設定した場合は描画時に `TypeError` です
  （オリジナルと同義）。

### 5.2 画像なし描画の扱い

- `doc/Sprite.md` は「`image` が `nil` のまま `Sprite#draw` を呼ぶと
  例外が発生する」と記載していますが、オリジナル C 実装
  （`Sprite_internal_draw`）は描画を黙ってスキップします。
  dxruby_gl もオリジナルに合わせてスキップします（例外なし）。

### 5.3 回転・拡縮時の衝突判定の近似

- 回転した矩形が絡む衝突判定は厳密な OBB（有向境界ボックス）で行います。
  回転矩形同士は回転後の四角形による SAT 判定のため、
  オリジナルと同等に厳密です。
- X/Y で異なる拡縮をかけた円は平均拡縮率の半径で近似します
  （真の楕円判定ではありません）。等倍・等方拡縮・点・三角形は
  オリジナルと同等の厳密判定です。
- 上記以外（`collision_sync=false` 時の無変形判定を含む）は
  オリジナルと同等のふるまいです。

### 5.4 RenderTarget を画像にした場合の制限

- `Sprite#image=` に `RenderTarget` を渡せますが、描画は等倍ブリット
  のみです（回転・拡縮・アルファ・合成は適用されません）。
  衝突判定（画像矩形フォールバック・`center_x`/`center_y` 既定値）は
  RT の幅・高さで正常に動作します。

### 5.4.1 image / target に指定できる型

- `image` は `nil`・`Image`・`RenderTarget`、`target` は `nil`・`Window`・
  `RenderTarget` のみ指定できます。それ以外（`target` に `Image`、
  `image` に `Font` など）を指定すると、`Sprite.new`・`draw`・衝突判定などで
  ネイティブに反映する時点で `TypeError` を送出します。
  代入（`image=` / `target=`）の時点では検査しません。

### 5.5 dispose 後の使用禁止

- `dispose` は dxruby_gl 独自の拡張です（オリジナルに `Sprite#dispose`
  はありません）。`dispose` 後の命令（`draw`／`update`／`vanish`／
  `set_collision` 系／`collision=`／`sync_to_native`／二重 `dispose`）は
  `DXRubyError`（`"disposed Sprite"`）を送出します。
- 問合せは送出しません：`disposed?` は真、`vanished?` は真を返します。
  破棄済みスプライトは `Sprite.update`／`draw`／`clean`／衝突判定では
  自動的に除外されます（`vanished` 扱い）。

### 5.6 dxruby_gl 拡張（オリジナルにない API）

- `Sprite.new(option_hash)`（キーワード風ハッシュ引数）、
  `set_collision` / `set_collision_default` / `collide?` / `dispose` は
  dxruby_gl 独自の拡張です。`doc/Sprite.md` には含まれません。
- `set_collision` / `set_collision_default` で直接設定した形状は一時的な
  ものです。次の同期（`draw`・衝突判定など）で `collision` 属性の形状に
  戻ります。判定に使う形状は `collision=` で指定してください。
- `collision` に配列の配列（多形状）を指定し、その中に要素数が 2/3/4/6
  以外の形状があると、`collision=` の時点で `ArgumentError` を送出します
  （単一形状の場合と同じ）。`collision` 配列をその場で書き換えた場合も
  次の判定に反映されます。
- `Sprite.update` は各スプライトの `update` 呼び出し後にネイティブへ
  状態を同期します（描画・判定が常に最新になるための拡張。
  見た目のふるまいはオリジナルと同じです）。

### 5.7 DXRUBY15 限定 API（既定ビルドの対象外）

- `Sprite#xy` / `xy=` / `xyz` / `xyz=` はオリジナルの既定ビルドには
  存在せず、`DXRUBY15` 定義時のみ有効な API のため、
  dxruby_gl では未実装です（対応予定はありません）。

## 6. Sound

`Sound` モジュールは `doc/Sound.md` に準拠します。
バックエンドは `miniaudio` によるデコード＋再生であり、オリジナル
dxruby（DirectMusic／DirectSound ベース）とは方式が異なります。
下記は意図的な差異と近似の内容です。

### 6.1 対応形式

- `doc/Sound.md` は `.mid`（BGM用）と `.wav`（効果音用）を記載しますが、
  dxruby_gl は `miniaudio` が読める形式（wav／ogg／mp3／flac 等）を
  受け付けます。拡張子による判定は行いません（`.mid` 系を除く）。
- `.mid`／`.midi` および `load_from_memory` の `TYPE_MIDI` は
  TinySoundFont による実音再生です。ロード時は MIDI の解析のみ行い、
  音声は `play` ごとにリアルタイム合成します（ストリーミング再生。
  合成には同梱 SoundFont `lib/dxruby_gl/GeneralUser-GS.sf2` を使用。
  `Sound.soundfont_path=` で変更可）。
  `playing?`・重ね再生・ループ・`set_volume`／パン／周波数は
  いずれも動作します。
  不正な MIDI バイトのロードは `DXRubyError` です（オリジナルと同義）。
- `load_from_memory` の `type` に `TYPE_MIDI` / `TYPE_WAV` 以外を
  渡すと `ArgumentError` です（オリジナルは MIDI 以外すべてを
  WAV として扱います。dxruby_gl の厳格化）。
- 存在しない・壊れたファイルのロード（`new`／`load_from_memory`）は
  `DXRubyError`（`"Load error - LoadObjectFromFile"`）を送出します
  （オリジナルと同義）。

### 6.2 同時再生・ループ

- `play` は同時にいくつでも再生できます。各呼び出しで声（voice）を
  生成するポリフォニック実装です（オリジナルと同義）。
  `stop` は全ての声を停止します。
- `loop_count`: `1`＝1回、その他の値は無限ループとして扱います
  （有限回 N＞1 の厳密な回数停止は未対応）。
  既定値は wav 等＝`1`、MIDI＝`-1` です
  （オリジナルと同じ既定値）。
- `start`／`loop_start`／`loop_end` の単位はオリジナルでは MIDI tick
  （4分音符＝768）ですが、dxruby_gl ではミリ秒として近似します。
  再生開始時は `start` の位置へシークします（`start` の変更は次回
  `play` から反映されます）。
  MIDI では部分区間ループ（`loop_start`〜`loop_end` の往復。
  回数消化後は `loop_end` 以降を最後まで再生）も再現します。
  WAV 等では全体ループになり、`loop_end` は保持のみ行います。
  また `loop_start=` / `loop_end=` は WAV データに対しても例外なく
  受け付けます（オリジナルは WAV 時に `DXRubyError` を送出します）。

### 6.3 音量・パン・周波数

- `set_volume(volume, time=0)` の `volume` は 0〜255
  （255＝0dB 最大、0＝-96dB、既定値 230）です。
  範囲外は 0〜255 に丸めます（オリジナルは上限 255 のみ丸め、
  下限は丸めません。dxruby_gl の拡張）。内部ゲインは dB→線形変換
  （`10^(dB/20)`）で `ma_sound_set_volume` に渡します。
  `time`（ミリ秒）が 1 以上で再生中の声がある場合は
  `ma_sound_set_fade_in_milliseconds` によるフェードを行います。
  miniaudio は基準音量×フェーダを乗算するため、フェード時は基準音量を
  目標値に先行設定しフェーダを相対指定します（無音からのフェードインや
  終了レベルの正確性のため）。
- `pan`／`pan=` は -10000〜+10000 の整数です
  （-10000＝左、+10000＝右）。内部では `/10000.0` の float に変換します。
- `frequency`／`frequency=` は Hz の整数です。既定値は音源の
  サンプルレート（取得できない場合は 44100）です。
  内部では `freq / baseRate` の pitch 比に変換します。
  `frequency=` に 0 以下を渡すと `DXRubyError` です。

### 6.4 dispose 後の使用禁止

- `dispose` 後の各メソッド呼び出しは `DXRubyError`
  （`"disposed Sound"`）を送出します（オリジナルと同義）。
  二重 `dispose` も同様です。`disposed?` 自体は例外を送出しません。
- `play`／`stop`／`set_volume` 等は `self` を返します
  （オリジナルと同義）。`start=` 等の `=` 系メソッドの定義上の戻り値は
  代入値です（オリジナルは `self` を返します）。
  ただし通常の `obj.x = v` 式の値は Ruby の仕様上つねに `v` のため、
  `send(:start=)` 等で戻り値を直接取る場合を除き差は現れません。

### 6.5 camelCase 別名・定数

- `loadFromMemory`／`setVolume`／`loopStart=`／`loopEnd=`／
  `loopCount=` はオリジナルと同じ別名です。
- `TYPE_MIDI=0`／`TYPE_WAV=1`、`WAVE_RECT=0`／`WAVE_SIN=1`／
  `WAVE_SAW=2`／`WAVE_TRI=3` はオリジナルと同値です。
  （旧 dxruby_gl の `WAVE_SIN=0`／`WAVE_RECT=1` の入れ替わりは
  本対応で修正しました）。

### 6.6 dxruby_gl 拡張（オリジナルにない API）

- `Sound#playing?`、`Sound#start`／`loop_start`／`loop_end`／
  `loop_count` の参照（getter）は dxruby_gl 独自の拡張です。
  `doc/Sound.md` には含まれません。
- 旧 dxruby_gl 拡張の `Sound#volume`／`volume=`（0.0〜1.0 float）および
  `Sound#loop=`（真偽値）は廃止しました。`set_volume`／`loop_count=`
  を使用してください。

## 7. SoundEffect

`SoundEffect` モジュールは `doc/SoundEffect.md` に準拠します。
波形合成はオリジナル DXRuby（DirectSound バッファ）から miniaudio
（`ma_audio_buffer`＋`ma_sound`）への移植であり、下記は意図的な差異と
近似の内容です。

### 7.1 波形生成

- `new(time, wave_type=WAVE_RECT, resolution=1000)`／
  `add(wave_type=WAVE_RECT, resolution=1000)` の波形・呼出 schedule・
  クリップ（周波数 20〜22050Hz、ボリューム 0〜255、duty 0〜1 既定 0.5）・
  加算合成の飽和（±32767）はオリジナルと同一です。
  バッファは 44100Hz 16bit モノラルで、`time` ミリ秒分の
  `44100 * time / 1000` サンプルを確保します。
- ブロックの戻り値は `[周波数, ボリューム]` または
  `[周波数, ボリューム, デューティー比]` です（3要素目はオリジナル同様、
  主に矩形波の duty 指定に使用）。
- ブロックが配列以外を返した場合は `TypeError` です
  （オリジナルの `"invalid value"` 相当）。
- `time` は `Integer` のみ受け付けます（`Float` 等は `TypeError`）。
  `time <= 0`・`resolution <= 0` は `DXRubyError` です
  （オリジナルは同条件で異常終了し得るため、例外化しています）。
  `resolution > 44100` は 44100 に丸めます（オリジナルと同義）。
  未知の `wave_type` 整数値は矩形波として扱います（同義）。
- ブロックなしの生成・合成は `LocalJumpError`（`"no block given"`）です。
- `new` に引数なし・4引数以上・数値でも文字列でもない第1引数を
  渡した場合は `ArgumentError` です。

### 7.2 再生・停止・保存・配列化

- `play` はオブジェクト内の単一発声を頭出しから再開します
  （同時再生はオブジェクトを分けて行います。オリジナルと同義）。
  `play(loop)` の引数はオリジナル互換です（真値でループ再生）。
  `stop` は再生を止めます。どちらも `self` を返します。
- `save(path)` は PCM データを WAV 形式で保存し、`self` を返します。
  保存失敗時は `DXRubyError` です。
- `to_a` は PCM を -1.0〜1.0 の `Float` 配列で返します
  （負値は `/32768`、非負値は `/32767`。原典 DXRUBY15 と同義）。
  オリジナルでは `DXRUBY15` 定義時のみ提供されますが、
  dxruby_gl では常時提供します。
- `dispose` 後の `play`／`stop`／`add`／`save`／`to_a`／
  `volume`／`volume=`／`pan`／`pan=`／`frequency`／`frequency=` 呼び出しは
  `DXRubyError`（`"disposed SoundEffect"`）です。二重 `dispose` も同様です。
  `disposed?` 自体は例外を送出しません。`playing?` は破棄後も例外でなく
  `false` を返します。

### 7.3 dxruby_gl 拡張（オリジナルにない API）

- `SoundEffect.new(filename)` のファイル読込、`volume`／`volume=`／
  `pan`／`pan=`／`frequency`／`frequency=`／`playing?` は
  dxruby_gl 独自の拡張です。`doc/SoundEffect.md` には含まれません。
- ファイル読込時は音源を PCM（s16／mono／44100Hz 変換）へデコードして
  保持するため、`add`／`save`／`to_a`／`play(loop)` は生成品と
  同一に動作します。対応形式は `miniaudio` が読める形式です
  （wav／ogg／mp3／flac 等）。
- `SoundEffect.new(array)` の配列直渡し形式（原典 DXRUBY15 のみ）は
  未実装です（`doc/SoundEffect.md` の対象外）。

## 8. RenderTarget

`RenderTarget` は `doc/RenderTarget.md` に準拠します。

### 8.1 Shader

- `Shader`／`Shader::Core` は GLSL バックエンドで動作します
  （DXRuby の HLSL ではなく素の GLSL フラグメントを受け取ります。
  頂点シェーダは共通で、`vTexCoord`／`vColor` 入力と
  `uniform sampler2D tex0`（描画元、unit 0 自動バインド）を提供します）。
- `technique` 名は API 互換のため保持されますが、描画は常に単一
  プログラムです（複数 technique／pass の切替・順次実行なし）。
- `Shader::Core.new` の第3引数（dxruby_gl 拡張）でサンプラー状態を
  指定できます（`:wrap_u`／`:wrap_v`＝`:clamp`／`:repeat`／`:border`、
  `:filter`＝`:linear`／`:nearest`）。
- 対応範囲は `Window.draw_shader`／`RenderTarget#draw_shader`、
  `Window.draw_ex`／`RenderTarget#draw_ex` の `:shader` オプション、
  `Sprite#shader` です。`draw_ex` の `:color` はシェーダ描画時も
  ティント（`vColor`）として適用されます（dxruby_gl 拡張）。

### 8.2 Shader の制約（実装上の制限）

以下は `Shader`／`Shader::Core` の実装上の制約です。
いずれも現バージョンの仕様とし、将来緩和する場合は本節を更新します。

- 言語とシェーダ形式
  - フラグメントシェーダのみ受け付けます（GLSL 330 core）。
    頂点・ジオメトリ・テッセレーションシェーダの持込はできません。
    頂点シェーダは共通固定です。
  - ソース内に `#version` がない場合のみ `#version 330 core` を
    先頭に自動付与します（コメント中の `#version` 文字列にも反応します）。
  - フラグメント側の必須インターフェースは以下です。
    宣言が欠けているとリンクエラーになります。
    - `in vec2 vTexCoord;`（描画元のテクスチャ座標）
    - `in vec4 vColor;`（頂点色。`draw_shader` では白、
      `draw_ex` では `:color` ティント＋`:alpha`）
    - `out vec4 FragColor;`
    - `uniform sampler2D tex0;`（描画元画像。unit 0 に自動バインド）
  - HLSL（`texture`／`sampler_state`／`technique`／`pass`／
    `compile ps_2_0` 等）は解釈しません。そのまま渡すと
    コンパイルエラーになります。

- technique／pass
  - `technique` 名は保持のみで、描画は常に単一プログラムです。
    複数 technique の切替・複数 pass の順次実行はありません。
  - 存在しない technique 名を指定してもエラーになりません（無視されます）。
  - `Shader#technique=` は `String` のみ受け付けます（`Symbol` は
    `TypeError`）。`Shader.new` の第2引数は `String`／`Symbol`／`nil` 可で、
    渡した型のまま保持されます。

- パラメータ数の上限
  - 1つの `Core` が持てるパラメータは最大8個です
    （`SHADER_MAX_PARAMS`）。超過時は `DXRubyError` です。
  - `:int`／`:float` の配列値は最大16要素です
    （`SHADER_MAX_ARR`）。超過時は `DXRubyError` です。
  - パラメータ名は最大63文字です（NUL 終端込み64バイト）。
    重複名・空名は `DXRubyError` です。
  - `:int` は1〜4要素で `ivec1`〜`ivec4` 相当、
    5要素以上で `uniform int name[N]` 形式の宣言が必要です。
    `:float` も同様（1〜4要素は `vec1`〜`vec4` 相当、
    5要素以上は `uniform float name[N]` が必要です）。
  - `Matrix` は必ず `mat4`（16要素・row-major→column-major 変換済み）、
    `Vector` は必ず `vec4` として渡ります。
    `bool` 型 uniform には対応していません。

- 未設定・最適化除去された uniform の扱い
  - 値を設定しなかったパラメータは GLSL の既定値（0等）のままです。
    特に未設定の `:texture` 型は unit 0 を指すため、
    `tex0` と同じ絵がサンプリングされます。
  - シェーダ内で未使用のため最適化で除去された uniform への設定は
    黙って無視されます（エラーになりません）。

- 描画経路の固定仕様
  - `draw_shader` には `:alpha`／`:blend` がなく、
    常に不透明・通常合成で描画されます。
  - `draw_ex` の `:shader` 付き描画では `:angle`／`:scale_x`／`:scale_y`／
    `:center_x`／`:center_y`／`:alpha`／`:blend`／`:color` を適用します。
    変形計算式は通常の `draw_ex`（`DrawTexturedQuadEx`）と同一です。
  - 追加の `:texture` パラメータは宣言順に unit 1〜へバインドされます
    （`tex0` は常に unit 0）。
  - サンプラー状態（`:wrap_u`／`:wrap_v`／`:filter`）は
    その描画でバインドする全テクスチャ（`tex0`＋追加分）に適用され、
    描画後に `clamp`／`linear` へ復元されます。
    `:border` 時の境界色は透明黒固定です。
  - 描画元・追加テクスチャに `RenderTarget` を渡した場合、
    描画予約が残っていれば先に自動レンダリング（flush）されます。
  - `slice`／共有ビュー画像を描画元にした場合、`vTexCoord` は
    サブ矩形の UV がそのまま渡ります（0.0〜1.0全体にはなりません。
    `doc/Image.md` の注意と同様）。

- 遅延描画とスナップショット意味論
  - `draw_shader`／`:shader` 付き `draw_ex` は遅延描画キューに積まれ、
    `z` 順にソートされて描画されます。
  - uniform 値は描画予約時点で複写（スナップショット）されます。
    予約後に `Shader` の値を変更しても、予約済みの描画には反映されません。
  - 描画予約時または描画実行時に `dispose` 済みの `Image`／`RenderTarget`
    を指す予約や、描画先と描画元が同一 `RenderTarget` の予約は、
    エラーにせず黙ってスキップされます。

- エラーとコンテキスト
  - コンパイル／リンク失敗時はドライバのログ付き `DXRubyError` になります。
    ログは4096文字で打ち切られます。
  - `Shader::Core.new` は GL コンテキストを要求するため、
    初回呼び出し時に `Window` が自動生成されます。
    ウィンドウ不要の単体テストでは `Core` を生成しないでください
    （`test/unit/test_shader_unit.rb` は形状・引数検証のみ、
    生成・描画・ピクセル検証は `test/interactive/test_shader_interactive.rb` が担当）。

### 8.3 フォント描画

- `draw_font(x, y, string, font, option={})` は doc 厳密仕様のみ対応し、
  旧形式（`color` / `z` の第5・第6引数）は `TypeError` です。
- `option` のうち有効なのは `:color` と `:z` のみです
  （`Window.draw_font` と同様。拡縮・回転系は無視）。
- `draw_font_ex` は `:color` / `:z` / `:edge` / `:edge_width` /
  `:edge_color` / `:shadow` / `:shadow_x` / `:shadow_y` /
  `:shadow_color` に対応し、拡縮・回転系は無視します
  （`Window.draw_font_ex` と同様）。

### 8.4 draw_ex / draw_morph

- `draw_ex` の `:blend` はシンボルと整数の両方を受け付けます。
  `:color` はティントとして適用されます。
- `draw_morph` の `:color` は受け付けますが無視されます
  （`:alpha` / `:blend` / `:dividex` / `:dividey` / `:z` は有効。
  `Window.draw_morph` と同様）。

### 8.5 テクスチャフィルタ

- `min_filter` / `mag_filter` は描画先 RT ごとに保持され、画像・RT ソースの
  通常の GL 描画に反映されます（§2.3 と同様。フォント・シェーダは対象外）。
  camelCase の取得系（`minFilter` / `magFilter`）と設定系
  （`minFilter=` / `magFilter=`）の両方に対応しています
  （オリジナルと同形）。

### 8.6 resize 時の描画予約

- `resize` 後も描画予約は残ります（doc 通り）。
  オリジナル C 実装は予約をクリアしますが、dxruby_gl は doc を優先します。

### 8.6.1 描画予約した RenderTarget を描画前に dispose / resize した場合

- `RenderTarget` を描画元として予約すると（`Window.draw(x, y, rt)`、
  `other_rt.draw(x, y, rt)`、`rt` を画像にした `Sprite#draw` など）、その時点の
  内部テクスチャが予約に記録されます。予約が実際に描画される前
  （`Window.loop` のフレーム終了、または描画先 RenderTarget の `update` より前）に
  描画元を `dispose` または `resize` すると、内部テクスチャが作り直されるため、
  その予約は何も描画されないか、別の画像が描画されることがあります
  （異常終了はしません）。
- 描画元の `dispose` / `resize` は、予約が描画された後（次のフレーム以降）に
  行ってください。`Image` を描画元にした場合はこの制限はありません
  （破棄済みの `Image` の予約は描画されないだけです）。

### 8.7 DXRUBY15 限定 API（既定ビルドの対象外）

- `RenderTarget#regenerate_proc` / `regenerate_proc=`（および camelCase
  `regenerateProc` / `regenerateProc=`）はオリジナルの既定ビルドには
  存在せず、`DXRUBY15` 定義時のみ有効な API のため、
  dxruby_gl では未実装です（対応予定はありません）。

### 8.8 dispose 後の使用禁止

- `dispose` 後の問合せ・命令（`width`／`height`／描画系／二重 `dispose` を
  含む）は `DXRubyError`（`"disposed RenderTarget"`）を送出します。
  `disposed?` 自体は例外を送出しません。描画元に破棄済み画像を渡した
  場合も送出します（`"disposed Image"`／`"disposed RenderTarget"`）。

## 9. Matrix / Vector

`Matrix` / `Vector` は dxruby_gl 内の純 Ruby 実装です。
オリジナル（DXRuby の `ext/dxruby/matrix.c`）との対応は下記の通りです。

### 9.1 クラスメソッド名（両対応）

- オリジナル名（`translation` / `scaling` / `rotation` /
  `rotation_x` / `rotation_y` / `rotation_z` / `projection` /
  `projection_fov` / `projection_ortho` / `look_at` および camelCase の
  `lookAt` / `projectionFov` / `projectionOrtho` /
  `rotationX` / `rotationY` / `rotationZ`）に対応しています。
- dxruby_gl 名（`translate` / `scale` / `rotate_x` / `rotate_y` /
  `rotate_z` / `create_translation` / `create_scale` / `create_rotation` /
  `create_rotation_x` / `create_rotation_y` / `create_rotation_z` /
  `create_projection` / `create_projection_fov` /
  `create_projection_ortho` / `identity`）も引き続き利用可能です。
- `translation` は引数 1〜3 個（既定 `y=0.0, z=0.0`）、
  `scaling` は `create_scale` と同じ既定値（`sy` 省略時は `sx` と同値）です。

### 9.2 Matrix の固定次元

- dxruby_gl の `Matrix` は 4x4 固定です。
  オリジナルの可変次元（0〜4 引数・配列の配列による N×M 行列）には
  対応していません。
- `transpose` / `determinant` / `+` / `-` / `[]` / `[]=` /
  `cofactor` / `minor_determinant` は dxruby_gl 独自の拡張です
  （オリジナルに `determinant` 自体がありません）。
  `doc` には含まれません。

### 9.3 Vector の互換メソッド

- `translate`（1〜4 成分の加算）/ `rotate(angle, center=nil)`（中心指定対応）/
  `rotate_x` / `rotate_y` / `rotate_z` / `angle_to`（および camelCase の
  `rotateX` / `rotateY` / `rotateZ` / `angleTo`）/ `==` に対応しています
  （オリジナルと同義。`==` は `Vector` 以外との比較で `false` を返します。
  オリジナルは型エラーを送出します）。
- `Vector.cross_product` / `dot_product`（および `crossProduct` /
  `dotProduct`）はオリジナルと同義（内積・外積）です。

### 9.4 Vector の意味差（仕様）

- `v1 * v2`（`Vector` 同士の `*`）は内積の `Float` を返します。
  オリジナルは要素毎積の `Vector` を返すため、結果の型が異なります。
  内積が必要な場合は `dot_product` / `dot` を使ってください。
- `normalize` / `length` は x・y・z の 3 成分基準です
  （オリジナルは w を含む 4 成分基準）。
  w を含む長さが必要な場合は `length4` を使ってください
  （dxruby_gl の拡張）。
- `size` は整数 `4` を返します
  （オリジナルは要素数の `Float` を返します）。
- `to_s` は `"Vector(...)"` 形式の 4 成分固定表示です
  （オリジナルは `"size = N (...)"` 形式）。
  `to_a` はつねに 4 要素配列です（オリジナルは要素数分）。
- `x=` / `y=` / `z=` / `w=` / `[]` / `[]=` / `dot` / `cross` /
  `length` / `length4` は dxruby_gl 独自の拡張です
  （オリジナルは `x` / `y` / `z` / `w` の getter のみ持ちます）。
  `doc` には含まれません。
