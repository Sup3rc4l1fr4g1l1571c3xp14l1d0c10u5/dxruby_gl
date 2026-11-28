# `module Window`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::Window` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「2. Window」を参照してください。

## Description
- ウィンドウ生成、グラフィック描画、画面更新を扱います。
## Module Methods
### `Window.loop(close_cancel=false){ }`

#### Description

- メインループとして渡されたブロックを実行し続けます。
- デフォルト設定ではウィンドウ(640*480pixel)が作られ、閉じられたら終了します。
- このループは秒間60回実行(60FPS)になるよう、待ち時間が自動調整されます。
- 引数のclose_cancelはtrueにするとユーザのウィンドウを閉じる操作で閉じられなくなります。Input.requested_close?と合わせて処理することで間違った操作で閉じられてしまうことを防ぐことができます。

#### Parameters

- `close_cancel`: `bool`
  - ユーザのウィンドウ閉じる操作で閉じなくする場合true

#### Returns

- `bool`

### `Window.close`

#### Description

- ウィンドウを明示的に閉じます。閉じるとWindow.loopがそのフレームで終了します。

### `Window.created?`

#### Description

- ウィンドウが開いている場合にtrueを返します。

#### Returns

- `bool`

### `Window.closed?`

#### Description

- ウィンドウが閉じられている場合にtrueを返します。

#### Returns

- `bool`

### `Window.draw(x, y, image, z=0)`

#### Description

- 単純描画をします。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_scale(x, y, image, scale_x, scale_y, center_x=nil, center_y=nil, z=0)`

#### Description

- 縦、横の拡大率を指定して描画します。
- 具体例はTIPSを参照してください。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `scale_x`: `Float`
  - X方向の拡大率。1が等倍、-1で上下反転します。
- `scale_y`: `Float`
  - Y方向の拡大率。1が等倍、-1で左右反転します。
- `center_x`: `Integer`
  - 画像の拡大中心とするX座標。nilの場合は画像中央になります。
- `center_y`: `Integer`
  - 画像の拡大中心とするY座標。nilの場合は画像中央になります。
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_rot(x, y, image, angle, center_x=nil, center_y=nil, z=0)`

#### Description

- 回転角度と中心を指定して描画します。
- 具体例はTIPSを参照してください。
- center_x/center_y省略時は画像の中心を原点として回転します。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `angle`: `Integer`
  - 回転角度。0を基準として時計回りに360で一周します。
- `center_x`: `Integer`
  - 画像の回転中心とするX座標
- `center_y`: `Integer`
  - 画像の回転中心とするY座標
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_alpha(x, y, image, alpha, z=0)`

#### Description

- アルファ値を指定して描画します。
- 具体例はTIPSを参照してください。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `alpha`: `Integer`
  - アルファ値。範囲は0(完全に透明)から255(完全に不透明)までです。
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_add(x, y, image, z=0)`

#### Description

- 加算合成描画をします。
- 具体例はTIPSを参照してください。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_sub(x, y, image, z=0)`

#### Description

- 減算合成描画をします。
- 具体例はTIPSを参照してください。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_shader(x, y, image, shader, z=0)`

#### Description

- シェーダ処理を適用して描画します。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `shader`: `Shader`
  - 適用するShaderオブジェクト
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

#### See Also

- `Shader`

### `Window.draw_ex(x, y, image, option={})`

#### Description

- 拡縮、回転、半透明、加算合成を一括指定して描画します。
- 具体例はTIPSを参照してください。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `option`: `Hash`
  - オプション
    - `:scale_x`: `Float` (default: 1)
      - 横の拡大率
    - `:scale_y`: `Float` (default: 1)
      - 縦の拡大率
    - `:center_x`: `Integer` (default: nil)
      - 回転、拡大の中心X座標。nilで画像の中心になります。
    - `:center_y`: `Integer` (default: nil)
      - 回転、拡大の中心Y座標。nilで画像の中心になります。
    - `:alpha`: `Integer` (default: 255)
      - アルファ値(0～255)
    - `:blend`: `Symbol` (default: :alpha)
      - :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:color`: `Array` (default: [255,255,255])
      - RGB色配列
    - `:angle`: `Integer` (default: 0)
      - 360度系で画像の回転角度を指定します。拡大率と同時に指定した場合は拡大率が先に適用されます。
    - `:z`: `Integer|Float` (default: 0)
      - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_font(x, y, string, font, option={})`

