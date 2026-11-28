# `class Image`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::Image` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「3. Image」を参照してください。

## Description
- 画像を扱うクラスです。データはメインメモリに配置されるため、ピクセル単位の自由な操作が可能ですが、CPU処理になるため時間がそれなりにかかります。Window.draw系メソッド、RenderTarget#draw系メソッドに渡すことで画面やRenderTargetに描画することができます。Imageへの回転・拡大・縮小描画は実行パフォーマンスの問題と作者の技術力とやる気の制限によりサポートされておりません。デバイスロスト時にデータが消えません。
## Class Methods
### `Image.new(width, height, color=[0,0,0,0])`

#### Description

- Imageオブジェクトを生成して返します。

#### Parameters

- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ
- `color`: `Array`
  - ARGB色配列生成時、update時、描画処理前に指定色で塗りつぶします。

#### Returns

- `Image`

### `Image.load(path, x=nil, y=nil, width=nil, height=nil)`

#### Description

- 画像を読み込み、Imageオブジェクトを生成して返します。
- x/y/width/heightを指定するとその部分のみ切り出してImageオブジェクトを生成します。
- サポートするファイル形式はjpgとpng、bmpその他ですが、カラーキーは対応していないので透明色のある絵はpngにしてください。

#### Parameters

- `path`: `String`
  - ファイルパス
- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - Y座標
- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ

#### Returns

- `Image`

### `Image.load_tiles(path, xcount, ycount, share_switch=true)`

#### Description

- 画像を読み込み、横・縦がそれぞれxcount個、ycount個であると仮定して自動で分割し、左上から右に向かう順序でImageオブジェクトの配列を生成して返します。
- サポートするファイル形式はjpgとpng、bmpその他ですが、カラーキーは対応していないので透明色のある絵はpngにしてください。
- share_switchはtrueにすると全てのImageのテクスチャが共有されます。
- 描画は速くなりますが、Shaderを使って描画する際にテクスチャ座標が(0.0, 0.0)～(1.0, 1.0)にならなくなります。

#### Parameters

- `path`: `String`
  - ファイルパス
- `xcount`: `Integer`
  - X軸分割数
- `ycount`: `Integer`
  - Y軸分割数
- `share_switch`: `bool`
  - Imageのテクスチャ共有の有無

#### Returns

- `Array`

### `Image.create_from_array(width, height, colors)`

#### Description

- 色情報を格納した配列からImageオブジェクトを生成して返します。
- 配列はalpha, red, green, blueの４つをピクセル数分並べたものです。
- 例)32×32ピクセルの白い四角は[255, 255, 255, 255] * 32 * 32と指定します。

#### Parameters

- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ
- `colors`: `Array`
  - ARGB色配列を格納した配列

#### Returns

- `Image`

### `Image.load_from_file_in_memory(binary_data)`

#### Description

- メモリ上のデータからImageオブジェクトを生成して返します。

#### Parameters

- `binary_data`: `String`
  - 画像ファイルのバイナリ

#### Returns

- `Image`

### `Image.perlin_noise(x, y, z, repeat_x=256, repeat_y=256, repeat_z=256)`

#### Description

- パーリンノイズを計算して0.0～1.0の値を返します。
- 具体的な使い方は作者ブログの該当記事を参照してください。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `z`: `Float`
  - パーリンノイズを求めるz座標を指定します。
- `repeat_x`: `Integer`
  - xの繰り返し最大値を指定します。
- `repeat_y`: `Integer`
  - yの繰り返し最大値を指定します。
- `repeat_z`: `Integer`
  - zの繰り返し最大値を指定します。

#### Returns

- `Float`

### `Image.octave_perlin_noise(x, y, z, octave, persistence, repeat_x=256, repeat_y=256, repeat_z=256)`

#### Description

- パーリンノイズを計算して0.0～1.0の値を返します。octaveで指定された回数だけ再帰合成されます。2回目以降はxyzの値を2^回数倍、取得した値をpersistence倍して合成します。
- 具体的な使い方は作者ブログの該当記事を参照してください。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `z`: `Float`
  - パーリンノイズを求めるz座標を指定します。
