# 遅延VRAM転送（lazy VRAM upload / dirty flag方式）

本書は dxruby_gl 独自の内部機能である「Image 描画命令の遅延VRAM転送」に
ついて、開発者向けに仕様・必要性・実装・制限をまとめたものである。
Ruby API には影響しない。内部実装の説明のため、細部（High-DPI 時の経路や
`Texture::EnsureUploaded` の扱いなど）は現在のソースと異なる場合がある。
正確な動作は `ext/dxruby_gl/texture.cpp` などのソースを参照のこと。

## 1. 概要

`Image` に対する描画命令（`fill` / `line` / `box` / `circle` / `triangle` /
`draw` / `copy_rect` / `set_pixel` / `draw_font` 等）は、システムメモリ
（CPUミラー）上の画素だけを書き換えて `dirty` フラグを立てる。
VRAM（OpenGLテクスチャ）への転送は行わない。

GPU がその画像を実際に描画で使う直前（`RenderTarget::Render` 内の
`RenderDraw` / `RenderDrawEx` / `RenderTile` / `RenderMorph`）でのみ、
`dirty` が立っていれば `glTexSubImage2D` で転送し、成功したらフラグを倒す。
変更がなければ転送は発生しない。

## 2. 必要性・背景

旧実装では、1回の描画命令ごとに次の処理を行っていた
（`ext/dxruby_gl/image.cpp` の旧 `ReadTexturePixels` / `WriteTexturePixels`）。

1. `glGetTexImage` でテクスチャ**全体**を VRAM→RAM にダウンロード
2. CPU で画素加工
3. 再度 `glGetTexImage` で全体ダウンロード → 部分書き戻し →
   `glTexSubImage2D` で**全体**を RAM→VRAM にアップロード

すなわち1命令あたりダウンロード×2＋アップロード×1（いずれもフルサイズ）。
`glGetTexImage` は GPU パイプラインの同期待ちを伴う最も高コストな呼び出しの
1つであり、特に次の使い方が破綻していた。

- `set_pixel` 1px でもフル転送×3回相当
- `get_pixel` 1px 読み取りでもフルダウンロード×1回（ループで使用不能）
- `box`（`line`×4分解）、`triangle`（`line`×3分解）は倍率が掛かる
- 毎フレーム手続き描画する動的アセット（ミニマップ、エフェクトバッファ等）
  では60fpsの障害になる

新方式では N 回連続描画がダウンロード0回＋アップロード最大1回になる。
静的アセット（ロード後に変更なし）は `dirty=false` のままなので、
従来と同等コストでデメリットはない。

## 3. 仕様

### 3.1 正本と所有権

- `Image` 系テクスチャは **CPU 所有**である。正本は `Texture::pixels`
  （RGBA、`row 0 = 画像上端`）であり、VRAM は遅延コピーにすぎない。
- `RenderTarget` 系テクスチャは **GPU 所有**であり、本方式の対象外である
  （FBO への描画結果が正本）。`pixels` は空、`dirty` は未使用。
- GPU から `Image` テクスチャへ書き込む経路は存在しない。
  書き込み先になれるのは `RenderTarget` のみとする。
  将来 `Image` 自体をレンダー先にする機能を追加する場合は、
  双方向同期が必要になるため本設計の見直しが必要である。

### 3.2 dirty フラグの配置

- フラグとミラーは `Image` 単位ではなく **`Texture` 単位**で保持する。
  `Image_SliceShared`（および `slice_tiles(..., true)`、
  `Image.load` の切り出し）が `Texture` を `refcount` 共有するため、
  `Image` 単位では別ビューからの書き換え整合性が取れない。

### 3.3 フラッシュ点（唯一の転送箇所）

`ext/dxruby_gl/render_target.cpp` の遅延レンダリング実行時の4箇所でのみ
`Texture::EnsureUploaded()` を呼ぶ。

| 箇所 | 用途 |
|------|------|
| `RenderDraw` | `draw`（等倍・α・加算・減算） |
| `RenderDrawEx` | `draw_scale` / `draw_rot` / `draw_ex` |
| `RenderTile` | `draw_tile`（ループ内の各タイル画像ごと） |
| `RenderMorph` | `draw_morph`（Image 版） |

`Sprite::draw` → `rt->DrawImage` は遅延リストに積むだけで即時バインド
しないため、ここでのフラッシュは不要である（zソート後の `Render*`
時点で有効になる）。これが「使う直前」の定義である。

`Renderer::DrawTexturedQuad*` 層には `tex_id`（整数）しか届かないため、
ここではフラッシュできない。**新規に `gl_id` を直接触る描画経路を
追加してはならない。** 追加する場合は上記4箇所と同様に
`Image* → Texture* → EnsureUploaded()` の形を踏襲すること。

### 3.4 CPU 読み取り（転送しない操作）

次は `EnsureUploaded` を呼ばない（無駄なアップロードを避ける）。

- `get_pixel` / `[]` / `compare`：ミラー直読
- `save`：ミラーからビュー領域を切り出して保存
- `slice` / `dup` / `copy_rect`・`draw` の src 読み／
  `change_hls` / `flush`（`dup` 後の加工）

純粋な CPU 連鎖（例：`dup → change_hls → save` で一度も描画しない）は
VRAM 転送ゼロで完結する。

## 4. 実装の説明

対象ファイル: `ext/dxruby_gl/texture.h`, `ext/dxruby_gl/texture.cpp`,
`ext/dxruby_gl/image.cpp`, `ext/dxruby_gl/render_target.cpp`。

### 4.1 `Texture` 構造体（`ext/dxruby_gl/texture.h`）

