
# 依存関係

`ext/dxruby_gl/vendor/` 配下に配置する。`glad` と `tinysoundfont` はリポジトリに同梱する。
それ以外は `.gitignore` 対象のため、下表の版固定で取得する
（`script/fetch_vendor.sh` / `script\fetch_vendor.bat` が、固定した版だけを履歴なしで取得する）。

| 依存 | 入手元 | 版固定 | 配置先 |
|------|--------|--------|--------|
| glad | https://github.com/Dav1dde/glad （オンラインジェネレータ経由で生成） | glad 2.0.8 / `gl:core=3.3` / `HEADER_ONLY`（生成済みヘッダを同梱） | `vendor/glad` |
| glfw | https://github.com/glfw/glfw | タグ `3.5.1` | `vendor/glfw-3.5.1` |
| linmath.h | https://github.com/datenwolf/linmath.h | コミット `3eef82841046507e16a0f6194a61cee2eadd34b3` | `vendor/linmath` |
| miniaudio | https://github.com/mackron/miniaudio | タグ `0.11.25` | `vendor/miniaudio-0.11.25` |
| stb | https://github.com/nothings/stb | コミット `2c980bb59875b0d32144a71867fbdebb2f77cd20` | `vendor/stb-master` |
| nativefiledialog-extended | https://github.com/btzy/nativefiledialog-extended | コミット `5381ddbf0b33d3b7b4c5679b0e796d77848a158d` | `vendor/nativefiledialog-extended-1.3.0` |
| tinysoundfont (TinySoundFont + TinyMidiLoader) | https://github.com/schellingb/TinySoundFont | コミット `853a0a1`（`tsf.h`＋`tml.h`＋`LICENSE` のみ同梱。glad と同様、fetch対象外） | `vendor/tinysoundfont` |

## 取得方法

macOS / Linux:

```
$ script/fetch_vendor.sh
```

Windows:

```
> script\fetch_vendor.bat
```

手動で取得する場合は、下表の版をチェックアウトする（例）:

```
> git clone https://github.com/glfw/glfw.git ext/dxruby_gl/vendor/glfw-3.5.1
> git -C ext/dxruby_gl/vendor/glfw-3.5.1 checkout 3.5.1
# （以下、同表の通り）
```

## glad について

- `glad` はオンラインジェネレータ経由でなければ取得できないため、
  事前に自動生成したヘッダを `vendor/glad` に同梱する（`.gitignore` 対象外）。
- 再生成する場合の条件: `gl:core=3.3` / `HEADER_ONLY` /
  http://glad.sh/#api=gl%3Acore%3D3.3&extensions=&generator=c&options=HEADER_ONLY
  - ブラウザを使って WebUI から入手する場合
    1. [WebUI](http://glad.sh/#api=gl%3Acore%3D3.3&extensions=&generator=c&options=HEADER_ONLY)にアクセス
    2. 画面下部の `generate` ボタンを押し、ZIPファイルとして入手
    3. 得られたZIPを `vendor/glad`フォルダ中で展開する
  - curlを使って直接入手する場合`vendor/glad`フォルダ中で以下を実行
    ```
    $ curl https://gen.glad.sh/generate -s -o /dev/null -w 'curl -o glad.zip %{redirect_url}glad.zip' --data-raw 'generator=c&api=egl%3Dnone&api=gl%3D3.3&profile=gl%3Dcore&api=gles1%3Dnone&profile=gles1%3Dcommon&api=gles2%3Dnone&api=glsc2%3Dnone&api=glx%3Dnone&api=vulkan%3Dnone&api=vulkansc%3Dnone&api=wgl%3Dnone&options=HEADER_ONLY' | sh && tar xf glad.zip
    ```
  - Windows PowerShell の場合は `vendor/glad/download.ps1` を使う
