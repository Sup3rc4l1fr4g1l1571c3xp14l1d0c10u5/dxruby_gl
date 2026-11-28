# DXRuby GL テスト・サンプル実行ガイド

## 前提条件

1. Ruby + ffi gem がインストール済みであること (`bundle install`)
2. ネイティブライブラリをビルド済みであること（リポジトリルートで
   `script/fetch_vendor.sh`（Windows は `script\fetch_vendor.bat`）のあと
   `bundle exec rake compile`。手順はルートの [README.md](../README.md#ビルド) を参照）

以下の説明にある「DLL」は、ビルドしたネイティブライブラリ（Windows は
`dxruby_gl.dll`、macOS は `dxruby_gl.dylib`、Linux は `dxruby_gl.so`）のことです。

## 音声素材（resources/）

音声を再生するテスト・サンプルの一部は、リポジトリ直下の `resources/` に置いた
音声ファイルを使います。素材は再配布できないためリポジトリには含めていません
（`.gitignore` 対象）。ファイルが無い場合、該当するテストはスキップされ、
サンプルはその音を鳴らさずに動きます。

| ファイル名 | 使う形式 | 入手先 |
|---|---|---|
| `maou_se_system49.wav` | WAV（効果音） | [魔王魂](https://maou.audio/) の効果音素材 |
| `maou_game_battle21.ogg` / `maou_game_battle21.mp3` | OGG / MP3（BGM） | [魔王魂](https://maou.audio/) の BGM 素材 |
| `maou_game_boss08.mid` | MIDI | [魔王魂](https://maou.audio/) の BGM 素材（MIDI 版） |
| `hires_sample_44_1kHz_24bit.flac` | FLAC（24bit） | 任意の 44.1kHz / 24bit の FLAC ファイル |

同じ素材が手に入らない場合は、同じ形式の任意の音声ファイルを上記のファイル名で
置いても構いません（素材の利用規約は各配布元に従ってください）。

## ユニットテスト実行（ウィンドウ不要）

```
cd <リポジトリルート>
  ruby test/unit/test_unit.rb
  ruby test/unit/test_window_unit.rb
  ruby test/unit/test_shader_unit.rb
  ruby test/unit/test_image_unit.rb
  ruby test/unit/test_lazy_unit.rb
  ruby test/unit/test_font_unit.rb
  ruby test/unit/test_sprite_unit.rb
  ruby test/unit/test_rendertarget_unit.rb
  ruby test/unit/test_sound_unit.rb
  ruby test/unit/test_input_unit.rb
  ruby test/unit/test_color_unit.rb
  ruby test/unit/test_circle_unit.rb
  ruby test/unit/test_blit_unit.rb
  ruby test/unit/test_blend_unit.rb
```

- `rake test` は上記のうちウィンドウ不要の全件（`test_lazy_unit.rb` を除く）
  をまとめて実行します。`rake test:all` は遅延テストも含めて全件実行します
  （要ディスプレイ＋GLコンテキスト）。
- `test_unit.rb`: MatrixやCollisionの数学ロジック、カラー変換などをテストします。
  DLLが不要なため、ビルドなしで実行できます。
- `test_window_unit.rb`: Window API のウィンドウ不要部分
  （pending設定、定数値、blend変換、フィルタ変換、開閉状態等）をテストします。
  FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
- `test_image_unit.rb`: Image API のウィンドウ不要部分
  （メソッド・別名の存在、`[]` のarity、色変換ヘルパー、
  perlin系の値域・決定性）をテストします。
  FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
  ピクセル操作等のGLが必要な検証は `test_image_interactive.rb` で行います。
- `test_shader_unit.rb`: Shader API のウィンドウ不要部分
  （クラス・メソッド・別名の存在、純 Ruby 対応表、
  GL 初期化前に送出される引数検証）をテストします。
  FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
  生成・描画・ピクセル検証は `test_shader_interactive.rb` で行います。
- `test_lazy_unit.rb`: 遅延VRAM転送の自動テスト（キー操作不要で自動終了）。
  新規透明・fill・set_pixel分離・連続書き換え・box/circle輪郭・
  deep slice独立性・共有タイル一貫性（双方向・元dispose後も維持）・
  copy_rect・draw（α合成含む）・set_color_key・flush・共有ビュー保存往復・
  描画前後のCPU不変性・RenderTarget#to_image を検証する。
  テクスチャ生成にGLを要するためウィンドウを自動生成・終了する
  （他の *_unit.rb と異なりウィンドウ不要ではない）。
  終了時は `Minitest.after_run` で `Window._shutdown` する
  （miniaudio停止漏れの終了ハング防止）。
  DLLのビルドが必要（未ビルド時はスキップ）。
  仕様は `doc/lazy_render.md` を参照。
  目視確認は `test_lazy_interactive.rb` で行う。
- `test_font_unit.rb`: Font API のウィンドウ不要部分
  （メソッド・別名・`FontInfo` の存在、`DXRubyError` の定義、
  引数個数エラー、`install` のバリデーション）をテストします。
  FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
  生成・メトリクス・描画の検証は `test_font_interactive.rb` で行います。
- `test_sprite_unit.rb`: Sprite API のウィンドウ不要部分
  （メソッドの存在、`shader` 既定値・格納、`new` の各形式、
  `blend` シンボル保持、`center` 既定値、`draw`/`update`/`vanish` の
  戻り値、`update`/`draw`/`clean` の汎用性、画像なしの衝突判定ロジック、
  `check` のコールバック仕様、`collision` クリア、`param_hash`）を
  テストします。FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
  画像・描画パスの検証は `test_sprite_interactive.rb` で行います。
- `test_rendertarget_unit.rb`: RenderTarget API のウィンドウ不要部分
  （メソッド・別名の存在、引数形状、`_blend_to_int`、
  Shader API 形状）をテストします。
  FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
  生成・描画・ピクセル検証は `test_rendertarget_interactive.rb` で行います。
- `test_input_unit.rb`: Input API のウィンドウ不要部分
  （doc記載メソッド・camelCase別名の存在、K_*/P_*/M_*/IDC_* 定数値、
  引数バリデーション、無入力時の既定状態、setter系の self 返却・往復）を
  テストします。FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
  押下・トリガー・リピートの状態遷移は `test/native/test_input_trigger.cpp`
  （ヘッドレスC++ハーネス）で検証します。
  実機の押下確認は `test_input_interactive.rb` で行います。
- `test_color_unit.rb`: ARGB 契約テスト（DLL・ウィンドウ不要）。
  Ruby 側 `_color_to_uint` とネイティブ側 color helper
  （`ext/dxruby_gl/common.h`）が同一の `0xAARRGGBB` 契約を満たすことを固定します。
  ネイティブ側の直接検証は `test/native/test_color_helper.cpp` が担います。
- `test_circle_unit.rb`: Circle 描画 API 形状テスト（FFIバインディングの存在、
  Window／RenderTarget／Image の引数形状・別名）。GLピクセル結果は
  interactive で目視検証します。
- `test_blit_unit.rb`: Blit API 形状＋クリッピング契約テスト
  （`image.cpp` の `ClipBlitArgs` と同一式のリファレンス実装による境界値検証）。
  ピクセル等価は interactive で目視検証します。
- `test_blend_unit.rb`: Blend 集約の回帰テスト（DLL・ウィンドウ不要）。
  `DXRuby::Blend` 中央集約と `DXRuby._blend_to_int` が従来と同一の変換結果を
  返すことを固定します。
- `test_sound_unit.rb`: Sound／SoundEffect API のウィンドウ不要部分
  （定数 `TYPE_MIDI`/`TYPE_WAV`・`WAVE_*` の値、メソッド・別名の存在、
  廃止済み `volume=`/`loop=` の不在、引数バリデーション、既定値、
  設定値の保持・取得、再生・停止・同時再生、`load_from_memory`、
  MIDI実音再生、`dispose` 系、SoundEffect の波形生成・合成・保存・
  配列化・ループ再生・`disposed?`）をテストします。
  波形生成・合成・保存・配列化・バリデーションはオーディオ装置なしでも
  実行します。FFIバインディングをロードするためDLLのビルドが必要です
  （未ビルド時はスキップします）。ウィンドウは生成しません。
  miniaudio の再生に音声装置が必要なため、装置なし環境では再生を伴う
  テストをスキップします（形状・引数・波形データ系は実行します）。
  聴覚確認は `test_sound_interactive.rb` で行います。

## ビジュアルテスト実行（人間による目視確認）

```
ruby test/interactive/test_visual.rb
```

- `SPACE` : 次のテストへ
- `ESC` : 終了

各テストで表示内容が期待通りか目視確認してください。

## Input対話テスト実行（人間による目視確認）

```
ruby test/interactive/test_input_interactive.rb
```

- `Input.x`/`y`（カーソルキー）、key/pad/mouse の down/push/release、
  `keys`/`pads`/`pad_num`/`pad_axis`/`lstick`/`rstick`/`pov`/デジタル6種、
  マウス座標・ホイールのライブ表示＋方向インジケータ
- `R`: リピートON/OFF（Z長押しの連続発火を確認）、`F1`/`F2`: `set_config` 切替、
  `M`: カーソル中央移動、`H`: カーソル表示切替、`T`: カーソル形状切替、
  `V`: ホイールリセット、`C`: ラッチクリア、`ESC`: 終了
- `push?`/`release?` は単発フレームのため検出回数をラッチ表示します。
  クリック1回で push/release 各1増えるのが正常です。

## Input状態遷移テスト実行（ウィンドウ不要・自動）

リポジトリルートから（`rake compile` 済みであること。
MinGW-g++、RubyInstaller MSYS2 付属）：

```
g++ -std=c++17 -I ext/dxruby_gl -I ext/dxruby_gl/vendor/glfw-3.5.1/include test/native/test_input_trigger.cpp ext/dxruby_gl/input.cpp ext/dxruby_gl/build/vendor/glfw-3.5.1/src/libglfw3.a -lopengl32 -lgdi32 -luser32 -lkernel32 -o test_input_trigger.exe
./test_input_trigger.exe
```

- 合成GLFWイベントを直接注入し、マウス左右・キーの単発トリガー、
  オートリピート、`set_config` 経由の押下を26項目で検証します。
  ウィンドウは開きません（終了コード 0＝成功）。
  他の `test/native/*`（DLLリンク系・GL最小系）のビルド手順は
  各ファイル先頭の `Build` コメントを参照してください。

## Window対話テスト実行（人間による目視確認）

```
ruby test/interactive/test_window_interactive.rb
```

- Part 1: close_cancel デモ（Xボタンで閉じる操作→継続、`ESC`で次へ）
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - プロパティ表示 / ox・oyスクロール（矢印キー）/ 中心指定 /
    ブレンド・色 / フォント / タイル・モーフ /
    スクリーンショット（`S`）/ ダイアログ（`O`/`S`/`F`）

## Image対話テスト実行（自動＋目視確認）

```
ruby test/interactive/test_image_interactive.rb
```

- Part 1: GL自動チェック（起動時に実行、コンソールと0ページ目に結果表示）
  - `new`/`[]`/`compare`/`fill`/`clear`/図形描画/`copy_rect`/`draw`/
    `slice`/`dup`/`clone`/`slice既定引数`/`slice_tiles`/`flush`/`set_color_key`/
    `change_hls`/`create_from_array`/perlin系/`save`/`load`/
    `load_from_memory`/`load_tiles`/`delayed_dispose`/別名・スタブ
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - 自動チェック結果 / ピクセル操作 / 図形描画 / copy_rect・draw /
    共有タイル / flush・hls・colorkey / Imageフォント

## Lazy対話テスト実行（自動＋目視確認）

```
ruby test/interactive/test_lazy_interactive.rb
ruby test/interactive/test_lazy_interactive.rb --auto   # 自動チェックのみ（ウィンドウ表示なしで終了）
```

- Part 1: GL自動チェック（起動時に実行、コンソールと0ページ目に結果表示）
  - `test_lazy_unit.rb` と同等の検証をCHECKS形式で実施
    （新規透明・fill・連続書き換え・deep/共有スライス・
    copy_rect・draw・colorkey・共有ビュー保存往復・描画前後のCPU不変性）
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - 自動チェック結果 / 連続書き換え（毎フレーム100超の命令＋等倍・2倍表示）/
    共有タイル（原本追記がタイルに即時反映）/
    GPU同期（draw・draw_rot・RT経由to_imageの一致）
- `LAZY_PAGE_DUMP=1` を付けると各ページを2フレームずつ描画して
  自動終了します（キー入力不要のヘッドレス検証用）。

## Font対話テスト実行（自動＋目視確認）

```
ruby test/interactive/test_font_interactive.rb
ruby test/interactive/test_font_interactive.rb --auto   # 自動チェックのみ（ウィンドウ表示なしで終了）
```

- Part 1: GL自動チェック（起動時に実行、コンソールと0ページ目に結果表示）
  - `new`各形式・オプション/`get_width`（別名・改行無視・太字加算）/
    `info`（構造・例外）/`default`/`install`/
    サイズバリデーション/`dispose`系
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - 自動チェック結果 / サイズと名前 / 太さ・斜体・補正 /
    日本語と幅 / info / edge・shadowとImage描画

## Sprite対話テスト実行（自動＋目視確認）

```
ruby test/interactive/test_sprite_interactive.rb
ruby test/interactive/test_sprite_interactive.rb --auto   # 自動チェックのみ（ウィンドウ表示なしで終了）
```

- Part 1: GL自動チェック（起動時に実行、コンソールと0ページ目に結果表示）
  - `center` 既定値 / 画像矩形フォールバックの衝突判定 /
    `blend` シンボル＋変形描画 / `offset_sync` / `target` /
    RT画像スプライト / `alpha`・`visible` / `param_hash` /
    `dispose` / `update`・`draw`・`clean` 連携
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - 自動チェック結果 / 基本描画と変形 / ブレンド /
    中心とoffset_sync / 衝突判定（矢印キーで自機を移動）/
    RenderTarget連携
- `SPRITE_PAGE_DUMP=1` を付けると各ページを2フレームずつ描画して
  自動終了します（キー入力不要のヘッドレス検証用）。

## RenderTarget対話テスト実行（自動＋目視確認）

```
ruby test/interactive/test_rendertarget_interactive.rb
ruby test/interactive/test_rendertarget_interactive.rb --auto   # 自動チェックのみ（ウィンドウ表示なしで終了）
```

- Part 1: GL自動チェック（起動時に実行、コンソールと0ページ目に結果表示）
  - `new`（サイズ・bgcolor・バリデーション）/`width`/`height`/
    `bgcolor`/`min_filter`/`mag_filter`/`ox`/`oy`/
    プリミティブ全種/`draw`系（Image/RT・scale/rot/ex/shader）/
    `draw_ex`ブレンド・別名キー/`draw_font`厳密形・例外/
    `draw_tile`/`draw_morph`（Image/RT）/`discard`・`decide`の動作/
    `to_image`・`toImage`/`resize`/`update`・`clear`/
    `dispose`系
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - 自動チェック結果 / プリミティブ / 画像変形 /
    フォント / タイル・モーフ / ox・oyとdiscard（矢印キーでスクロール）/
    bgcolor・resize・to_image
- `RENDERTARGET_PAGE_DUMP=1` を付けると各ページを2フレームずつ描画して
  自動終了します（キー入力不要のヘッドレス検証用）。

## Shader対話テスト実行（自動＋目視確認）

```
ruby test/interactive/test_shader_interactive.rb
ruby test/interactive/test_shader_interactive.rb --auto   # 自動チェックのみ（ウィンドウ表示なしで終了）
```

- Part 1: GL自動チェック（起動時に実行、コンソールと0ページ目に結果表示）
  - `Core.new`（コンパイル・HLSL拒否・サンプラー・`param`）/
    `Shader.new`・`technique`・setter・getter/`dispose`系/
    `draw_shader`（パススルー一致・別名）/uniform
    （強制赤・float・int・texture・Matrix・Vector・上限・スナップショット）/
    `Window.draw_shader`/`draw_ex`（恒等・回転・エラー・alpha・blend）/
    RTソース・`repeat`/`Sprite#shader`（既定値・`param_hash`・描画一致・
    no-op・型エラー・`Sprite.draw`）
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - 自動チェック結果 / パススルー比較 / エフェクト
    （グレースケール・赤強調・波打ち）/ 変形＋テクスチャ合成 /
    Sprite連携
- `SHADER_PAGE_DUMP=1` を付けると各ページを2フレームずつ描画して
  自動終了します（キー入力不要のヘッドレス検証用）。

## Sound対話テスト実行（自動＋聴覚確認）

```
ruby test/interactive/test_sound_interactive.rb
ruby test/interactive/test_sound_interactive.rb --auto   # 自動チェックのみ（ウィンドウ表示なしで終了）
```

- Part 1: GL自動チェック（起動時に実行、コンソールと0ページ目に結果表示）
  - 定数 / `new` 既定値 / `set_volume`（別名・丸め）/ `pan` /
    `frequency` / `start`・`loop_start`・`loop_end`（別名含む）/
    `loop_count`（別名含む）/ 再生・停止・同時再生 /
    `load_from_memory`（別名・不正入力）/ MIDI実音再生（同梱SoundFont合成）/
    `dispose` 系 / SoundEffect読込 /
    SoundEffect波形生成（長さ・呼出回数・波形・合成・duty・保存往復・
    バリデーション）/ 生成音の再生・再開・停止・ループ
- Part 2: ページテスト（`SPACE`で次へ、`ESC`で終了）
  - 自動チェック結果 / BGM操作（音量・パン・ループ・周波数を聴き取り）/
    同時再生（Z連打の重ね掛け）/ メモリ再生 / MIDI再生（同梱SoundFont）/ 効果音 /
    波形生成（Z/X/C試聴・VでWAV保存）
- `SOUND_PAGE_DUMP=1` を付けると各ページを2フレームずつ描画して
  自動終了します（キー入力不要のヘッドレス検証用）。

## サウンドテスト実行（人間による聴覚確認、旧形式）

```
ruby test/interactive/test_sound.rb
```

- `B` : BGM再生 / `N` : BGM停止
- `Z` : WAV SE / `F` : FLAC SE
- `UP`/`DOWN` : 音量 / `LEFT`/`RIGHT` : パン

## サンプル実行

すべてのサンプルはリポジトリルートから実行してください。

```
# 最小サンプル：カーソルキーで移動
ruby samples/minsample.rb

# スプライト大量描画
ruby samples/sprite_simple.rb

# draw_morphデモ
ruby samples/biyo.rb

# マウス衝突デモ
ruby samples/iraira.rb

# スプライト衝突デモ
ruby samples/sprite_collision1.rb

# サウンドデモ
ruby samples/soundeffect.rb
```

## 既知の制限事項

| 機能 | 状態 | 備考 |
|------|------|------|
| SoundEffect 波形生成・合成・保存 | 実装済み | `new`/`add`/`save`/`to_a`/`play(loop)` 対応（詳細は `doc/limitation.md` §7） |
| Image#draw_font_ex | スタブ | edge・shadow無視、draw_fontへフォールバック（詳細は `doc/limitation.md` §3.3） |
| Image#effect_image_font | スタブ | 色付けのみの最小実装（詳細は `doc/limitation.md` §3.3） |
| Image save FORMAT_DDS | 未対応 | PNGとして保存（詳細は `doc/limitation.md` §3.5） |
| Window.min_filter/mag_filter | 対応 | 描画先RTのフィルタが画像・RT描画に反映（デフォルトTEXF_POINT）。フォント・シェーダは対象外 |
| Window.draw_font 拡縮・回転 | 未対応 | `:color`/`:z`のみ有効（詳細は `doc/limitation.md` §2.4） |
| Window.draw_ex `:shader` | 対応 | GLSLシェーダ描画（詳細は `doc/limitation.md` §8.1） |
| Shader (GLSL draw_shader) | 対応 | 素のGLSLフラグメント＋draw_shader/draw_ex（詳細は `doc/limitation.md` §8.1） |
| Sprite#shader/shader= | 対応 | draw_ex経由で描画（詳細は `doc/limitation.md` §5.1） |
| Sprite 回転矩形の衝突判定 | 近似 | 回転後のAABBで判定（詳細は `doc/limitation.md` §5.3） |
| Sprite 不均一拡縮の円判定 | 近似 | 平均半径で判定（詳細は `doc/limitation.md` §5.3） |
| Sprite image=RenderTarget | 制限あり | 等倍ブリットのみ（詳細は `doc/limitation.md` §5.4） |
| RenderTarget min_filter/mag_filter | 対応 | 描画先RTのフィルタが画像・RT描画に反映（デフォルトTEXF_POINT）。フォント・シェーダは対象外 |
| RenderTarget draw_shader | 対応 | GLSLシェーダ描画（詳細は `doc/limitation.md` §8.1） |
| RenderTarget draw_ex `:shader` | 対応 | GLSLシェーダ描画（詳細は `doc/limitation.md` §8.1） |
| RenderTarget draw_font 拡縮・回転 | 未対応 | `:color`/`:z`のみ有効（詳細は `doc/limitation.md` §8.3） |
| RenderTarget draw_morph `:color` | 未対応 | 無視される（詳細は `doc/limitation.md` §8.4） |

## テスト評価フォーム

`test/interactive/test_visual.rb` 実行時に以下を確認：

- [ ] ウィンドウが正常に開く
- [ ] Line/Box/Circle描画が正確
- [ ] 画像描画（Image.new/load）が正常
- [ ] CPUドロー（image.line/box/circle）が正常
- [ ] draw_ex（回転・拡縮）が正常
- [ ] フォント描画が読める
- [ ] RenderTargetへの描画と画面への合成が正常
- [ ] スプライトアニメーションが正常
- [ ] 音声ファイルが鳴る（WAV/OGG/MP3/FLAC）
 - [ ] キー入力・マウス入力が正しく検出される

## テスト評価フォーム（Input）

`test/interactive/test_input_interactive.rb` 実行時に以下を確認：

- [ ] カーソルキーで `Input.x`/`y` が -1/0/1 に変化する
- [ ] Z/X/C で `keys` と `pad_down?(B0-2)` が連動する（デフォルト割当）
- [ ] `F1` 後は A が `pad_down?(B0)` を押し、`F2` で Z に戻る
- [ ] `R` ON で Z 長押しの push カウントが増え続け、OFF で初回のみになる
- [ ] マウス移動で座標表示が追従し、左右中ボタンの down が連動する
- [ ] クリック1回でラッチの push/release が各1増える（左右中・キーZ・パッドB0）
- [ ] ホイール操作で wheel 値が変化し、`V` で 0 に戻る
- [ ] `M` でカーソルが中央へ移動する
- [ ] `H` でカーソル表示が切り替わる
- [ ] `T` でカーソル形状が変わる（対応外は矢印フォールバック）
- [ ] パッド接続時は `pad_num`・ボタン・軸表示が変化する
- [ ] Xボタンで `requested_close?` が検出され、ループが継続する
- [ ] `C` でラッチカウンタがクリアされる

## テスト評価フォーム（Window）

`test/interactive/test_window_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: Xボタンで閉じる操作をしてもループが継続し、検出回数が増える
- [ ] プロパティ表示がすべて正しく表示される
- [ ] ox・oyスクロールで描画全体がスクロールする
- [ ] 中心指定あり/なしで回転・拡縮の見た目が変わる
- [ ] ブレンド6種と色ティントの違いが分かる
- [ ] フォント描画（色・サイズ・edge・shadow）が正しい
- [ ] draw_font_ex で改行が無視される（"AB"と1行表示）
- [ ] タイル描画とモーフィングが表示される
- [ ] SキーでPNG/JPGが保存される
- [ ] O/S/Fキーで各ダイアログが開き、結果パスが表示される

## テスト評価フォーム（Image）

`test/interactive/test_image_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: 自動チェックが全件PASS（コンソールと0ページ目）
- [ ] ピクセル操作ページでグラデーションとcompare結果（true）が表示される
- [ ] 図形描画ページでline/box/circle/triangleが正しく描画される
- [ ] copy_rect/drawページでα無視とα合成の違いが分かる
- [ ] 共有タイルページで4分割タイルが隙間なく並ぶ
- [ ] flush/hls/colorkeyページで3種の色変換見本が表示される
- [ ] ImageフォントページでImage上に文字が描画される

## テスト評価フォーム（Lazy）

`test/interactive/test_lazy_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: 自動チェックが全件PASS（コンソールと0ページ目）
- [ ] 連続書き換えページでグラデーションが滑らかに流れ、円が動き、
      等倍・2倍の絵が一致する（frame数が進む）
- [ ] 共有タイルページで原本下部の白帯が動き、4タイル側にも反映される
- [ ] GPU同期ページでdraw等倍・draw_rot回転・RT経由to_imageの3種の円が
      同期して動き、枠と一致する

## テスト評価フォーム（Font）

`test/interactive/test_font_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: 自動チェックが全件PASS（コンソールと0ページ目）
- [ ] サイズと名前ページで16/24/48の3行の大きさが異なり、名前・属性が表示される
- [ ] 太さ・斜体・補正ページでBoldが太く、Italicが傾いて見え、幅の数値が太さ分だけ大きい
- [ ] 日本語と幅ページで日本語が読め、改行無視の2つの幅が一致（緑表示）する
- [ ] infoページで`A`と`あ`の7項目が表示される
- [ ] edge・shadowとImage描画ページで縁取り・影付き文字とImage上の文字が見える

## テスト評価フォーム（Sprite）

`test/interactive/test_sprite_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: 自動チェックが全件PASS（コンソールと0ページ目）
- [ ] 基本描画と変形ページで通常・回転・拡縮・中心指定・半透明の違いが分かる
- [ ] ブレンドページで6種の合成の違いが分かる
- [ ] 中心とoffset_syncページでOFF/ONの描画位置の違いが分かる
- [ ] 衝突判定ページで自機を動かすと当たった敵が黄色くなり、`check=`表示が切り替わる
- [ ] RenderTarget連携ページでRT上への描画結果とRT画像スプライトが見える

## テスト評価フォーム（RenderTarget）

`test/interactive/test_rendertarget_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: 自動チェックが全件PASS（コンソールと0ページ目）
- [ ] プリミティブページで点・線・矩形・円が見える
- [ ] 画像変形ページで等倍・半透明・加算・拡縮・回転・RT描画が見える
- [ ] フォントページで2行の文字（縁・影付き含む）が見える
- [ ] タイル・モーフページでタイルと2種のモーフが見える
- [ ] ox・oyページで矢印キーにより描画がスクロールする
- [ ] ox・oyページでdiscard側に青箱がなく、通常側に青箱がある
- [ ] bgcolor・resize・to_imageページで背景色・サイズ・画像化が表示される

## テスト評価フォーム（Shader）

`test/interactive/test_shader_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: 自動チェックが全件PASS（コンソールと0ページ目）
- [ ] パススルー比較ページで左右の絵が一致する
- [ ] エフェクトページでグレースケール・赤強調・波打ち（うねうね動作）が見える
- [ ] 変形＋テクスチャ合成ページで回転しながら2枚絵の混合比が往復し、
      alpha・add合成の絵が見える
- [ ] Sprite連携ページでshader付きスプライトが移動・回転・波打ちする

## テスト評価フォーム（Sound）

`test/interactive/test_sound_interactive.rb` 実行時に以下を確認：

- [ ] Part 1: 自動チェックが全件PASS（コンソールと0ページ目）
- [ ] BGM操作ページでB=再生・N=停止し、音量・パン・周波数の変化が聴き取れる
- [ ] BGM操作ページでL=無限ループ・K=1回再生の切り替えが反映される
- [ ] 同時再生ページでZ連打がエラーなく重なり、Xで全停止する
- [ ] メモリ再生ページでM=再生・S=停止し、ファイル再生と同じ音が出る
- [ ] MIDI再生ページでP→再生中・O→停止中と状態が変わり、実際に発音され、例外が出ない
- [ ] 効果音ページでX=再生・C=停止する
- [ ] 波形生成ページでZ/X/Cの3種の音色が聴き分けられ、VでWAVが保存される