#### Description

- DirectX APIで文字を描画します。単純文字描画であるため、描画は高速です。
- 改行文字が有効となります。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `string`: `String`
  - 描画する文字列
- `font`: `Font`
  - フォントオブジェクト
- `option`: `Hash`
  - オプション
    - `:scale_x`: `Float` (default: 1)
      - 横の拡大率
    - `:scale_y`: `Float` (default: 1)
      - 縦の拡大率
    - `:center_x`: `Integer` (default: nil)
      - 回転、拡大の中心X座標。nilで画像の中心になります。
    - `:center_y`: `Integer` (default: nil)
      - 回転、拡大の中心Y座標。nilで画像の中心になります。
    - `:alpha`: `Integer` (default: 255)
      - アルファ値(0～255)
    - `:blend`: `Symbol` (default: :alpha)
      - :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:color`: `Array` (default: [255,255,255])
      - RGB色配列
    - `:angle`: `Integer` (default: 0)
      - 360度系で画像の回転角度を指定します。拡大率と同時に指定した場合は拡大率が先に適用されます。
    - `:z`: `Integer|Float` (default: 0)
      - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

#### See Also

- `Window.draw_font_ex`
- `Image#draw_font`
- `Image#draw_font_ex`

### `Window.draw_font_ex(x, y, string, font, option={})`

#### Description

- 内部でImageオブジェクトを生成、Image#draw_font_exを呼び出して描画し、それを画面にWindow.draw_exで描画することで高品質な文字描画を行います。
- 改行文字は無視されます。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `string`: `String`
  - 描画する文字列
- `font`: `Font`
  - フォントオブジェクト
