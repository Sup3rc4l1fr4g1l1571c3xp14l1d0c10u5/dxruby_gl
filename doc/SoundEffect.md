# `class SoundEffect`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::SoundEffect` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「7. SoundEffect」を参照してください。

## Description
- プログラム上で効果音を生成するクラスです。周波数とボリュームを指定時間単位で変化させることができます。具体的な使い方はチュートリアルを参照してください。
## Class Methods
### `SoundEffect.new(time, wave_type=WAVE_RECT, resolution=1000){ }`

#### Description

- 効果音を生成して返します。
- ブロックへは周波数とボリュームを返す式を記述します。
- だいたいtime * resolutionの数だけ呼ばれます。呼び出し回数は周波数の都合で若干の誤差が出ます。
- ブロックが返す値は配列で、[周波数, ボリューム]としてください。
- 周波数は44.1kHzまで、ボリュームは0が無音で最大255までです。

#### Parameters

- `time`: `Integer`
  - ミリ秒単位の時間
- `wave_type`: `Constant`
  - 基本波形の形状を示す定数。省略するとWAVE_RECT(矩形波)になります。WAVE_SIN(サイン波)WAVE_SAW(ノコギリ波)WAVE_TRI(三角波)WAVE_RECT(矩形波)
- `resolution`: `Integer`
  - 分解能。省略値は1000(1秒あたり1000回呼び出される)です。最大44100まで指定できます。

## Instance Methods
### `SoundEffect#disposed?`

#### Description

- selfがdisposeされている場合に真を返します。

#### Returns

- `bool`

### `SoundEffect#add(wave_type=WAVE_RECT, resolution=1000){ }`

#### Description

- 生成済みの効果音に、別の効果音を重ねます。
- 結果として、波形が単純に合成されます。

#### Parameters

- `wave_type`: `Constant`
  - 基本波形の形状を示す定数。省略するとWAVE_RECT(矩形波)になります。WAVE_SIN(サイン波)WAVE_SAW(ノコギリ波)WAVE_TRI(三角波)WAVE_RECT(矩形波)
- `resolution`: `Integer`
  - 分解能。省略値は1000(1秒あたり1000回呼び出される)です。最大44100まで指定できます。

### `SoundEffect#play`

#### Description

- 効果音を再生します。
- 同時にいくつでも再生できますが、1つのSoundEffectオブジェクトは同時に1つしか再生できません。
- 1回再生したら終わります。

### `SoundEffect#stop`

#### Description

- 音の再生を止めます。

### `SoundEffect#save(path)`

#### Description

- 音のデータをwav形式で保存します。

#### Parameters

- `path`: `String`
  - データ保存先のファイルパス

