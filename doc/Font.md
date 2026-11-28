# `class Font`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::Font` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「4. Font」を参照してください。

## Description
- フォントを扱うクラスです。Window.drawFontの引数として使います。
## Class Methods
### `Font.new(size, font_name="", option={})`

#### Description

- Fontオブジェクトを生成して返します。

#### Parameters

- `size`: `Integer`
  - 文字のピクセルサイズ
- `font_name`: `String`
  - フォント名。明朝なら"ＭＳ 明朝"と指定します（間は半角スペース）。名前が間違っていると"ＭＳ Ｐゴシック"指定になるようです。実行するWindowsシステムにインストールされているフォントが使用可能です。等幅フォントの場合、描画される文字のサイズは全角文字で幅・高さともにピクセル数＝size（半角文字は幅がsizeの半分）となります。プロポーショナルフォントの場合は文字ごとに幅が異なりますので描画される横幅は不明ですが、Font#get_widthメソッドで事前に取得することができます。
- `option`: `Hash`
  - オプション
    - `:weight`: `bool|Integer` (default: false)
      - 太字にするかどうか。0～1000の数字を100刻みで設定すると、文字の太さが変わります。trueの太さは1000、falseは400です。
    - `:italic`: `bool` (default: false)
      - イタリック体にするかどうか。
    - `:auto_fitting`: `bool` (default: false)
      - 指定されたサイズが描画されるフォントサイズを意味するかどうか。trueにすると余白を除いた部分が指定サイズとなるように補正されます。例えば32を指定したとしてもフォントの作られ方によっては上に余白が多く入っている場合などで32*32に収まらないことがあります。falseにすると余白が大きいフォントの場合に文字が小さく描画されます。

#### See Also

- `Font#get_width`
- `Font#info`

### `Font.install(path)`

#### Description

- 指定されたフォントファイルを、一時的にシステムにインストールします。
- このメソッドを実行すると、ユーザーのシステムにインストールされていないファイルでも、Font.newで使用することができるようになります。
- プログラムを終了すると自動的にアンインストールされた状態になります。
- このメソッドで読み込めるのは、拡張子がfon、fnt、ttf、ttc、fot、otf、mmm/pfb/pfm、のフォントファイルです。
- mmm/pfb/pfmはファイル名の文字列に「|」記号で区切って同時に指定してください。

#### Parameters

- `path`: `String`
  - フォントファイルのパス

#### Returns

- `Array`

### `Font.default`

#### Description

- デフォルトフォントを返します。
- デフォルト値はFont.new(24)で生成されたFontオブジェクトです。

#### Returns

- `Font`

#### See Also

- `Font.default=`

### `Font.default=(font)`

#### Description

- デフォルトフォントを変更します。
- デフォルトフォントとは言っても描画時にフォントを省略することはできません。
- いちいちフォントを生成せずにFont.defaultと指定できるというだけです。

#### Parameters

- `font`: `Font`
  - Fontオブジェクト

#### See Also

- `Font.default`

## Instance Methods
### `Font#dispose`

#### Description

- selfのフォントリソースを解放します。
- 使わなくなったデータをdisposeしておくと、PCのメインメモリを節約することができ、またGC時の負荷も軽くなります。
- dispose後、そのオブジェクトのメソッドを呼び出すと例外が発生します。

### `Font#disposed?`

#### Description

- selfがdisposeされている場合に真を返します。

#### Returns

- `bool`

### `Font#get_width(text)`

#### Description

- selfのフォントで描画した場合に横幅が何pixelになるかを計算して返します。
- プロポーショナルフォントの場合に描画サイズを計算したい時に使います。
- このメソッドでは改行文字は無視されます。

#### Parameters

- `text`: `String`
  - 描画対象の文字列

#### Returns

- `Integer`

#### See Also

- `Font.new`

### `Font#size`

#### Description

- Font.newで指定されたFontオブジェクトのサイズを返します。

#### Returns

- `Integer`

### `Font#fontname`

#### Description

- Font.newで指定されたFontオブジェクトのフォント名を返します。

#### Returns

- `String`

### `Font#name`

#### Description

- 実際に生成されたフォント名を返します。フォントを生成する際に与えた名称が無かったり省略した場合に、何が生成されたかを知ることができます。

#### Returns

- `String`

### `Font#italic`

#### Description

- Fontオブジェクトのイタリック指定フラグを返します。

#### Returns

- `bool`

### `Font#weight`

#### Description

- Font.newで指定されたFontオブジェクトの太さを返します。

#### Returns

- `bool|Integer`

### `Font#auto_fitting`

#### Description

- Font.newで指定されたauto_fittingの値を返します。

#### Returns

- `bool`

### `Font#info(text)`

#### Description

- 渡された文字列の最初の一文字に対してグリフパラメータを取得し、パラメータが設定されたStructオブジェクトを返します。
- プロポーショナルフォントに関して幅を正確に取得するにはこの情報を参照する必要があります。
- 返されるStructオブジェクトには以下の項目があり、値がセットされています。
- 詳細は「GetGlyphOutline」「GLYPHMETRICS」などでネットを検索してください。わかりやすい画像が出てくると思います。
- gm_blackbox_x 文字の線が存在する領域の幅を表します。
- gm_blackbox_y 文字の線が存在する領域の高さを表します。
- gm_cellinc_x 文字の起点位置から次の文字への移動量を表します。左右の空白を含みます。
- gmpt_glyphorigin_x 文字の起点位置から文字の線が存在する領域までの空白の幅を表します。
- gmpt_glyphorigin_y ベースラインから文字の上端までの高さを表します。
- tm_ascent ベースラインから空白を含む上端までの高さを表します。
- tm_descent ベースラインから空白を含む下端までの高さを表します。

#### Parameters

- `text`: `String`
  - 描画対象の文字列

#### Returns

- `Struct`

#### See Also

- `Font.new`