- `option`: `Hash`
  - オプション
    - `:scale_x`: `Float` (default: 1)
      - 横の拡大率
    - `:scale_y`: `Float` (default: 1)
      - 縦の拡大率
    - `:center_x`: `Integer` (default: nil)
      - 回転、拡大の中心X座標。nilで画像の中心になります。
    - `:center_y`: `Integer` (default: nil)
      - 回転、拡大の中心Y座標。nilで画像の中心になります。
    - `:alpha`: `Integer` (default: 255)
      - アルファ値(0～255)
    - `:blend`: `Symbol` (default: :alpha)
      - :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:color`: `Array` (default: [255,255,255])
      - RGB色配列
    - `:angle`: `Integer` (default: 0)
      - 360度系で画像の回転角度を指定します。拡大率と同時に指定した場合は拡大率が先に適用されます。
    - `:edge`: `bool` (default: false)
      - 袋文字を描画するかどうか。
    - `:edge_color`: `Array` (default: [0,0,0])
      - 袋文字の枠色をRGBで指定します。
    - `:edge_width`: `Integer` (default: 2)
      - 袋文字の枠の幅を0～の数値で指定します。1で1ピクセルとなります。
    - `:edge_level`: `Integer` (default: 4)
      - 袋文字の枠の濃さを0～の数値で指定します。大きいほど濃くなりますが、幅が大きいほど薄くなります。値の制限はありませんが、目安としては一桁ぐらいが実用範囲でしょう。
    - `:shadow`: `bool` (default: false)
      - 影を描画するかどうかをtrue/falseで指定します。
    - `:shadow_edge`: `bool` (default: false)
      - edgeがtrueの場合に、枠の部分に対して影を付けるかどうかをtrue/falseで指定します。trueで枠の影が描かれます。
    - `:shadow_color`: `Array` (default: [0,0,0])
      - 影の色をRGBで指定します。
    - `:shadow_x`: `Integer` (default: font.size/24+1)
      - 影の位置を相対座標で指定します。+1は1ピクセル右になります。省略するとフォントサイズ/24+1になります。
    - `:shadow_y`: `Integer` (default: font.size/24+1)
      - 影の位置を相対座標で指定します。+1は1ピクセル下になります。省略するとフォントサイズ/24+1になります。
    - `:z`: `Integer|Float` (default: 0)
      - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

#### See Also

- `Window.draw_font`

### `Window.draw_morph(x1, y1, x2, y2, x3, y3, x4, y4, image, option={})`

#### Description

- 4点を自由に指定してimageを描画できます。これを使うと自在に変形した画像を描画することができます。
- ただし、実際にはoptionで指定するdividexとdivideyの数だけ絵を分割して変形しますので、分割数が少ない場合/描画面積が大きい場合に見え方がぎこちなくなることがあります。その場合は分割数を増やしてください。分割数を増やすと描画枚数が増えるのでパフォーマンスは下がります。
- 座標はx1から順に右回りで指定してください。順番が違う場合の描画結果は保証されません。

#### Parameters

- `x1`: `Integer`
  - X1座標
- `y1`: `Integer`
  - Y1座標
- `x2`: `Integer`
  - X2座標
- `y2`: `Integer`
  - Y2座標
- `x3`: `Integer`
  - X3座標
- `y3`: `Integer`
  - Y3座標
- `x4`: `Integer`
  - X4座標
- `y4`: `Integer`
  - Y4座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト
- `option`: `Hash`
  - オプション
    - `:alpha`: `Integer` (default: 255)
      - アルファ値(0～255)
    - `:blend`: `Symbol` (default: :alpha)
      - :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:dividex`: `Integer` (default: 1)
      - 横の分割数を指定します
    - `:dividey`: `Integer` (default: 1)
      - 縦の分割数を指定します
    - `:z`: `Integer|Float` (default: 0)
      - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。
    - `:color`: `Array` (default: [255,255,255])
      - RGB色配列

### `Window.draw_tile(base_x, base_y, map, image_array, start_x, start_y, size_x, size_y, z=0)`

#### Description

- タイルチップと二次元配列を使ってマップ描画をします。
- 画像のサイズはimage_arrの先頭の画像から返します。すべて同じサイズのImageオブジェクトを使用してください。
- マップ配列の長さが要素によって異なる場合の動作は未定義です。長さはすべて一致させてください。
- 描画範囲が上下左右に2次元配列からはみ出した場合、自動的にループします。
- 1枚絵を無限ループさせるという応用や、base_x/base_yをマイナス値にして左方向へのループなどもできます。
- ピクセル単位でスクロールさせることができますが、描画は上下左右に最大1枚分はみ出すので、上に枠をかぶせて隠すように描画するか、RenderTargetに一度描画して範囲を制限するか、ウィンドウのサイズ全体に描画してはみ出した部分を描画されないようにするかしてください。
- image_arr配列に配列を入れ子にすることができます。Array#flatten的な処理がされて前から連番が振られますので、同じサイズの配列であれば中身を差し替えることで簡単にアニメーションすることができます。

#### Parameters

- `base_x`: `Integer`
  - マップを描画する画面上の左上基点X座標を指定します。ピクセル単位スクロールの都合上、実際の描画は左にはみ出すことがあります。負の数を指定すると左方向へループします。nilを指定すると0として扱われます。
- `base_y`: `Integer`
  - マップを描画する画面上の左上基点Y座標を指定します。ピクセル単位スクロールの都合上、実際の描画は上にはみ出すことがあります。負の数を指定すると上方向へループします。nilを指定すると0として扱われます。
- `map`: `Integer[][]`
  - image配列の要素番号で構成されたマップの二次元配列
