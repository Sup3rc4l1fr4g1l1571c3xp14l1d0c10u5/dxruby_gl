# `class RenderTarget`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::RenderTarget` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「8. RenderTarget」を参照してください。

## Description
- 画像イメージを持ち、Windowモジュールと同じ方法で描画ができ、ハードウェア描画の対象に指定できるクラスです。ビデオメモリにデータが配置されるため、ピクセル単位での自由な直接的な操作はできません。しかしハードウェア描画（GPU処理）になるため、拡大/縮小/回転といった処理を含めた高速な描画が可能です。Shaderを用いれば、より複雑な操作を高速に行うことが可能です。Window.draw系のメソッドは画面に直接描画しますが、RenderTarget#draw系のメソッドはレシーバのRenderTargetオブジェクトに対して描画します。基本的な使い方は、RenderTarget.newして、RenderTarget#draw系メソッドで描画、Window.draw系/RenderTarget#draw系メソッドでimageに指定して使う、という流れになります。デバイスロスト時にデータが消えるため、その際は再描画が必要になります。1.4.1よりRenderTarget#updateは明示的な呼び出しなく、利用時に自動的に更新されるようになりました。また、フレームを跨ぐとデータが消去されます。
## Class Methods
### `RenderTarget.new(width, height, bgcolor=[0,0,0,0])`

#### Description

- RenderTargetオブジェクトを生成して返します。
- 生成時、update時、描画処理前にbgcolorで塗りつぶします。

#### Parameters

- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ
- `bgcolor`: `Array`
  - ARGB色配列

## Instance Methods
### `RenderTarget#dispose`

#### Description

- selfの画像リソースを解放します。
- 使わなくなったデータをdisposeしておくと、PCのメインメモリやビデオメモリを節約することができ、また、GC時の負荷も軽くなります。
- dispose後、そのオブジェクトのメソッドを呼び出すと例外が発生します。

### `RenderTarget#disposed?`

#### Description

- selfがdisposeされている場合に真を返します。

#### Returns

- `bool`

### `RenderTarget#draw(x, y, image, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

#### Returns

- `nil`

### `RenderTarget#draw_scale(x, y, image, scale_x, scale_y, center_x=nil, center_y=nil, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

#### Returns

- `nil`

### `RenderTarget#draw_rot(x, y, image, angle, center_x=nil, center_y=nil, z=0)`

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
  - 画像の回転中心とするX座標。
- `center_y`: `Integer`
  - 画像の回転中心とするY座標。
