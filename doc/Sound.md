# `class Sound`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::Sound` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「6. Sound」を参照してください。

## Description
- BGMや効果音を外部ファイルから読み込んで扱うクラスです。
## Class Methods
### `Sound.new(path)`

#### Description

- ファイルを読み込み、Soundオブジェクトを生成して返します。
- ファイル形式は.mid（BGM用）と.wav（効果音用）に対応しています。

#### Parameters

- `path`: `String`
  - ファイルパス

### `Sound.load_from_memory(string, type)`

#### Description

- Stringオブジェクトでファイルデータを渡してSoundオブジェクトを生成します。
- typeはTYPE_MIDIとTYPE_WAVの定数で渡します。

#### Parameters

- `string`: `String`
  - 音のバイナリデータ
- `type`: `Constant`
  - 音の種類(TYPE_MIDI/TYPE_WAV)

#### Returns

- `Sound`

## Instance Methods
### `Sound#dispose`

#### Description

- selfのサウンドリソースを解放します。
- 使わなくなったデータをdisposeしておくとPCのメインメモリやサウンドメモリを節約することができ、GC時の負荷も軽くなります。
- dispose後、そのオブジェクトのメソッドを呼び出すと例外が発生します。

### `Sound#disposed?`

#### Description

- selfがdisposeされている場合に真を返します。

#### Returns

- `bool`

### `Sound#play`

#### Description

- 音を再生します。
- start、loopstart、loopend、loopcountをあらかじめ設定しておくと、部分ループなども可能となっています。
- 同時にいくつでも再生できます。
- Sound#loopCount=で設定しない限り、midファイルは無限ループ、wavファイルは1回の再生となります。

### `Sound#start=(pos)`

#### Description

- 再生開始位置を変更します。

#### Parameters

- `pos`: `Integer`
  - 再生開始位置。デフォルト値は0で、4分音符１個分で768です。

### `Sound#loop_start=(pos)`

#### Description

- ループ時の開始位置を変更します。

#### Parameters

- `pos`: `Integer`
  - ループ時の開始位置。デフォルト値は0で、4分音符１個分で768です。

#### See Also

- `Sound#loop_end=`
- `Sound#loop_count=`

### `Sound#loop_end=(pos)`

#### Description

- ループ時の終了位置を変更します。

#### Parameters

- `pos`: `Integer`
  - ループ時の終了位置。デフォルト値は0で、4分音符１個分で768です。

#### See Also

- `Sound#loop_start=`
- `Sound#loop_count=`

### `Sound#loop_count=(n)`

#### Description

- ループの再生回数を変更します。

#### Parameters

- `n`: `Integer`
  - ループ回数。-1を設定すると無限ループになります。

#### See Also

- `Sound#loop_start=`
- `Sound#loop_end=`

### `Sound#stop`

#### Description

- 音の再生を止めます。

### `Sound#set_volume(volume, time=0)`

#### Description

- ボリュームを変更します。

#### Parameters

- `volume`: `Integer`
  - 0～255で、255が最大で、255は減衰0dBを表します。0にすると-96dBになります。デフォルト値は230となっています。
- `time`: `Integer`
  - 現在の値から設定値までの変化にかける時間で、ミリ秒単位で指定します。省略すると0（即時に変更）となります。

### `Sound#pan`

#### Description

- パンを取得します。
- 値は-10000から+10000まで、左右の音のdB差を表します。

#### Returns

- `Integer`

#### See Also

- `Sound#pan=`

### `Sound#pan=(pan)`

#### Description

- パンを設定します。
- 値は-10000から+10000まで、左右の音のdB差を表します。

#### Parameters

- `pan`: `Integer`
  - 左右の音のdB差

#### See Also

- `Sound#pan`

### `Sound#frequency`

#### Description

- 周波数を取得します。

#### Returns

- `Integer`

#### See Also

- `Sound#frequency=`

### `Sound#frequency=(f)`

#### Description

- 周波数を設定します。

#### Parameters

- `f`: `Integer`
  - 周波数

#### See Also

- `Sound#frequency`