- `image_array`: `Array`
  - マップタイルのImageオブジェクト配列
- `start_x`: `Integer`
  - マップ内の描画開始位置をピクセル単位で指定します。nilを指定すると0となります。
- `start_y`: `Integer`
  - マップ内の描画開始位置をピクセル単位で指定します。nilを指定すると0となります。
- `size_x`: `Integer`
  - 描画するマップタイルの枚数を縦横の数で指定します。nilを指定すると画面サイズから適切な数が算出されます。
- `size_y`: `Integer`
  - 描画するマップタイルの枚数を縦横の数で指定します。nilを指定すると画面サイズから適切な数が算出されます。
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_pixel(x, y, color, z=0)`

#### Description

- 画面の(x, y)に点を描画します。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `color`: `Array`
  - RGB色配列
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_line(x1, y1, x2, y2, color, z=0)`

#### Description

- 画面に(x1, y1)～(x2, y2)を結ぶ線を引きます。

#### Parameters

- `x1`: `Integer`
  - 開始X座標
- `y1`: `Integer`
  - 開始Y座標
- `x2`: `Integer`
  - 終了X座標
- `y2`: `Integer`
  - 終了Y座標
- `color`: `Array`
  - RGB色配列
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_box(x1, y1, x2, y2, color, z=0)`

#### Description

- 画面に(x1, y1)～(x2, y2)の矩形を描画します。

#### Parameters

- `x1`: `Integer`
  - 開始X座標
- `y1`: `Integer`
  - 開始Y座標
- `x2`: `Integer`
  - 終了X座標
- `y2`: `Integer`
  - 終了Y座標
- `color`: `Array`
  - RGB色配列
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_box_fill(x1, y1, x2, y2, color, z=0)`

#### Description

- 画面に(x1, y1)～(x2, y2)を塗りつぶす矩形を描画します。

#### Parameters

- `x1`: `Integer`
  - 開始X座標
- `y1`: `Integer`
  - 開始Y座標
- `x2`: `Integer`
  - 終了X座標
- `y2`: `Integer`
  - 終了Y座標
- `color`: `Array`
  - RGB色配列
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_circle(x, y, r, color, z=0)`

#### Description

- 画面の(x, y)を中心に半径rの円を描画します。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `r`: `Integer`
  - 半径
- `color`: `Array`
  - RGB色配列
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.draw_circle_fill(x, y, r, color, z=0)`

#### Description

- 画面の(x, y)を中心に半径rの塗りつぶした円を描画します。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `r`: `Integer`
  - 半径
- `color`: `Array`
  - RGB色配列
- `z`: `Integer|Float`
  - 3D的な奥行きではなく、描画順です。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `Window.ox`

#### Description

- X軸方向の描画位置補正を返します。
- デフォルト値は0です。

#### Returns

- `Integer`

#### See Also

- `Window.ox=`

### `Window.ox=(x)`

#### Description

- X軸方向の描画位置補正を変更します。
- デフォルト値は0です。
- Windowに対する描画のすべての座標に-oxを加算します。
- 画面をはみ出すような広大な座標系をイメージして、表示される範囲(画面)の左上座標がox/oyになるような感じです。
- この指定はdraw系メソッドと、Sprite#targetにWindowもしくはnilを指定したSpriteの描画、及び、衝突判定に影響します。

#### Parameters

- `x`: `Integer`
  - X座標

#### See Also

- `Window.ox`

### `Window.oy`

#### Description

- Y軸方向の描画位置補正を返します。
- デフォルト値は0です。

#### Returns

- `Integer`

#### See Also

- `Window.oy=`

### `Window.oy=(y)`

#### Description

- Y軸方向の描画位置補正を変更します。
- デフォルト値は0です。
- Windowに対する描画のすべての座標に-oyを加算します。
- 画面をはみ出すような広大な座標系をイメージして、表示される範囲(画面)の左上座標がox/oyになるような感じです。
- この指定はdraw系メソッドと、Sprite#targetにWindowもしくはnilを指定したSpriteの描画、及び、衝突判定に影響します。