- `z`: `Integer|Float`
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_alpha(x, y, image, alpha, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_add(x, y, image, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_sub(x, y, image, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_shader(x, y, image, shader, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

#### See Also

- `Shader`

### `RenderTarget#draw_ex(x, y, image, option={})`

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
      - 横の拡大率。
    - `:scale_y`: `Float` (default: 1)
      - 縦の拡大率。
    - `:center_x`: `Integer` (default: nil)
      - 回転、拡大の中心X座標。nilで画像の中心になります。
    - `:center_y`: `Integer` (default: nil)
      - 回転、拡大の中心Y座標。nilで画像の中心になります。
    - `:alpha`: `Integer` (default: 255)
      - アルファ値(0～255)。
    - `:blend`: `Symbol` (default: :alpha)
      - :blend :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:color`: `Array` (default: [255,255,255])
      - [R, G, B]で、それぞれ0～255、省略すると[255, 255, 255]になります。
    - `:angle`: `Integer` (default: 0)
      - 360度系で画像の回転角度を指定します。拡大率と同時に指定した場合は拡大率が先に適用されます。
    - `:z`: `Integer|Float` (default: 0)
      - 描画順序。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。
    - `:offset_sync`: `bool` (default: false)
      - 描画時の指定座標x/yに、画像のcenter_x/yで指定した位置が来るように補正されます。

### `RenderTarget#draw_font(x, y, text, font, option={})`

#### Description

- 文字の描画をします。"\n"を入れると改行することができます。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `text`: `String`
  - 描画する文字列
- `font`: `Font`
  - フォントオブジェクト
- `option`: `Hash`
  - オプション
    - `:scale_x`: `Float` (default: 1)
      - 横の拡大率。
    - `:scale_y`: `Float` (default: 1)
      - 縦の拡大率。
    - `:center_x`: `Integer` (default: nil)
      - 回転、拡大の中心X座標。nilで画像の中心になります。
    - `:center_y`: `Integer` (default: nil)
      - 回転、拡大の中心Y座標。nilで画像の中心になります。
    - `:alpha`: `Integer` (default: 255)
      - アルファ値(0～255)。
    - `:blend`: `Symbol` (default: :alpha)
      - :blend :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:color`: `Array` (default: [255,255,255])
      - [R, G, B]で、それぞれ0～255、省略すると[255, 255, 255]になります。
    - `:angle`: `Integer` (default: 0)
      - 360度系で画像の回転角度を指定します。拡大率と同時に指定した場合は拡大率が先に適用されます。
    - `:z`: `Integer|Float` (default: 0)
      - 描画順序。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_font_ex(x, y, text, font, option={})`

#### Description

- 高品質な文字の描画をします。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `text`: `String`
  - 描画する文字列
- `font`: `Font`
  - フォントオブジェクト
- `option`: `Hash`
  - オプション
    - `:scale_x`: `Float` (default: 1)
      - 横の拡大率。
    - `:scale_y`: `Float` (default: 1)
      - 縦の拡大率。
    - `:center_x`: `Integer` (default: nil)
      - 回転、拡大の中心X座標。nilで画像の中心になります。
    - `:center_y`: `Integer` (default: nil)
      - 回転、拡大の中心Y座標。nilで画像の中心になります。
    - `:alpha`: `Integer` (default: 255)
      - アルファ値(0～255)。
    - `:blend`: `Symbol` (default: :alpha)
      - :blend :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:color`: `Array` (default: [255,255,255])
      - [R, G, B]で、それぞれ0～255、省略すると[255, 255, 255]になります。
    - `:angle`: `Integer` (default: 0)
      - 360度系で画像の回転角度を指定します。拡大率と同時に指定した場合は拡大率が先に適用されます。
    - `:edge`: `bool` (default: false)
      - 袋文字を描画するかどうか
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
      - 描画順序。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_morph(x1, y1, x2, y2, x3, y3, x4, y4, image, option={})`

#### Description

- 4点を自由に指定してimageを描画できます。これを使うと自在に変形した画像を描画することができます。
- ただし、実際にはhashで指定するdividexとdivideyの数だけ絵を分割して変形しますので、分割数が少ない場合/描画面積が大きい場合に見え方がぎこちなくなることがあります。その場合は分割数を増やしてください。分割数を増やすと描画枚数が増えるのでパフォーマンスは下がります。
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
      - アルファ値(0～255)。
    - `:blend`: `Symbol` (default: :alpha)
      - :blend :alpha、:none、:add、:add2、:subで合成方法を指定。:noneは透明色、半透明色もそのまま上書き描画します。:addはソースにアルファ値を、:add2は背景に255-アルファ値を適用します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。
    - `:dividex`: `Integer` (default: 1)
      - 横の分割数
    - `:dividey`: `Integer` (default: 1)
      - 縦の分割数
    - `:z`: `Integer|Float` (default: 0)
      - 描画順序。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。
    - `:color`: `Array` (default: [255,255,255])
      - [R, G, B]で、それぞれ0～255、省略すると[255, 255, 255]になります。

### `RenderTarget#draw_tile(base_x, base_y, map, image_array, start_x, start_y, size_x, size_y, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_pixel(x, y, color, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_line(x1, y1, x2, y2, color, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_box(x1, y1, x2, y2, color, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_box_fill(x1, y1, x2, y2, color, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_circle(x, y, r, color, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#draw_circle_fill(x, y, r, color, z=0)`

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
  - 描画順。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

### `RenderTarget#update`

#### Description

- 描画を実行します。

### `RenderTarget#width`

#### Description

- RenderTargetの横幅を返します。

#### Returns

- `Integer`

### `RenderTarget#height`

#### Description

- RenderTargetの高さを返します。

#### Returns

- `Integer`

### `RenderTarget#bgcolor`

#### Description

- 画面のクリア（RenderTarget#update時、描画処理前に自動的にされます）時に使う色を返します。

#### Returns

- `Array`

#### See Also

- `RenderTarget#bgcolor=`

### `RenderTarget#bgcolor=(color)`

#### Description

- 画面のクリア（RenderTarget#update時、描画処理前に自動的にされます）時に使う色を変更します。

#### Parameters

- `color`: `Array`
  - ARGB色配列もしくはRGB色配列

#### See Also

- `RenderTarget#bgcolor`

### `RenderTarget#min_filter`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで縮小する場合に使用されるフィルタを返します。

#### Returns

- `Constant`

#### See Also

- `RenderTarget#min_filter=`
- `RenderTarget#mag_filter`

### `RenderTarget#min_filter=(filter)`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで縮小する場合に使用されるフィルタを変更します。
- この設定はWindow.scale=には反映されません。

#### Parameters

- `filter`: `Constant`
  - 以下のフィルタ定数TEXF_POINT 単純拡大・縮小フィルタTEXF_LINEAR 線形補間フィルタ（デフォルト）TEXF_GAUSSIANQUAD 4-サンプルガウスフィルタ

#### See Also

- `RenderTarget#min_filter`

### `RenderTarget#mag_filter`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで拡大する場合に使用されるフィルタを返します。

#### Returns

- `Constant`

#### See Also

- `RenderTarget#min_filter`
- `RenderTarget#mag_filter=`

### `RenderTarget#mag_filter=(filter)`

#### Description

- draw_scaleやdraw_exのscale_x/yキーで拡大する場合に使用されるフィルタを変更します。

#### Parameters

- `filter`: `Constant`
  - 以下のフィルタ定数TEXF_POINT 単純拡大・縮小フィルタTEXF_LINEAR 線形補間フィルタ（デフォルト）TEXF_GAUSSIANQUAD 4-サンプルガウスフィルタ

#### See Also

- `RenderTarget#mag_filter`

### `RenderTarget#to_image`

#### Description

- RenderTargetオブジェクトが保持する画像をImageオブジェクトに変換して返します。

#### Returns

- `Image`

### `RenderTarget#discard`

#### Description

- draw系メソッドによる描画予約を取り消します。
- 詳細は描画予約と破棄を参照してください。

### `RenderTarget#decide`

#### Description

- discard時の取り消しから保護します。
- これを実行しないと描画されないということではありません。
- 詳細は描画予約と破棄を参照してください。

### `RenderTarget#resize(width, height)`

#### Description

- サイズを変更します。
- 中身は消去されますが、描画予約は残ります。

#### Parameters

- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ

### `RenderTarget#ox`

#### Description

- X軸方向の描画位置補正を返します。
- デフォルト値は0です。

#### Returns

- `Integer`

#### See Also

- `RenderTarget#ox=`

### `RenderTarget#ox=(x)`

#### Description

- X軸方向の描画位置補正を変更します。
- デフォルト値は0です。
- selfに対する描画のすべての座標に-oxを加算します。
- 画面をはみ出すような広大な座標系をイメージして、表示される範囲(画面)の左上座標がox/oyになるような感じです。
- この指定はdraw系メソッドと、Sprite#targetにRenderTargetオブジェクトを指定したSpriteの描画、及び、衝突判定に影響します。

#### Parameters

- `x`: `Integer`
  - X座標

#### See Also

- `RenderTarget#ox`

### `RenderTarget#oy`

#### Description

- Y軸方向の描画位置補正を返します。
- デフォルト値は0です。

#### Returns

- `Integer`

#### See Also

- `RenderTarget#oy=`

### `RenderTarget#oy=(y)`

#### Description

- Y軸方向の描画位置補正を変更します。
- デフォルト値は0です。
- selfに対する描画のすべての座標に-oyを加算します。
- 画面をはみ出すような広大な座標系をイメージして、表示される範囲(画面)の左上座標がox/oyになるような感じです。
- この指定はdraw系メソッドと、Sprite#targetにRenderTargetオブジェクトを指定したSpriteの描画、及び、衝突判定に影響します。

#### Parameters

- `y`: `Integer`
  - Y座標

#### See Also

- `RenderTarget#oy`