- `octave`: `Float`
  - 繰り返し回数を指定します。
- `persistence`: `Float`
  - 繰り返した場合の影響度を指定します。
- `repeat_x`: `Integer`
  - xの繰り返し最大値を指定します。
- `repeat_y`: `Integer`
  - yの繰り返し最大値を指定します。
- `repeat_z`: `Integer`
  - zの繰り返し最大値を指定します。

#### Returns

- `Float`

### `Image.custom_perlin_noise(x, y, z, ary, repeat_x=256, repeat_y=256, repeat_z=256)`

#### Description

- パーリンノイズを計算して0.0～1.0の値を返します。octave_perlin_noizeよりももっと自由に直接的に合成パラメータを指定できます。
- aryには[周波数倍率, 取得値の倍率]という配列を配列にしたものを渡し、それらを全て算出して合成した値を返します。
- 具体的な使い方は作者ブログの該当記事を参照してください。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `z`: `Float`
  - パーリンノイズを求めるz座標を指定します。
- `ary`: `Array`
  - パーリンノイズの周波数倍率と取得値の倍率の配列を配列にしたものを指定します。
- `repeat_x`: `Integer`
  - xの繰り返し最大値を指定します。
- `repeat_y`: `Integer`
  - yの繰り返し最大値を指定します。
- `repeat_z`: `Integer`
  - zの繰り返し最大値を指定します。

#### Returns

- `Float`

### `Image.perlin_seed(seed)`

#### Description

- パーリンノイズの乱数の種を指定します。指定しなくても初期値は設定されていますが、指定しないと毎回同じ結果が返ります。

#### Parameters

- `seed`: `Integer`
  - 乱数の種。

## Instance Methods
### `Image#dispose`

#### Description

- selfの画像リソースを解放します。
- 使わなくなったデータをdisposeしておくと、PCのメインメモリやビデオメモリを節約することができ、また、GC時の負荷も軽くなります。
- dispose後、そのオブジェクトのメソッドを呼び出すと例外が発生します。

### `Image#delayed_dispose`

#### Description

- selfの画像リソースを、delayed_disposeが呼ばれたフレームの描画処理が終わった後に解放します。
- あるフレームで生成し、そのフレームの描画のみで使うImageがあった場合に、次フレームでdisposeするのは面倒ですが、このメソッドでdispose予約ができます。
- 次のフレーム以降、そのオブジェクトのメソッドを呼び出すと例外が発生します。

### `Image#disposed?`

#### Description

- selfがdisposeされている場合に真を返します。

#### Returns

- `bool`

### `Image#[](x, y)`

#### Description

- Imageオブジェクトの該当ピクセルの色をARGB配列で返します。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。

#### Returns

- `Array`

#### See Also

- `Image#[]=`

### `Image#[]=(x, y, color)`

#### Description

- Imageオブジェクトの該当ピクセルの色を変更します。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `color`: `Array`
  - ARGB色配列

#### See Also

- `Image#[]`

### `Image#compare(x, y, color)`

#### Description

- Imageオブジェクトの該当ピクセルの色がcolorと一致する場合に真を返します。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `color`: `Array`
  - ARGB色配列

### `Image#line(x1, y1, x2, y2, color)`

#### Description

- Imageオブジェクトの(x1,y1)-(x2,y2)に線を描画します。

#### Parameters

- `x1`: `Integer`
  - X1座標
- `y1`: `Integer`
  - Y1座標
- `x2`: `Integer`
  - X2座標
- `y2`: `Integer`
  - Y2座標
- `color`: `Array`
  - ARGB色配列

### `Image#box(x1, y1, x2, y2, color)`

#### Description

- (x1,y1)-(x2,y2)の中を塗りつぶさない四角形を描画します。

#### Parameters

- `x1`: `Integer`
  - X1座標
- `y1`: `Integer`
  - Y1座標
- `x2`: `Integer`
  - X2座標