#### Parameters

- `y`: `Integer`
  - Y座標

#### See Also

- `Window.oy`

### `Window.get_screen_shot(path, format=FORMAT_JPG)`

#### Description

- スクリーンショットをファイルに保存します。
- 省略するとFORMAT_JPGになります。

#### Parameters

- `path`: `String`
  - ファイルパス
- `format`: `Constant`
  - 保存形式。FORMAT_JPG/FORMAT_PNG/FORMAT_BMP/FORMAT_DDSのいずれかを指定してください。

### `Window.get_load`

#### Description

- fps=で指定されたFPSでの1フレームに対する処理時間を返します。

#### Returns

- `Float`

### `Window.open_filename(filter, title)`

#### Description

- ファイルオープンダイアログを表示します。
- Encoding.default_internalに指定した文字コードでファイル名を返します。
- Encoding.default_internalがnilの場合はSJISです。
- ダイアログがキャンセルされるとnilを返します。
- filter、titleへ渡す文字コードに制限はありません。

#### Parameters

- `filter`: `Array`
  - [["すべてのファイル(*.*)", "*.*"]["JPGファイル(*.jpg)", "*.jpg"]]という形式の配列
- `title`: `String`
  - ダイアログのタイトルバーに表示する文字列

#### Returns

- `String|nil`

### `Window.save_filename(filter, title)`

#### Description

- ファイルセーブダイアログを表示します。
- Encoding.default_internalに指定した文字コードでファイル名を返します。
- Encoding.default_internalがnilの場合はSJISです。
- ダイアログがキャンセルされるとnilを返します。
- filter、titleへ渡す文字コードに制限はありません。

#### Parameters

- `filter`: `Array`
  - [["すべてのファイル(*.*)", "*.*"]["JPGファイル(*.jpg)", "*.jpg"]]という形式の配列
- `title`: `String`
  - ダイアログのタイトルバーに表示する文字列

#### Returns

- `String|nil`

### `Window.folder_dialog(title, default_dir)`

#### Description

- フォルダダイアログを表示します。
- Encoding.default_internalに指定した文字コードで選択したディレクトリ名を返します。
- Encoding.default_internalがnilの場合はSJISです。
- ダイアログがキャンセルされるとnilを返します。
- filter、titleへ渡す文字コードに制限はありません。

#### Parameters

- `title`: `String`
  - ダイアログのタイトルバーに表示する文字列
- `default_dir`: `String`
  - 初期表示時に選択されるディレクトリパス

#### Returns

- `String|nil`

### `Window.create`

#### Description

- ウィンドウを作成します。
- Window.loopの初めに同じ処理がされていますので、通常これを使う必要はありません。

### `Window.sync`

> **dxruby_gl では未実装です**（自分でループを組む場合の FPS 調整はできません。`Window.loop` を使ってください）。

#### Description

- Window.fps=で指定されたfpsになるようにウェイトを入れます。
- Window.loopの中で同じ処理がされていますので、Window.loopを使わずに自分でゲームループを組み立てるときだけ使ってください。

### `Window.update`

> **dxruby_gl では未実装です**（画面の更新は `Window.loop` の中でだけ行われます）。

#### Description

- 画面を更新します。
- Window.loopの中で同じ処理がされていますので、Window.loopを使わずに自分でゲームループを組み立てるときだけ使ってください。

### `Window.load_icon(path)`

#### Description

- 16*16*4bppの画像ファイルを読み込み、ウィンドウ左上のアイコンを変更します。
- 指定できるのは拡張子が.icoのファイルです。

#### Parameters

- `path`: `String`
  - ファイルパス

### `Window.hWnd`

> **dxruby_gl では未実装です**（ウィンドウハンドルは取得できません）。

