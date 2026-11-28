# `class Shader`

> この文書は dxruby_gl の `Shader` の仕様です。オリジナルの DXRuby は HLSL
> （DirectX のシェーダ言語）を使いますが、dxruby_gl は **GLSL 3.30 の
> フラグメントシェーダ**を使います。HLSL で書かれたシェーダはそのままでは動かないので、
> GLSL に書き直してください。

## Description

- 画像を描くときに、ピクセルごとの色の計算を自分で書いたプログラム（シェーダ）に
  置き換えるためのクラスです。計算は GPU 上で行われるので、Ruby でピクセルを
  1 つずつ処理するよりはるかに高速です。色の変換、ゆがみ、複数の画像の合成などの
  効果を作れます。
- シェーダは 2 つのクラスに分かれています。
  - `Shader::Core` … GLSL のソースをコンパイルして保持します
    （[Shader::Core](Shader_3A_3ACore.md)）。
  - `Shader` … `Shader::Core` と、シェーダに渡すパラメータの値を保持します。
    描画メソッドにはこちらを渡します。
- 1 つの `Shader::Core` から、パラメータの値が違う `Shader` をいくつでも作れます。
- `RenderTarget` に描いた結果をさらにシェーダで描く、という形で効果を重ねられます。

### 使い方

```ruby
require 'dxruby'

glsl = <<~GLSL
  in vec2 vTexCoord;            // 描画元のテクスチャ座標
  in vec4 vColor;               // 頂点の色
  out vec4 FragColor;           // 出力する色
  uniform sampler2D tex0;       // 描画元の画像（自動的に設定されます）
  uniform float level;          // 自分で宣言したパラメータ

  void main() {
    vec4 c = texture(tex0, vTexCoord) * vColor;
    FragColor = vec4(c.rgb * level, c.a);
  }
GLSL

core   = Shader::Core.new(glsl, level: :float)
shader = Shader.new(core)
image  = Image.load("image.png")

Window.loop do
  shader.level = 0.5 + Math.sin(Window.running_time / 500.0) * 0.5
  Window.draw_shader(0, 0, image, shader)
end
```

### シェーダを使える描画

- `Window.draw_shader(x, y, image, shader, z=0)` /
  `RenderTarget#draw_shader(x, y, image, shader, z=0)`
  - 常に不透明・通常の合成で描きます（`:alpha` / `:blend` はありません）。
- `Window.draw_ex` / `RenderTarget#draw_ex` の `:shader` オプション
  - `:angle` / `:scale_x` / `:scale_y` / `:center_x` / `:center_y` / `:alpha` /
    `:blend` / `:color` / `:offset_sync` も同時に使えます。
    `:color` と `:alpha` はシェーダの `vColor` として渡されます。
- `Sprite#shader=`
  - 設定すると、そのスプライトは `draw_ex` の `:shader` 付き描画と同じ方法で描かれます。

描画元（`image`）には `Image` と `RenderTarget` のどちらも指定できます。

### パラメータの値が使われるタイミング

- パラメータの値は、描画メソッドを呼んだ時点のものが記録されます。描画の予約後に
  値を変えても、すでに予約した描画には影響しません。同じフレームの中で値を変えながら
  何度も描画できます。

## Class Methods
### `Shader.new(core, technique_name=nil)`

#### Description

- `Shader` オブジェクトを生成して返します。
- `core` に宣言されているパラメータごとに、値を読み書きするメソッドがこのオブジェクトに
  追加されます（下の「パラメータの読み書き」を参照）。
- 破棄済みの `Shader::Core` を渡すと `DXRubyError` になります。

#### Parameters

- `core`: `Shader::Core`
  - `Shader::Core` オブジェクト
- `technique_name`: `String|Symbol|nil`
  - オリジナルとの互換のための引数です。値は保持するだけで、描画には使いません
    （dxruby_gl のシェーダは常に 1 つのプログラムで描画します）。

## Instance Methods
### `Shader#core`

#### Description

- この `Shader` が使っている `Shader::Core` を返します。

#### Returns

- `Shader::Core`

### `Shader#technique`

#### Description

- `Shader.new` または `Shader#technique=` で指定した technique 名を返します。
  指定していなければ `nil` です。
- 互換のために保持しているだけで、描画には影響しません。

#### Returns

- `String|Symbol|nil`

#### See Also

- `Shader#technique=`

### `Shader#technique=(name)`

#### Description

- technique 名を変更します。互換のために保持するだけで、描画には影響しません。
- 文字列以外を渡すと `TypeError` になります。

#### Parameters

- `name`: `String`
  - technique 名

#### See Also

- `Shader#technique`

### パラメータの読み書き（`Shader#名前` / `Shader#名前=`）

#### Description

- `Shader::Core.new` の `option` に宣言したパラメータごとに、同じ名前の
  読み出しメソッドと `名前=` の設定メソッドが、`Shader` オブジェクトに追加されます。
- 設定した値は、描画メソッドを呼んだときにシェーダの同じ名前の `uniform` へ渡されます。
- 値を設定していない（または `nil` の）パラメータは渡されず、シェーダ側では
  GLSL の既定値（0 など）になります。値を設定していない `:texture` のパラメータは、
  描画元（`tex0`）と同じ画像を指します。
- シェーダの中で使われていない `uniform` に値を設定しても、エラーにはならず無視されます。
- 宣言した型と渡せる値の対応は次の通りです。型が合わない値は、描画メソッドを
  呼んだ時点で例外になります。

| 宣言した型 | 設定できる値 | GLSL 側の宣言 |
|---|---|---|
| `:int` | 整数、または整数の配列（1〜16 要素） | `int` / `ivec2`〜`ivec4`。5 要素以上は `uniform int 名前[N];` |
| `:float` | 数値、または数値の配列（1〜16 要素） | `float` / `vec2`〜`vec4`。5 要素以上は `uniform float 名前[N];` |
| `:float` | `Matrix` | `mat4` |
| `:float` | `Vector` | `vec4` |
| `:texture` | `Image` または `RenderTarget` | `sampler2D` |

- `:texture` に破棄済みの画像を設定したまま描画すると `DXRubyError` になります。
- `:texture` に `RenderTarget` を設定した場合、その `RenderTarget` に予約されている
  描画は、シェーダで描く前に実行されます。

```ruby
core = Shader::Core.new(glsl, tint: :float, mask: :texture, count: :int)
shader = Shader.new(core)
shader.tint  = [1.0, 0.5, 0.5, 1.0]   # uniform vec4 tint;
shader.mask  = mask_image             # uniform sampler2D mask;
shader.count = 3                      # uniform int count;
shader.tint                           # => [1.0, 0.5, 0.5, 1.0]
```