- `y2`: `Integer`
  - Y2座標
- `color`: `Array`
  - ARGB色配列

### `Image#box_fill(x1, y1, x2, y2, color)`

#### Description

- Imageオブジェクトの(x1,y1)-(x2,y2)の範囲を塗りつぶします。

#### Parameters

- `x1`: `Integer`
  - X1座標
- `y1`: `Integer`
  - Y1座標
- `x2`: `Integer`
  - X2座標
- `y2`: `Integer`
  - Y2座標
- `color`: `Array`
  - ARGB色配列

### `Image#circle(x, y, r, color)`

#### Description

- Imageオブジェクトの(x,y)を中心とした半径rの円を描きます。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `r`: `Integer`
  - 円の半径
- `color`: `Array`
  - ARGB色配列

### `Image#circle_fill(x, y, r, color)`

#### Description

- Imageオブジェクトの(x,y)を中心とした半径rの円を描き、塗りつぶします。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `r`: `Integer`
  - 円の半径
- `color`: `Array`
  - ARGB色配列

### `Image#triangle(x1, y1, x2, y2, x3, y3, color)`

#### Description

- Imageオブジェクトの(x1, y1)-(x2, y2)-(x3, y3)を結ぶ三角形を描画します。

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
- `color`: `Array`
  - ARGB色配列

### `Image#triangle_fill(x1, y1, x2, y2, x3, y3, color)`

#### Description

- Imageオブジェクトの(x1, y1)-(x2, y2)-(x3, y3)を結ぶ三角形を描画し、塗りつぶします。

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
- `color`: `Array`
  - ARGB色配列

### `Image#fill(color)`

#### Description

- Imageオブジェクトの全体を塗りつぶします。

#### Parameters

- `color`: `Array`
  - ARGB色配列

### `Image#clear`

#### Description

- Imageオブジェクトの全体を[0,0,0,0]で塗りつぶします。

### `Image#copy_rect(x, y, image, x1=0, y1=0, width=image.width, height=image.height)`

#### Description

- selfのオブジェクトのx/yの位置に、imageで指定したオブジェクトのx1/y1/width/heightで指定した部分をコピーします。
- α値を無視した単純コピーです。
- 自分自身にコピーすることはできません。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `image`: `Image`
  - Imageオブジェクト
- `x1`: `Integer`
  - X1座標
- `y1`: `Integer`
  - Y1座標
- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ

#### See Also

- `Image#draw`

### `Image#draw(x, y, image, x1=0, y1=0, width=image.width, height=image.height)`

#### Description

- selfのオブジェクトのx/yの位置に、imageで指定したオブジェクトのx1/y1/width/heightで指定した部分をコピーします。
- α値を考慮して半透明演算されます。
- 自分自身にコピーすることはできません。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `image`: `Image`
  - Imageオブジェクト
- `x1`: `Integer`
  - X1座標
- `y1`: `Integer`
  - Y1座標
- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ

#### See Also

- `Image#copy_rect`

### `Image#draw_font(x, y, text, font, color=[255,255,255])`

#### Description

- Win32APIでビットマップを取得し文字を描画します。
- どのサイズでもアンチエイリアスがかかりますが、改行文字を入れても改行されません。
- 後方互換性のためのメソッドであり、Image#draw_font_exの利用が推奨されます。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `text`: `String`
  - 書き込む文字列
- `font`: `Font`
  - フォントオブジェクト
- `color`: `Array`
  - RGB色配列ARGBでも指定可能ですが、現在のバージョンではAは無視されます。

#### See Also

- `Window.draw_font`

### `Image#draw_font_ex(x, y, text, font, option={})`

#### Description

- Win32APIでビットマップを取得し、袋文字や影などのエフェクトをつけて高品質な文字を描画します。
- どのサイズでもアンチエイリアスがかかりますが、改行文字を入れても改行されません。
- Image#drawFontの上位互換です。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `text`: `String`
  - 書き込む文字列
- `font`: `Font`
  - フォントオブジェクト
