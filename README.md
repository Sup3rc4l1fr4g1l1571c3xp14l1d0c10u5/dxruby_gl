# dxruby_gl

DXRuby 互換のクロスプラットフォーム 2D ゲームライブラリです。
オリジナルの [DXRuby](https://github.com/mirichi/dxruby)（Windows / DirectX 専用）の API を
GLFW + OpenGL 3.3 + miniaudio で再実装しており、同じ Ruby コードが
Windows / macOS / Linux で動きます。

まずは動かしてみるのが一番早いです。インストールは
[インストール](#インストール)を参照してください。

```ruby
require 'dxruby'

font = Font.new(24)
Window.caption = "Hello"
Window.loop do
  break if Input.key_push?(K_ESCAPE)
  Window.draw_font(10, 10, "Hello, dxruby_gl!", font)
end
```

- [利用者向け](#利用者向け) — インストール、使い方、DXRuby との違い、ドキュメント
- [開発者向け](#開発者向け) — 構成、ビルド、テスト、パッケージ作成、ドキュメント生成
- [利用しているライブラリ](#利用しているライブラリ) / [ライセンス](#ライセンス)

---

## 利用者向け

ゲームを作る・遊ぶための説明です。

### 動作環境

必要な環境は次の通りです。

| 項目 | 条件 |
|---|---|
| Ruby | 3.0 以上 |
| グラフィックス | OpenGL 3.3 Core Profile に対応した GPU / ドライバ |
| 音声 | OS 標準の音声出力（無くても描画・入力は動作します） |
| 依存 gem | [`ffi`](https://rubygems.org/gems/ffi) |

次の環境での動作を確認しています。

| プラットフォーム | 状況 |
|---|---|
| Windows x64（RubyInstaller, UCRT） | 動作確認済み |
| macOS（Apple Silicon） | 動作確認済み |
| Linux | ビルド手順は用意していますが、動作確認ができていません |

### インストール

現在はソースコードのみを公開しています。gem ファイルは配布していないため、
[パッケージ作成](#パッケージ作成)の手順で作ってからインストールしてください
（ビルド済みの gem は、今後 GitHub の Releases で配布する予定です）。
RubyGems.org には公開していないため、`--local` でファイルを指定してインストールします。

以下のいずれかを選んでください。

**バイナリ gem（コンパイラ不要）**

ネイティブライブラリを同梱した gem を使います。作成したプラットフォームと同じ環境で使えます。

```sh
gem install --local dxruby_gl-0.1.0-x64-mingw-ucrt.gem   # Windows x64 (RubyInstaller UCRT)
gem install --local dxruby_gl-0.1.0-arm64-darwin.gem     # macOS Apple Silicon
```

**ソース gem（インストール時にビルド）**

CMake 3.16 以上と C/C++ コンパイラが必要です。インストール時にネイティブ層を
ビルドします。

```sh
gem install --local dxruby_gl-0.1.0.gem
```

どちらの方法でも、次のコマンドがエラーなく終われば導入完了です。

```sh
ruby -e "require 'dxruby'; puts :ok"
```

### 使い方

DXRuby 用のコードは、基本的に `require 'dxruby'` のまま動きます。

```ruby
require 'dxruby'      # Window, Image, Sprite, K_ESCAPE などをトップレベルに定義します
```

トップレベルへの定義を避けたい場合は `require 'dxruby_gl'` を使います。
このときクラスと定数は `DXRuby` モジュールの下にあります
（`DXRuby::Window`、`DXRuby::K_ESCAPE` など。`include DXRuby` も使えます）。

提供しているクラス・モジュールは次の通りです。

| 名前 | 役割 |
|---|---|
| `Window` | ウィンドウ、メインループ、画面への描画、ダイアログ |
| `Input` | キーボード・マウス・ゲームパッドの入力 |
| `Image` | 画像（読み込み、ピクセル操作、図形・文字の描き込み） |
| `Sprite` | 位置・画像・衝突判定を持つスプライト |
| `RenderTarget` | 描画先にできるオフスクリーン画面 |
| `Font` | 文字描画用のフォント |
| `Sound` / `SoundEffect` | 音声ファイル・MIDI の再生 / 波形を合成する効果音 |
| `Shader` / `Shader::Core` | GLSL フラグメントシェーダによる描画 |
| `Matrix` / `Vector` | 行列・ベクトル演算 |

### サンプル

リポジトリの `samples/` にオリジナルのサンプルを移植したものがあります。
リポジトリのルートで実行します。

```sh
ruby samples/minsample.rb          # キー入力で画像を動かす最小サンプル
ruby samples/sprite_simple.rb      # 多数のスプライトが跳ね回る
ruby samples/sprite_collision1.rb  # スプライトの衝突判定
ruby samples/soundeffect.rb        # 効果音（波形合成。音声ファイルがあればファイル再生も）
ruby samples/sample_midi.rb        # MIDI 再生（同梱の SoundFont で合成）
```

サンプルが使う画像はプログラム内で描いているため、追加のファイルは不要です。
`soundeffect.rb` のファイル再生だけは、リポジトリ直下の `resources/` に音声素材を
置いたときに有効になります（素材は同梱していません。[`test/README.md`](test/README.md#音声素材resources) を参照）。

### DXRuby との主な違い

既存の DXRuby コードを動かすときに気づきやすい違いだけを挙げます。
すべての一覧は [`doc/limitation.md`](doc/limitation.md) をご覧ください。

- シェーダは GLSL を使います。HLSL のシェーダをお持ちの場合は、GLSL 3.30 の
  フラグメントシェーダに書き直してください（書き方は [`doc/Shader.md`](doc/Shader.md)）。
- 補足：IME による日本語入力は現在未対応です。
- 文字列は UTF-8 として扱います。Shift_JIS で書かれたソースの文字列やパスは
  自動的に変換されます。
- OpenGL を使う操作は、ウィンドウを作ったスレッドからのみ呼び出せます。
  別スレッドから `Image.new` や描画メソッドを呼ぶと `DXRuby::DXRubyError` になります。
  macOS ではウィンドウ自体もメインスレッドで作る必要があります。
- `dispose` したオブジェクトへの操作は例外になります（`disposed?` などの問い合わせは例外になりません）。
- `Sound` は wav / ogg / mp3 / flac / mid を再生できます。MIDI は同梱の
  SoundFont で合成するため、音色は Windows 標準の MIDI 音源とは異なります。
- 補足：`Sound` / `SoundEffect` は GC で自動解放されないため、使い終わったら
  `dispose` をおすすめします（`Image` などは参照がなくなれば自動的に解放されます）。

### ドキュメント

目的別の一覧です。

| 文書 | 内容 |
|---|---|
| API リファレンス（RDoc） | dxruby_gl の各クラス・メソッド・定数の説明。`rake rdoc` で `rdoc/index.html` に生成します |
| [`doc/Shader.md`](doc/Shader.md)、[`doc/Shader_3A_3ACore.md`](doc/Shader_3A_3ACore.md) | シェーダ（GLSL）の書き方と `Shader` / `Shader::Core` の仕様 |
| [`doc/limitation.md`](doc/limitation.md) | オリジナルとの差異・近似・制約（モジュール別） |
| [`doc/lazy_render.md`](doc/lazy_render.md) | 描画の予約とテクスチャ転送の仕組み |
| `doc/Window.md`、`doc/Image.md` など上記以外の `doc/*.md` | オリジナル DXRuby のリファレンスを基にした API 仕様（互換性の基準。文章はほぼオリジナルのままで、dxruby_gl と異なる記述を含みます。API リファレンスには含めていません） |

### 困ったときは

よくある症状と対処です。

- **`Failed to create window (OpenGL 3.3 context)` と表示される**
  OpenGL 3.3 に対応していない環境か、ディスプレイのない環境（リモート接続・
  CI など）の可能性があります。GPU ドライバを更新するか、画面のある環境で実行してください。
- **`require` で `LoadError`（ライブラリが見つからない）**
  ネイティブライブラリがビルドされていない可能性があります。バイナリ gem を使うか、ソース gem のビルドに必要な
  CMake とコンパイラを入れてください。
- **`Sound.new` が `Load error` になる**
  ファイルが無い・壊れている場合のほか、音声出力デバイスを初期化できない環境でも読み込みエラーになります。
  MIDI の場合は `Sound.soundfont_path` の SoundFont が読めないときも同様です。
- **未知のフォント名を指定すると警告が出る**
  そのフォントが見つからず、既定のフォントで代用しています。`Font.install` でフォントファイルを追加できます。

---

## 開発者向け

ビルド・テスト・パッケージ作成のための説明です。

### 構成

Ruby 層（FFI で呼び出す薄いファサード）と C++17 のネイティブ層の 2 層です。

| 場所 | 内容 |
|---|---|
| `lib/dxruby.rb` | DXRuby 互換の入口。クラスと定数をトップレベルに公開 |
| `lib/dxruby_gl.rb` | FFI バインディング（`DXRubyGL`）。ネイティブライブラリの読み込み |
| `lib/dxruby_gl/*.rb` | `DXRuby::Window` など、互換 API を実装する Ruby クラス |
| `ext/dxruby_gl/*.cpp, *.h` | ネイティブ層。FFI に公開する関数は `dxruby_gl.cpp` に集約 |
| `ext/dxruby_gl/vendor/` | 外部ライブラリ（下の表を参照） |
| `test/` | 単体テスト・対話テスト・手動確認（[`test/README.md`](test/README.md)） |
| `samples/` | オリジナルのサンプルの移植 |
| `doc/` | シェーダの仕様、オリジナルとの差異、互換性の基準にしている API 仕様 |
| `script/` | 依存の取得・ビルド用スクリプト |

描画は、呼び出し時には予約だけを行い、フレームの終わりに Z 順に並べてまとめて
描く方式です（[`doc/lazy_render.md`](doc/lazy_render.md)）。音声は miniaudio、
MIDI は TinySoundFont で合成します。

### ビルド

必要なもの：

- Ruby 3.0 以上、Bundler、CMake 3.16 以上、C/C++ コンパイラ
  （Windows は RubyInstaller の MSYS2 MinGW-gcc、macOS は Xcode Command Line Tools）

手順（リポジトリのルートで実行します）：

```sh
bundle install
script/fetch_vendor.sh       # Windows は script\fetch_vendor.bat（外部ライブラリを取得。初回のみ）
bundle exec rake compile     # ネイティブライブラリを ext/dxruby_gl/ にビルド
ruby samples/minsample.rb    # 動作確認
```

補足：

- Windows の `rake compile` は `script\run_make.bat` を呼びます。MinGW-gcc を優先し、
  無ければ MSVC + NMake を使います。PowerShell から CMake を直接呼ぶ場合は
  `-D` 引数をクォートしてください。
- `rake clean` でビルドツリーとビルド成果物を削除します。
- `glad` と `tinysoundfont` はリポジトリに同梱しています。それ以外の外部ライブラリは
  `fetch_vendor` が版を固定して取得します（`ext/dxruby_gl/vendor/README.md`）。
  取得には git が必要です。

### テスト

```sh
bundle exec rake test        # ウィンドウを開かない単体テスト
bundle exec rake test:all    # 上記＋ウィンドウを開くテスト（ディスプレイが必要）
```

| 種類 | 場所 | 実行方法 |
|---|---|---|
| 単体テスト | `test/unit/` | `rake test` / `rake test:all`、または `ruby -Ilib test/unit/<ファイル>` |
| 描画・音声の自動チェック | `test/interactive/` | `ruby -Ilib test/interactive/test_sprite_interactive.rb --auto` など（`font` / `sprite` / `rendertarget` / `shader` / `lazy` / `sound` が `--auto` 対応） |
| 目視・聴感の確認 | `test/interactive/` | `--auto` なしで実行（SPACE で次へ、ESC で終了） |
| 手動確認・Windows 検証 | `test/manual/` | [`test/manual/README.md`](test/manual/README.md) |
| ネイティブ層の単体チェック | `test/native/` | 各ファイル冒頭のビルドコマンド |

補足：

- 音声を使うテストは、リポジトリ直下の `resources/` に音声素材があるときだけ
  実行されます（素材は再配布できないため同梱していません。無ければスキップ）。
  必要なファイル名と入手先は [`test/README.md`](test/README.md#音声素材resources) にあります。
- 稀にしか起きない異常終了を調べるときは
  `ruby test/manual/repeat_unit_tests.rb 10` で全ファイルを繰り返し実行できます。
- 画面の描画結果そのもの（ピクセル）と音は、単体テストでは確認していません。
  描画・音声まわりを変更したら `--auto` と目視・聴感の確認もおすすめします。

### パッケージ作成

ソース gem には外部ライブラリのソースを同梱するため、先に `fetch_vendor` を
実行しておく必要があります（取得していない場合、`gem build` はエラーで止まります）。

```sh
script/fetch_vendor.sh                    # Windows は script\fetch_vendor.bat（初回のみ）
gem build dxruby_gl.gemspec               # ソース gem（dxruby_gl-0.1.0.gem）
bundle exec rake package:arm64-darwin     # macOS Apple Silicon 用バイナリ gem
bundle exec rake package:x64-mingw-ucrt   # Windows x64 用バイナリ gem
```

バイナリ gem は、その場でビルドしたネイティブライブラリを同梱します（対象の
プラットフォーム上で実行してください）。他のプラットフォーム向けは
`DXRUBY_GL_PLATFORM=<platform> rake package:binary` です。
作成後は、OS 標準以外のライブラリに依存していないことを
`otool -L`（macOS）/ `ldd`（Linux / MSYS2）で確認します。

### API リファレンスの生成

```sh
bundle exec rake rdoc        # rdoc/index.html に生成（対象は .document に列挙）
```

リファレンスには dxruby_gl 自身の説明を含めます（`lib/` のコメント、README、
`doc/limitation.md`、`doc/lazy_render.md`、`doc/Shader*.md`）。
補足：オリジナルのリファレンスを基にした `doc/Window.md` などは、dxruby_gl と異なる記述を含むため対象にしていません。

`lib/` の公開メソッドには RDoc 形式のコメントを付けています。公開 API を追加・変更
したときは、コメントと `doc/limitation.md`（オリジナルとの差異がある場合）の更新もおすすめします。
名前が `_` で始まるメソッドは内部用で、リファレンスには載せていません（`:nodoc:`）。

### 開発するときの約束ごと

各項目の理由は実装コメントや `doc/*` も参照してください。

- **FFI の境界**: ネイティブ関数の公開は `ext/dxruby_gl/dxruby_gl.cpp` の
  `extern "C" DXRUBY_EXPORT` に集約し、`lib/dxruby_gl.rb` の `attach_function` と
  引数の数・型を一致させます（不一致はクラッシュの原因になるため）。公開関数は NULL を渡されても落ちないようにします。
- **文字列**: ネイティブ層に渡す文字列はすべて UTF-8 です（`DXRuby._to_utf8`）。
- **引数の検証は Ruby 側**で行い、失敗は `DXRuby::DXRubyError`（型の誤りは
  `TypeError`）で知らせます。`dispose` 後の操作は例外にします。
- **ネイティブオブジェクトの寿命**: 描画の予約はネイティブ側が生ポインタで持つので、
  描画元は描画が終わるまで Ruby 側で保持します（`DXRuby::NativeLifetime`）。
  GC による解放はフレームの境界で、ウィンドウを作ったスレッドで行います。
- **終了処理**: GL / GLFW / 音声の後始末は Ruby の終了フックから明示的に行います。
  静的デストラクタでは行いません（Windows での終了時ハングを避けるため）。
- **ウィンドウ座標**は、タイトルバーを含むウィンドウ全体の左上を基準にします。
- **ヘッダオンリーのライブラリ**の実装を定義する翻訳単位は 1 つだけにします。

---

## 利用しているライブラリ

ネイティブ層は以下の外部ライブラリを使用しています（`ext/dxruby_gl/vendor/`）。

| ライブラリ | 用途 | 版 |
|---|---|---|
| [glad](https://github.com/Dav1dde/glad) | OpenGL 3.3 Core ローダ（HEADER_ONLY 生成物） | 2.0.8 |
| [GLFW](https://github.com/glfw/glfw) | ウィンドウ・入力（キーボード/マウス/ジョイスティック） | 3.5.1 |
| [linmath.h](https://github.com/datenwolf/linmath.h) | 行列・ベクトル演算 | `3eef8284` |
| [miniaudio](https://github.com/mackron/miniaudio) | 音声デコード・再生エンジン | 0.11.25 |
| [stb](https://github.com/nothings/stb) | 画像読み込み（`stb_image`）、TrueType（`stb_truetype`） | `2c980bb5` |
| [nativefiledialog-extended](https://github.com/btzy/nativefiledialog-extended) | ファイル・フォルダダイアログ | `5381ddbf` |
| [TinySoundFont](https://github.com/schellingb/TinySoundFont)（`tsf.h`＋`tml.h`） | MIDI シンセサイザ＋SMF パーサ | `853a0a1` |
| [GeneralUser GS](https://www.schristiancollins.com/generaluser)（`GeneralUser-GS.sf2`） | MIDI 合成用 SoundFont（gem 同梱、`lib/dxruby_gl/`） | r6 相当 |

## ライセンス

- 本プロジェクト自体は MIT ライセンスです（`LICENSE` を参照）。オリジナルの DXRuby を移植・改変した
  部分については DXRuby のライセンス（zlib/libpng、`LICENSE-DXRuby.txt`）にも従います（[クレジット](#クレジット)を参照）。
- 上記の利用ライブラリ・音源は**それぞれのライセンスに従います**。
  主な同梱物のライセンス文書:
  - `ext/dxruby_gl/vendor/tinysoundfont/LICENSE`（TinySoundFont, MIT）
  - `ext/dxruby_gl/vendor/glad/include/glad/gl.h` の冒頭（glad の生成物）
  - `lib/dxruby_gl/GeneralUser-GS-LICENSE.txt`（GeneralUser GS License v2.0。
    ソフトウェアへの組み込み・改変・商用利用可。クレジット表記は同ファイル参照）
  - その他の vendored 依存は `fetch_vendor` で取得した各 `vendor/<name>/` 配下の
    ライセンス文書を参照（例: miniaudio、stb、GLFW、nativefiledialog-extended）。
    ソース gem にはこれらのライセンス文書も同梱しています。

## クレジット

dxruby_gl は、[DXRuby](https://github.com/mirichi/dxruby)（Copyright (c) 2012 DXRubyDevelopers、
zlib/libpng ライセンス）の API を再実装したものです。次のものはオリジナルを移植・改変したもの、
または基にしたものです。DXRuby のライセンス文は [`LICENSE-DXRuby.txt`](LICENSE-DXRuby.txt) にあります。

- `samples/` のサンプル（オリジナルのサンプルを移植。画像はプログラムで描いたものに置き換え）
- `SoundEffect` の波形合成や `Matrix` / `Vector` など、オリジナルの実装を参考に移植した処理
- `doc/` のうち、オリジナルのリファレンス（公開されている Web ページ）とソースコードを基に作成し、
  手を加えた API 仕様（`doc/Window.md` など。各文書の冒頭に注記があります）

DXRuby の開発者の皆様に感謝します。
