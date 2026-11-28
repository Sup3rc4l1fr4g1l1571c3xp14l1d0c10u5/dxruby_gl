# `class Shader::Core`

> この文書は dxruby_gl の `Shader::Core` の仕様です。オリジナルの DXRuby は HLSL を
> 受け取りますが、dxruby_gl は **GLSL 3.30 のフラグメントシェーダ**を受け取ります。

## Description

- GLSL のフラグメントシェーダをコンパイルし、できたプログラムを保持するクラスです。
  描画に使うときは [Shader](Shader.md) に包んで渡します。
- コンパイルには OpenGL が必要なので、`Shader::Core.new` を呼ぶとウィンドウが
  自動的に作られます。

### GLSL の書き方

- 書けるのはフラグメントシェーダ（ピクセルの色を決めるプログラム）だけです。
  頂点シェーダは共通のものが使われ、変更できません。
- ソースには次の 4 つの宣言が必要です。欠けているとコンパイルまたはリンクのエラーに
  なります。

```glsl
in vec2 vTexCoord;        // 描画元のテクスチャ座標（0.0〜1.0）
in vec4 vColor;           // 頂点の色。draw_shader では白、draw_ex では :color と :alpha
out vec4 FragColor;       // 出力する色
uniform sampler2D tex0;   // 描画元の画像。自動的に設定されます
```

- `#version` の行が無ければ、先頭に `#version 330 core` が自動的に付きます。
- `Image#slice_tiles` などで作った、元の画像の一部を参照する画像を描画元にした場合、
  `vTexCoord` はその部分の範囲だけを動きます（0.0〜1.0 の全体にはなりません）。
- HLSL の構文（`technique` / `pass` / `sampler_state` / `compile ps_2_0` など）は
  使えません。

## Class Methods
### `Shader::Core.new(glsl, option={}, sampler_opts={})`

#### Description

- `glsl` をコンパイルして `Shader::Core` を生成します。
- `option` には、シェーダに渡すパラメータの名前と型を宣言します。実際の値は
  `Shader` オブジェクトのメソッドで設定します。GLSL 側には同じ名前の `uniform` を
  宣言しておきます。
- コンパイルやリンクに失敗した場合は、ドライバが返したエラーの内容を含む
  `DXRubyError` になります。

```ruby
core = Shader::Core.new(glsl,
  { level: :float, mask: :texture },      # パラメータの宣言
  { wrap: :repeat, filter: :nearest })    # テクスチャの読み取り方（省略可）
```

#### Parameters

- `glsl`: `String`
  - GLSL のフラグメントシェーダのソース
- `option`: `Hash`
  - パラメータの宣言。`{ 名前 => 型 }` の形で、名前と型はシンボルでも文字列でも
    指定できます。型は次の 3 つです。
    - `:int` … 整数、または整数の配列
    - `:float` … 数値、数値の配列、`Matrix`（`mat4`）、`Vector`（`vec4`）
    - `:texture` … `Image` または `RenderTarget`（`sampler2D`）
  - 宣言できるパラメータは 8 個まで、名前は 63 文字までです。同じ名前の重複や
    空の名前、上記以外の型は `DXRubyError` になります。
  - `:texture` のパラメータは、宣言した順にテクスチャユニット 1 から割り当てられます
    （ユニット 0 は描画元の `tex0` です）。
- `sampler_opts`: `Hash`（dxruby_gl の拡張）
  - テクスチャの読み取り方。描画元と `:texture` パラメータのすべてに適用されます。
    - `:wrap_u` / `:wrap_v`（両方まとめて指定するなら `:wrap`。`:wrap_s` / `:wrap_t` でも可）
      … 範囲外の座標の扱い。`:clamp`（端の色を伸ばす。既定）、`:repeat`（繰り返す）、
      `:border`（透明にする）
    - `:filter` … 補間方法。`:linear`（線形補間。既定）、`:nearest`（補間なし）
  - 不正な値は `DXRubyError` になります。

## Instance Methods
### `Shader::Core#dispose`

#### Description

- コンパイルしたプログラムを解放します。
- 解放後にこの `Shader::Core`（を持つ `Shader`）を描画に使うと `DXRubyError` に
  なります。すでに解放済みの場合も `DXRubyError` になります。
- 参照がなくなった `Shader::Core` は自動的に解放されるので、呼び出しは任意です。

### `Shader::Core#disposed?`

#### Description

- 解放済みなら `true` を返します。

#### Returns

- `bool`

### `Shader::Core#param`

#### Description

- 宣言されているパラメータを `{ 名前（Symbol） => 型 }` の Hash で返します。
- オリジナルとの互換のため、`:technique => :technique` も含まれます。

#### Returns

- `Hash`