```cpp
struct Texture {
    unsigned int gl_id;
    int width, height;
    int refcount;
    bool render_target;            // true: GPU 所有（FBO）、ミラーなし
    std::vector<uint8_t> pixels;   // CPU ミラー（Image 系のみ、w*h*4 RGBA）
    bool dirty;                    // true: pixels が VRAM より新しい

    void MarkDirty() { if (!render_target) dirty = true; }
    bool EnsureUploaded();         // GL コンテキスト必須
    ...
};
```

- `Create(w, h, false)`：ミラーをゼロ初期化（透明）＋ `dirty=true`。
  VRAM は `glTexImage2D(nullptr)` のゴミのままだが、初回
  `EnsureUploaded` でゼロ透明が上がるため定義は明確である。
- `CreateFromData`：ミラーにコピー（3ch 入力は α=255 で RGBA 展開）＋
  `dirty=false`（同期済み）。
- `Create(w, h, true)`（RT 用）：従来通り。ミラーは空。
- `EnsureUploaded()`：`render_target`／`!dirty` なら何もせず true。
  それ以外はフル `glTexSubImage2D` 後に `dirty=false`。

### 4.2 `Image_*` の分類（`ext/dxruby_gl/image.cpp`）

全関数は CPU のみで動作し、GL 呼び出しを含まない
（`<glad/gl.h>` の include も削除済み）。

- 1画素・図形描画（`SetPixel/Fill/Clear/DrawLine/DrawBox/DrawBoxFill/
  DrawCircle/DrawCircleFill/DrawTriangleFill/DrawFont/SetColorKey`）：
  共有ミラーへ直接書き込み、最後に `MarkDirty()` 1回。
  `DrawBox` / `DrawTriangle` の `DrawLine` 分解は残してよい
  （フラグは冪等で転送コストが消えるため）。
- `CopyRect`（上書き）/`DrawImageRect`（α合成）：
  src 領域をテンポラリにスナップしてから dst へ書き戻す。
  同一テクスチャ上の重なりコピー（共有ビュー同士など）を
  決定的に扱うためである。dst 側 `MarkDirty()`。
- `Slice`（deep copy）/`Dup`/`CreateFromArray`/`ChangeHLS`/`Flush`：
  ミラー間 `memcpy`／加工のみ。新規側は `MarkDirty()`。
- オフセット則：全アクセスは
  `((image->y + y) * tex->width + (image->x + x)) * 4`
  に統一する。ストライドは `tex->width` であり `image->width` ではない。
  `SliceShared` ビューは同一ミラーを別 `x,y,w,h` で見るだけなので
  自動的に一貫する。
- Y 規約は不変：Image 系は無反転（`row0 = 上端 = GL 下端`）。
  `RenderTarget::ToImage` の上下反転と RT 描画の V 反転 UV は存置する。

### 4.3 `RenderTarget::ToImage`

RT（GPU 正本）からの `glGetTexImage` は残す。
ただし新規 `Image` への書き戻しは `glTexSubImage` 直叩きではなく、
ミラーへの `memcpy` ＋ `MarkDirty()` とする（アップロードは次回描画時）。

## 5. Ruby 側の使い方（変更なし）

API 互換であり、利用コードの変更は不要である。
特に効果が大きいパターン：

- 毎フレーム `Image` に手続き描画して `Window.draw` する
  （旧方式では毎フレーム DL+UL、本方式では CPU 書き＋UL最大1回）
- `get_pixel`／`[]` のループ（ドット衝突判定等）
  （旧方式では1画素ごとにフルダウンロードだった）
- `dup → change_hls/flush → save` 等の CPU 連鎖（転送ゼロ）

`slice` は deep copy（独立）、`slice_tiles(..., true)` と
`Image.load(path, x, y, w, h)` の切り出しは共有ビューである点は
従来通りである（共有ビュー間の書き換えは相互に可視）。

## 6. 既知の制限・注意

1. **メモリ二重化**：`Image` 系テクスチャは RAM に `W×H×4` byte を
   常時保持する（例：640×480 で約 1.2MB）。「静的画像のミラー破棄」
   等の節約機構は意図的に作っていない。将来の発展課題とする。
2. **転送粒度はテクスチャ全体**：単一フラグのため、1px 変更でも
   フルアップロードが1回発生する。現状比では大幅改善であり、
   dirty rect＋部分 `glTexSubImage` は将来の発展形とする。
3. **フラッシュ漏れは表示 stale になる**：`gl_id` を使う新規経路の
   追加時は §3.3 の規則を必ず守ること。`pixels` を直接触ったら
   必ず `MarkDirty()` すること（将来は private 化＋アクセサ経由化を推奨）。
4. **CPU ブレンドコストは残る**：`draw` のα合成二重ループ自体は
   CPU `O(W×H)` のままである。転送改善とは別課題
   （FBO による GPU ブリット化）として切り分ける。
5. **スレッド安全性**：Ruby GVL＋単一 GL スレッドを前提とする。
   `dirty` にアトミック性はない。
6. **コンテキスト必須箇所**：`Texture::Create/CreateFromData` と
   `EnsureUploaded` は GL コンテキストを要する。
   画素加工系（`fill` 等）はコンテキスト不要である。

## 7. 検証方法

- 単体テスト：`test/unit/test_lazy_unit.rb`
  （`ruby -Ilib test/unit/test_lazy_unit.rb`。GL コンテキストのためウィンドウを
  自動生成・終了するが、キー操作は不要。`rake test` では除外され、
  `rake test:all` で実行される）
- 対話テスト：`test/interactive/test_lazy_interactive.rb`
  （リポジトリルートから `ruby -Ilib test/interactive/test_lazy_interactive.rb`。
  `--auto` で自動チェックのみ、`LAZY_PAGE_DUMP=1` で各ページの
  ヘッドレス描画検証）
- 詳細な実行手順・評価フォームは `test/README.md` を参照。