#### Description

- ウィンドウハンドルを返します。
- Window.loop、Window.createを実行する前に使用可能です。

#### Returns

- `Integer`

### `Window.x`

#### Description

- ウィンドウの表示位置のX座標を返します。
- 座標はタイトルバーを含めたウィンドウ全体の左上隅です。

#### Returns

- `Integer`

#### See Also

- `Window.x=`

### `Window.x=(pos)`

#### Description

- ウィンドウの表示位置のX座標を返します。
- Window.loop、Window.createメソッドを呼び出す前のみ可能です。
- 表示位置設定を行わずにWindow.loop、Window.createメソッドを呼び出した場合、OSデフォルト位置に設定します。
- 座標はタイトルバーを含めたウィンドウ全体の左上隅です。

#### Parameters

- `pos`: `Integer`
  - ウィンドウのX座標。

#### See Also

- `Window.x`

### `Window.y`

#### Description

- ウィンドウの表示位置のY座標を返します。
- 座標はタイトルバーを含めたウィンドウ全体の左上隅です。

#### Returns

- `Integer`

#### See Also

- `Window.y=`

### `Window.y=(pos)`

#### Description

- ウィンドウの表示位置のY座標を変更します。
- Window.loop、Window.createメソッドを呼び出す前のみ可能です。
- 表示位置設定を行わずにWindow.loop、Window.createメソッドを呼び出した場合、OSデフォルト位置に設定します。
- 座標はタイトルバーを含めたウィンドウ全体の左上隅です。

#### Parameters

- `pos`: `Integer`
  - ウィンドウのY座標。

#### See Also

- `Window.y`

### `Window.width`

#### Description

- ウィンドウの画面幅を返します。

#### Returns

- `Integer`

#### See Also

- `Window.width=`

### `Window.width=(size)`

#### Description

- ウィンドウの画面横幅を変更します。
- Window.loop、Window.createメソッドを呼び出す前のみ可能です。
- サイズ設定を行わずにWindow.loop、Window.createメソッドを呼び出した場合、幅640ピクセルに設定します。

#### Parameters

- `size`: `Integer`
  - ウィンドウの画面横幅

#### See Also

- `Window.width`
- `Window.resize`

### `Window.height`

#### Description

- ウィンドウの画面幅を返します。

#### Returns

- `Integer`

#### See Also

- `Window.height=`

### `Window.height=(size)`

#### Description

- ウィンドウの画面縦幅を変更します。
- Window.loop、Window.createメソッドを呼び出す前のみ可能です。
- サイズ設定を行わずにWindow.loop、Window.createメソッドを呼び出した場合、高さ480ピクセルに設定します。

#### Parameters

- `size`: `Integer`
  - ウィンドウの画面縦幅

#### See Also

- `Window.height`
- `Window.resize`

### `Window.caption`

#### Description

- タイトルバーの文字列を返します。
- Encoding.default_internalに指定した文字コードが使われます。
- Encoding.default_internalがnilの場合はSJISです。

#### Returns

- `String`

#### See Also

- `Window.caption=`

### `Window.caption=(title)`

#### Description

- タイトルバーの文字列を変更します。
- デフォルト値は"DXRubyGL Application"です。

#### Parameters

- `title`: `String`
  - タイトルバーのキャプション

#### See Also

- `Window.caption`

### `Window.scale`

#### Description

- ウィンドウの画面サイズに対する拡大率を返します。

#### Returns

- `Float`

#### See Also

- `Window.scale=`

### `Window.scale=(val)`

#### Description

- ウィンドウの画面サイズに対する拡大率を変更します。
- 縦横同じ比率が適用されます。
- width、heightで指定した値に、この値を掛けたものが実際のウィンドウのサイズです。
- 設定を行わずにWindow.loop、Window.createメソッドを呼び出した場合、1倍になります。

#### Parameters

- `val`: `Float`
  - ウィンドウの拡大率。

