# test/manual - 手動確認スクリプトと Windows での確認手順

自動テスト（`rake test` / `rake test:all`）では確かめられないものを、人が
実行して確認するためのスクリプトです。すべてリポジトリのルートで実行します。

| スクリプト | 目的 | 合格 |
|---|---|---|
| `repeat_unit_tests.rb [周回数] [ファイル名...]` | 単体テストを繰り返し実行し、稀な強制終了・ハングを記録する | 最後に `ALL OK` |
| `windows_path_check.rb` | 日本語パスでの画像・音声・フォント入出力（Windows の UTF-16 経路） | 最後に `ALL OK` |
| `gc_check.rb` | GC によるネイティブオブジェクトの解放（生存数が増え続けない） | 最後に `OK (bounded)` |

## Windows での確認手順

Windows で一通りの動作を確かめる手順です。変更を加えたときや、異常終了などの
不具合を報告するときに使ってください。PowerShell で、リポジトリのルートから実行します。

### 0. 異常終了の記録を残す準備（最初に1回）

異常終了は、あとから原因を追うのが難しい不具合です。起きたときに落ちた場所が
分かるよう、先に次のどちらか（できれば両方）を用意しておくことをおすすめします。

**A. クラッシュダンプを保存する（管理者の PowerShell で1回）**

```powershell
$k = 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps\ruby.exe'
New-Item -Path $k -Force | Out-Null
New-ItemProperty -Path $k -Name DumpFolder -Value 'C:\dxruby_gl_dumps' -PropertyType ExpandString -Force | Out-Null
New-ItemProperty -Path $k -Name DumpType  -Value 1  -PropertyType DWord -Force | Out-Null   # 1 = ミニダンプ
New-ItemProperty -Path $k -Name DumpCount -Value 10 -PropertyType DWord -Force | Out-Null
```

以後、`ruby.exe` が異常終了すると `C:\dxruby_gl_dumps` に `.dmp` が残ります。
検証が終わったら `Remove-Item -Path $k -Recurse` で元に戻せます。

**B. 設定なしで取れる情報**

- 異常終了の直後に、落ちたモジュールと位置をイベントログから取り出せます。

  ```powershell
  Get-WinEvent -FilterHashtable @{LogName='Application'; Id=1000} -MaxEvents 5 |
    Format-List TimeCreated, Message | Out-File crash_events.txt -Encoding utf8
  ```

- Ruby 自身が検出したクラッシュ（`[BUG] Segmentation fault`）は標準エラーに
  バックトレースが出ます。下の手順 3 のスクリプトは出力をすべてファイルに
  保存するので、これも残ります。

### 1. ビルドする

```powershell
bundle install
script\fetch_vendor.bat      # 初回のみ（vendor/ が無いとき）
bundle exec rake compile
```

音声を使うテストは `resources\` の音声素材（リポジトリには含まれません。
[test/README.md](../README.md#音声素材resources) を参照）が必要です。無い場合は
該当テストがスキップされます（`test_sound_unit.rb` の skips が 0 でなくなります）。

### 2. 通常のテスト

```powershell
bundle exec rake test
bundle exec rake test:all    # ウィンドウが開閉します
```

### 3. 繰り返し実行（稀な異常終了の確認）

```powershell
bundle exec ruby test/manual/repeat_unit_tests.rb 10
```

- 全ファイルを10周します（数分〜十数分）。最初に表示される `logs:` のフォルダに、
  プロセスごとの出力と `summary.txt` が保存されます。
- `ALL OK` なら合格です。
- `NG` が出たら、そのフォルダごと（`summary.txt` と該当の `.log`）と、手順 0 の
  `.dmp` / `crash_events.txt` を保存してください。終了状態は次のように表示されます。
  - `exit 0xC0000005` など: Windows の異常終了コード（アクセス違反など）
  - `TIMEOUT (hang; killed)`: 300 秒たっても終了しなかった（ハング）
  - `exit 1`: テストの失敗（クラッシュではない）。`.log` に失敗内容があります

### 4. 描画・音声の自動チェック

```powershell
foreach ($t in 'font','sprite','rendertarget','shader','lazy','sound') {
  bundle exec ruby -Ilib "test/interactive/test_${t}_interactive.rb" --auto
}
```

それぞれ最後に `AUTO: n/n passed` と出れば合格です。`test_image_interactive.rb`
などその他の対話テストは `--auto` に対応していません（キー入力待ちになります）。

### 5. 手動スクリプト

```powershell
bundle exec ruby -Ilib test/manual/windows_path_check.rb
bundle exec ruby -Ilib test/manual/gc_check.rb
```

### 不具合を報告するときに添付してほしいもの

- 手順 2〜5 のうち不合格だったものと、その出力
- 手順 3 の `summary.txt`（コミットと Ruby のバージョンが記録されています）
- 異常終了があった場合: 該当の `.log`、`.dmp`、`crash_events.txt`、そのとき使った
  `ext\dxruby_gl\dxruby_gl.dll`（ダンプの位置を対応づけるために必要です）