- `option`: `Hash`
  - オプション
    - `:color`: `Array` (default: [255,255,255])
      - RGB色配列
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
    - `:aa`: `bool` (default: true)
      - アンチエイリアスの有無

#### See Also

- `Window.draw_font`

### `Image#save(path, format=nil)`

#### Description

- selfの画像を指定のフォーマットで画像ファイルとして保存します。
- 省略するとファイル名の拡張子から自動判別されます。判別に失敗するとPNGになります。

#### Parameters

- `path`: `String`
  - ファイルパス
- `format`: `Constant`
  - 保存形式（FORMAT_JPG/FORMAT_PNG/FORMAT_BMP/FORMAT_DDS）

### `Image#slice(x, y, width, height)`

#### Description

- selfの画像から、x/y/width/heightで表される部分を切り出して新たなImageオブジェクトを生成して返します。

#### Parameters

- `x`: `Float`
  - パーリンノイズを求めるx座標を指定します。
- `y`: `Float`
  - パーリンノイズを求めるy座標を指定します。
- `width`: `Integer`
  - 横幅
- `height`: `Integer`
  - 高さ

#### Returns

- `Image`

### `Image#slice_tiles(xcount, ycount)`

#### Description

- selfの画像を横・縦それぞれxcount個、ycount個に分割し、左上から右に向かう順序でImageオブジェクトの配列を生成して返します。

#### Parameters

- `xcount`: `Integer`
  - X軸分割数
- `ycount`: `Integer`
  - Y軸分割数

#### Returns

- `Array`

### `Image#dup`

#### Description

- selfをコピーして新たなImageオブジェクトを生成して返します。

#### Returns

- `Image`

#### See Also

- `Image#clone`

### `Image#clone`

#### Description

- selfをコピーして新たなImageオブジェクトを生成して返します。

#### Returns

- `Image`

#### See Also

- `Image#dup`

### `Image#set_color_key(color)`

#### Description

- selfの画像で、colorで指定された色と同じ色のα値を0にします。

#### Parameters

- `color`: `Array`
  - RGB色配列

### `Image#width`

#### Description

- 画像の幅を返します。

#### Returns

- `Integer`

### `Image#height`

#### Description

- 画像の高さを返します。

#### Returns

- `Integer`

### `Image#flush(color)`

#### Description

- selfの透明ではないピクセルをすべてcolorで指定した色に置き換えたImageオブジェクトを生成して返します。
- RGB色配列を指定した場合、元のピクセルのα値を維持します。
- 半透明がある絵のフラッシュ後に半透明状態を残したい時にどうぞ。
- ARGB色配列を指定するとα値も置き換えます。

#### Parameters

- `color`: `Array`
  - RGB色配列/ARGB色配列

#### Returns

- `Image`

### `Image#effect_image_font(option={})`

#### Description

- selfの赤成分とα成分を合成し、それをグリフ情報として使ってdraw_font_exと同じエフェクトをかけたImageオブジェクトを生成して返します。
- 赤成分とα成分を合成するので例えばα255で白と黒のモノクロ画像や、αでアンチエイリアシングされた白黒モノクロ画像などを扱うことができます。白を赤に置き換えても同様です。

#### Parameters

- `option`: `Hash`
  - オプション
    - `:color`: `Array` (default: [255,255,255])
      - RGB色配列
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
    - `:aa`: `bool` (default: true)
      - アンチエイリアスの有無

#### Returns

- `Image`

### `Image#change_hls(hue, luminance, saturation)`

#### Description

- selfに対して色相、輝度、彩度それぞれの差分を加えたImageオブジェクトを生成して返します。

#### Parameters

- `hue`: `Integer`
  - 色相。360度系なので、-360もしくは+360すると一周して同じ色になります。
- `luminance`: `Integer`
  - 輝度で、-100すると真っ黒、+100すると真っ白になります。
- `saturation`: `Integer`
  - 彩度で、-100するとモノクロ、+100すると最も鮮やかになります。

#### Returns

- `Image`