#### See Also

- `Window.scale`

### `Window.windowed?`

#### Description

- ウィンドウモードである場合に真を返します。

#### Returns

- `bool`

#### See Also

- `Window.full_screen?`

### `Window.windowed=(val)`

#### Description

- ウィンドウモード/フルスクリーンモードを変更します。
- 設定を行わずにWindow.loop、Window.createメソッドを呼び出した場合、ウィンドウモードになります。フルスクリーンモードは60fps固定となります。

#### Parameters

- `val`: `bool`
  - trueを指定するとウィンドウモードで、falseでフルスクリーンモードになります。

#### See Also

- `Window.full_screen=`

### `Window.full_screen?`

#### Description

- フルスクリーンモードである場合に真を返します。windowed?の逆です。

#### Returns

- `bool`

#### See Also

- `Window.windowed?`

### `Window.full_screen=(val)`

#### Description

- ウィンドウモード/フルスクリーンモードを変更します。windowed=の逆です。
- 設定を行わずにWindow.loop、Window.createメソッドを呼び出した場合、ウィンドウモードになります。フルスクリーンモードは60fps固定となります。

#### Parameters

- `val`: `bool`
  - trueを指定するとフルスクリーンモードで、falseでウィンドウモードになります。

#### See Also

- `Window.windowed=`

### `Window.real_fps`

#### Description

- 画面の秒間更新回数を返します。

#### Returns

- `Integer`

#### See Also

- `Window.fps`
- `Window.fps=`

### `Window.fps`

#### Description

- 画面の秒間更新回数を返します。

#### Returns

- `Integer`

#### See Also

- `Window.real_fps`
- `Window.fps=`

### `Window.fps=(val)`

#### Description

- 画面の秒間更新回数を変更します。
- デフォルト値は60です。
- 処理が重く更新頻度が保てない場合、自動的に描画をスキップします。
- nilまたは0を指定するとウェイト無しの最高速動作となります。

#### Parameters

- `val`: `Integer`
  - 秒間の画面更新頻度。

#### See Also

- `Window.real_fps`
- `Window.fps`

### `Window.frameskip?`

#### Description

- コマ落ち制御をする場合に真を返します。

#### Returns

- `bool`

### `Window.frameskip=(val)`

#### Description

- コマ落ち制御をするかどうかを変更します。
- trueを指定すると、fps=で指定したFPSに処理が間に合わない場合、1フレームだけ描画処理を省きます。
- 描画を省いてでもfps=の動作間隔を守るモードです。
- falseを指定すると、fps=で指定したFPSに処理が間に合わなくても可能な限りの速度で動作し続けます。
- この場合、FPSは高くなりますが、ゲーム全体が遅くなります。
- デフォルト値はfalseです。

#### Parameters

- `val`: `bool`
  - コマ落ち制御をするかどうか

### `Window.bgcolor`

#### Description

- 毎フレーム自動的に実行される画面のクリアに使う色を返します。

#### Returns

- `Array`

#### See Also

- `Window.bgcolor=`

### `Window.bgcolor=(color)`

#### Description

- 毎フレーム自動的に実行される画面のクリアに使う色を変更します。

#### Parameters

- `color`: `Array`
  - RGB色配列

#### See Also

- `Window.bgcolor`

### `Window.min_filter`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで縮小する場合に使用されるフィルタを返します。

#### Returns

- `Constant`

#### See Also

- `Window.min_filter=`
- `Window.mag_filter`

### `Window.min_filter=(filter)`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで縮小する場合に使用されるフィルタを変更します。
- この設定はWindow.scale=には反映されません。

#### Parameters

- `filter`: `Constant`
  - 以下のフィルタ定数
    - `TEXF_POINT`: 単純拡大・縮小フィルタ
    - `TEXF_LINEAR`: 線形補間フィルタ（デフォルト）
    - `TEXF_GAUSSIANQUAD`: 4-サンプルガウスフィルタ

#### See Also

- `Window.min_filter`

### `Window.mag_filter`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで拡大する場合に使用されるフィルタを返します。

#### Returns

- `Constant`

#### See Also

- `Window.min_filter`
- `Window.mag_filter=`

### `Window.mag_filter=(filter)`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで拡大する場合に使用されるフィルタを変更します。
- この設定はWindow.scale=には反映されません。

#### Parameters

- `filter`: `Constant`
  - 以下のフィルタ定数TEXF_POINT 単純拡大・縮小フィルタTEXF_LINEAR 線形補間フィルタ（デフォルト）TEXF_GAUSSIANQUAD 4-サンプルガウスフィルタ

#### See Also

- `Window.mag_filter`

### `Window.resize(width, height)`

#### Description

- ウィンドウのサイズを変更します。
- このメソッドはウィンドウ生成後でも実行することができます。
- フルスクリーンで実行する場合、
- ビデオカードが対応していないサイズを指定すると例外が発生します。
- ビデオカードが対応しているサイズはWindow.get_screen_modesで取得できます。

#### Parameters

- `width`: `Integer`
  - ウィンドウの横幅。
- `height`: `Integer`
  - ウィンドウの縦幅。

#### See Also

- `Window.width=`
- `Window.height=`
- `Window.get_screen_modes`

### `Window.active?`

#### Description

- ウィンドウがアクティブかどうかを返します。
- 非アクティブ状態の場合に一時停止するなどの場合に使います。

#### Returns

- `bool`

### `Window.running_time`

#### Description

- ウィンドウを生成してからの経過時間をミリ秒単位で返します。
- ループ中のどこで何回実行してもそのフレームの開始時点の時間を返します。

#### Returns

- `Float`

### `Window.get_screen_modes`

#### Description

- フルスクリーン時に使用可能な解像度を返します。

#### Returns

- `[[width, height, refreshrate], ...]`

#### See Also

- `Window.resize`

### `Window.get_current_modes`

#### Description

- 現在の解像度を返します。

#### Returns

- `[width, height, refreshrate]`

### `Window.discard`

> **dxruby_gl では未実装です**（`RenderTarget#discard` は使えます）。

#### Description

- Window.draw系メソッドによる描画予約を取り消します。
- 詳細は描画予約と破棄を参照してください。

#### See Also

- `Window.decide`

### `Window.decide`

> **dxruby_gl では未実装です**（`RenderTarget#decide` は使えます）。

#### Description

- Window.discard時の取り消しから保護します。
- これを実行しないと描画されないということではありません。
- 詳細は描画予約と破棄を参照してください。

#### See Also

- `Window.discard`

### `Window.before_call`

#### Description

- 一括処理用のHashオブジェクトを返します。
- Window.loopの開始時に当該Hashオブジェクトの値に対してcallメソッドを実行するため、毎フレーム呼び出す処理が登録されることを想定しています。
- 標準でcallメソッドを持つProc/Methodに限らず、callメソッドが実装されたオブジェクトであれば実行します。
- Hashのキーはメソッド内部では単に無視されるため、特に制限はありません。
- Window.loopを用いない場合、before_callはInput.update時に呼び出されます。

#### Returns

- `Hash`

#### See Also

- `Window.after_call`

### `Window.after_call`

#### Description

- 一括処理用のHashオブジェクトを返します。
- Window.loopの開始時に当該Hashオブジェクトの値に対してcallメソッドを実行するため、毎フレーム呼び出す処理が登録されることを想定しています。
- 標準でcallメソッドを持つProc/Methodに限らず、callメソッドが実装されたオブジェクトであれば実行します。
- Hashのキーはメソッド内部では単に無視されるため、特に制限はありません。
- Window.loopを用いない場合、after_callはWindow.update時に呼び出されます。

#### Returns

- `Hash`

#### See Also

- `Window.before_call`

