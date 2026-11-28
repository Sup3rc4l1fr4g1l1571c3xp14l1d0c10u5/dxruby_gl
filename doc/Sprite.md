# `class Sprite`

> **この文書について**: オリジナルの DXRuby のリファレンスを基にした API 仕様で、
> dxruby_gl が互換性の基準にしているものです。文章の大部分はオリジナルのままで、
> DirectX 版に固有の説明や、dxruby_gl では動作が異なる項目・未実装の項目を含みます。
> dxruby_gl での動作は API リファレンス（`bundle exec rake rdoc` で生成）の
> `DXRuby::Sprite` を、オリジナルとの違いは [limitation.md](limitation.md) の
> 「5. Sprite」を参照してください。

## Description
- 描画位置、描画パラメータ、画像データを保持し、自分自身を描画する機能を持つ描画プリミティブクラスです。Sprite導入以前は位置やパラメータ、画像を別々に持ってWindow.draw系メソッドで描画していましたが、Spriteオブジェクトでまとめて管理することができます。衝突判定機能では点・矩形・円・三角形の形状を自由に組み合わせて衝突判定を作ることができ、描画エフェクトの回転やスケーリングと連動して変形しますので、画像の見た目と一致した衝突判定を行うことができます。かなり複雑な衝突判定処理ですが、C言語で実装されているため非常に高速です。基本的にはSpriteクラスを継承してSprite#updateを定義して使いますが、Spriteオブジェクトを直接生成して使っても便利に使えます。各種パラメータはSetter/Getterが定義されており容易にアクセスすることができますが、インスタンス変数として定義されてはいません。従ってSpriteを継承したクラス内でもself.xという形でアクセスする必要があります。selfを省略するとローカル変数への代入とみなされるなどしてバグの原因になりますので、できるだけselfを付けてください。この仕様は多少面倒ですが、Spriteを継承したユーザ定義のクラスでインスタンス変数に制限が無いというメリットもあります。Spriteクラスを活用することでゲームのキャラ等を扱う等、DXRubyのゲームプログラミングは一段とラクになるでしょう。具体的な使い方はチュートリアルを参照してください。
## Class Methods
### `Sprite.new(x=0, y=0, image=nil)`

#### Description

- Spriteオブジェクトを生成します。x/y/imageはそれぞれ座標と画像データです。
- imageがnilのままでSprite#drawを呼び出すと例外が発生します。
- また、imageがnilでもcollisionが設定されていれば描画はできなくても衝突判定は可能です。

#### Parameters

- `x`: `Integer`
  - X座標
- `y`: `Integer`
  - X座標
- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト

#### Returns

- `Sprite`

### `Sprite.check(o, d, shot=:shot, hit=:hit)`

#### Description

- 衝突判定を行います。
- 判定範囲はSprite#collision=による指定、それが無い場合はSprite#image=で設定された画像サイズの矩形でなされます。どちらも指定されていないと衝突判定されません。
- 衝突が検出された場合、o側のSpriteオブジェクトのshotメソッド、d側のhitメソッドが順に呼ばれます。それぞれ、引数には衝突相手のオブジェクトが渡されます。
- 衝突判定範囲にはSpriteオブジェクトのangle/scale_x/scale_y/center_x/center_yが反映されます。Sprite#collision_sync=falseで反映されなくなります。
- shot/hitメソッドの戻り値としてシンボルの:discardを返すと、そのcheck呼び出し内のそれ以後はオブジェクトの衝突判定がされなくなります。
- Sprite#collision_enable=falseで衝突判定されなくなります。Sprite#visible=falseでもSprite#collision_enable=trueなら衝突判定されます。
- どれかひとつでも衝突していればtrue、どれも衝突していなければfalseを返します。

#### Parameters

- `o`: `Sprite|Array`
  - SpriteオブジェクトもしくはSpriteオブジェクトの配列。配列内にSprite以外のオブジェクトがあった場合、無視されます。
- `d`: `Sprite|Array`
  - SpriteオブジェクトもしくはSpriteオブジェクトの配列。配列内にSprite以外のオブジェクトがあった場合、無視されます。
- `shot`: `Symbol`
  - 衝突が検出された場合に呼び出されるメソッド名のシンボル。nilを指定すると呼ばれません。oとdが同じ配列である場合は呼び出されません。
- `hit`: `Symbol`
  - 衝突が検出された場合に呼び出されるメソッド名のシンボル。nilを指定すると呼ばれません。oとdが同じ配列である場合は双方のhitメソッドが呼ばれます。

#### Returns

- `bool`

#### See Also

- `Sprite#collision`
- `Sprite#collision_sync`

### `Sprite.update(ary)`

#### Description

- 配列内のすべてのオブジェクトのupdateメソッドを呼び出します。
- updateメソッドがないオブジェクトは無視します。
- vanished?がある場合は呼び出して、trueのオブジェクトも無視します。
- 配列の配列を渡すとネストして処理します。

#### Parameters

- `ary`: `Array`
  - オブジェクトの配列

### `Sprite.draw(ary)`

#### Description

- 配列内のすべてのオブジェクトのdrawメソッドを呼び出します。
- drawメソッドがないオブジェクトの場合は単に無視します。
- vanished?がある場合は呼び出して、trueのオブジェクトも無視します。
- 配列の配列を渡すとネストして処理します。

#### Parameters

- `ary`: `Array`
  - オブジェクトの配列

### `Sprite.clean(ary)`

#### Description

- 配列内のすべてのオブジェクトのvanished?メソッドを呼び出し、trueが返ってきた要素と、もともとnilだった要素を削除します。
- 配列の配列を渡すとネストして処理します。

#### Parameters

- `ary`: `Array`
  - オブジェクトの配列

## Instance Methods
### `Sprite#draw`

#### Description

- selfを描画します。

### `Sprite#===(sprite)`

#### Description

- 渡されたspriteとselfの衝突チェックを行い、衝突している場合に真を返します。

#### Parameters

- `sprite`: `Sprite|Array`
  - SpriteオブジェクトもしくはSpriteオブジェクトの配列

#### Returns

- `bool`

#### See Also

- `Sprite#check`

### `Sprite#check(sprite)`

#### Description

- 衝突しているSpriteオブジェクトの配列を返します。
- 衝突していなかった場合は空の配列になります。

#### Parameters

- `sprite`: `Sprite|Array`
  - SpriteオブジェクトもしくはSpriteオブジェクトの配列

#### Returns

- `Array`

#### See Also

- `Sprite#===`

### `Sprite#x`

#### Description

- X座標を返します。

#### Returns

- `Integer`

#### See Also

- `Sprite#x=`

### `Sprite#x=(pos)`

#### Description

- X座標を変更します。

#### Parameters

- `pos`: `Integer`
  - X座標

#### See Also

- `Sprite#x`

### `Sprite#y`

#### Description

- Y座標を返します。

#### Returns

- `Integer`

#### See Also

- `Sprite#y=`

### `Sprite#y=(pos)`

#### Description

- Y座標を変更します。

#### Parameters

- `pos`: `Integer`
  - Y座標

#### See Also

- `Sprite#y`

### `Sprite#z`

#### Description

- 描画順序を返します。

#### Returns

- `Integer|Float`

#### See Also

- `Sprite#z=`

### `Sprite#z=(val)`

#### Description

- 描画順序。小さいほど奥になり、同じ値の場合は最初にdrawしたものが一番奥になります。

#### Parameters

- `val`: `Integer`
  - 描画順序

#### See Also

- `Sprite#z`

### `Sprite#angle`

#### Description

- 描画時の回転角度を返します。
- デフォルト値はnilです。

#### Returns

- `Integer`

#### See Also

- `Sprite#angle=`

### `Sprite#angle=(val)`

#### Description

- 描画時の回転角度を変更します。
- デフォルト値はnilです。

#### Parameters

- `val`: `Integer`
  - 360度系で画像の回転角度を指定します。

#### See Also

- `Sprite#angle`

### `Sprite#scale_x`

#### Description

- 描画時のX軸方向の拡大率を返します。
- デフォルト値はnilです。

#### Returns

- `Float`

#### See Also

- `Sprite#scale_x=`

### `Sprite#scale_x=(val)`

#### Description

- 描画時のX軸方向の拡大率を変更します。
- 1が等倍、-1で左右反転します。
- デフォルト値はnilです。

#### Parameters

- `val`: `Float`
  - X軸方向の拡大率

#### See Also

- `Sprite#scale_x`

### `Sprite#scale_y`

#### Description

- 描画時のY軸方向の拡大率を返します。
- デフォルト値はnilです。

#### Returns

- `Float`

#### See Also

- `Sprite#scale_y=`

### `Sprite#scale_y=(val)`

#### Description

- 描画時のY軸方向の拡大率を変更します。
- 1が等倍、-1で上下反転します。
- デフォルト値はnilです。

#### Parameters

- `val`: `Float`
  - Y軸方向の拡大率

#### See Also

- `Sprite#scale_y`

### `Sprite#center_x`

#### Description

- 描画時の画像の拡大、回転中心とするX座標を返します。
- デフォルト値はSprite#image=で設定された画像の中心となるX座標です。

#### Returns

- `Integer`

#### See Also

- `Sprite#center_x=`

### `Sprite#center_x=(pos)`

#### Description

- 描画時の画像の拡大、回転中心とするX座標を変更します。

#### Parameters

- `pos`: `Integer`
  - X座標

#### See Also

- `Sprite#center_x`

### `Sprite#center_y`

#### Description

- 描画時の画像の拡大、回転中心とするY座標を返します。
- デフォルト値はSprite#image=で設定された画像の中心となるY座標です。

#### Returns

- `Integer`

#### See Also

- `Sprite#center_y=`

### `Sprite#center_y=(pos)`

#### Description

- 描画時の画像の拡大、回転中心とするY座標を変更します。

#### Parameters

- `pos`: `Integer`
  - Y座標

#### See Also

- `Sprite#center_y`

### `Sprite#alpha`

#### Description

- 描画時のアルファ値を返します。
- デフォルト値はnilです。

#### Returns

- `Integer`

#### See Also

- `Sprite#alpha=`

### `Sprite#alpha=(val)`

#### Description

- 描画時のアルファ値を変更します。
- デフォルト値はnilです。
- 範囲は0(完全に透明)から255(完全に不透明)までです。

#### Parameters

- `val`: `Integer`
  - アルファ値

#### See Also

- `Sprite#alpha`

### `Sprite#blend`

#### Description

- 描画時の合成方法を返します。
- デフォルト値はnilです。

#### Returns

- `Symbol`

#### See Also

- `Sprite#blend=`

### `Sprite#blend=(val)`

#### Description

- 描画時の合成方法を変更します。

#### Parameters

- `val`: `Symbol`
  - :alpha、:none、:add、:add2、:subのいずれかを指定します。:alphaはデフォルト（アルファ値をそのまま適用）です。:noneはアルファ値を無視して描画します。:addはソースにアルファ値を加算合成して描画します。:add2は背景に255-アルファ値を適用して描画します。:subはアルファ値を全ての色の合成に、:sub2はRGBの色をそれぞれ別々に合成に適用します。

#### See Also

- `Sprite#blend`

### `Sprite#shader`

#### Description

- 描画時に適用するShaderオブジェクトを返します。
- デフォルト値はnilです。

#### Returns

- `Shader`

#### See Also

- `Sprite#shader=`

### `Sprite#shader=(val)`

#### Description

- 描画時に適用するShaderオブジェクトを変更します。

#### Parameters

- `val`: `Shader`
  - 適用するShaderオブジェクト

#### See Also

- `Sprite#shader`

### `Sprite#image`

#### Description

- Sprite#drawで描画される画像を返します。

#### Returns

- `Image|RenderTarget`

#### See Also

- `Sprite#image=`

### `Sprite#image=(image)`

#### Description

- Sprite#drawで描画される画像を変更します。

#### Parameters

- `image`: `Image|RenderTarget`
  - 描画元の画像オブジェクト

#### See Also

- `Sprite#image`

### `Sprite#target`

#### Description

- Sprite#drawで描画する先を返します。
- デフォルト値はnilです。

#### Returns

- `RenderTarget|nil`

#### See Also

- `Sprite#target=`

### `Sprite#target=(val)`

#### Description

- Sprite#drawで描画する先をスクリーンではなくRenderTargetオブジェクトにする場合に指定します。
- デフォルト値はnilで、nilの場合はスクリーンに描画されます。

#### Parameters

- `val`: `RenderTarget`
  - drawで描画する先となるRenderTargetオブジェクト

#### See Also

- `Sprite#target`

### `Sprite#collision`

#### Description

- 衝突判定範囲を返します。
- デフォルト値はnilで、nilの場合にはimageで設定された画像サイズの矩形が判定に使われます。
- 衝突判定範囲をさらに配列に入れて設定すると、それらのどれかが衝突していた場合にこのオブジェクトが衝突したと判定されます。
- 画像の回転・スケーリングに連動して座標は変わりますが、点の場合のみスケーリングしても1ピクセルサイズのままとなります。

#### See Also

- `Sprite.check`
- `Sprite#collision=`

### `Sprite#collision=(val)`

#### Description

- 衝突判定範囲を設定します。
- 設定するのは配列で、要素の数で形状が決まります。
- 座標はSprite#x, Sprite#yの値からの相対位置です。

#### Parameters

- `val`: `Array`
  - 配列要素数によって意味が変わります。要素2つの配列は[x, y]として1ピクセルの点を表します。要素3つの配列は[x, y, r]として中心(x, y)から半径rのサイズの円を表します。要素4つの配列は[x1, y1, x2, y2]として左上(x1, y1)と右下(x2, y2)を結ぶ矩形を表します。要素6つの配列は[x1, y1, x2, y2, x3, y3]として(x1, y1)～(x2, y2)～(x3, y3)を結ぶ三角形を表します。

#### See Also

- `Sprite#collision`

### `Sprite#collision_enable`

#### Description

- 衝突判定が有効である場合に真を返します。
- デフォルト値はtrueです。

#### Returns

- `bool`

#### See Also

- `Sprite#collision_enable=`

### `Sprite#collision_enable=(val)`

#### Description

- 衝突判定の有効、無効を変更します。

#### Parameters

- `val`: `bool`
  - trueの場合に衝突判定が有効、falseで無効となります。

#### See Also

- `Sprite#collision_enable`

### `Sprite#collision_sync`

#### Description

- 衝突判定範囲に回転/スケーリングを加味する場合に真を返します。
- デフォルト値はtrueです。
- falseにすると衝突判定の計算負荷が減ります。

#### Returns

- `bool`

#### See Also

- `Sprite.check`
- `Sprite#collision_sync=`

### `Sprite#collision_sync=(val)`

#### Description

- 衝突判定範囲に回転/スケーリングを加味するかを変更します。
- デフォルト値はtrueです。

#### Parameters

- `val`: `bool`
  - 回転/スケーリングを加味する場合はtrue

#### See Also

- `Sprite#collision_sync`

### `Sprite#visible`

#### Description

- Sprite#drawにおいて実際に描画するか場合に真を返します。
- デフォルト値はtrueです。

#### Returns

- `bool`

#### See Also

- `Sprite#visible=`

### `Sprite#visible=(val)`

#### Description

- Sprite#drawにおいて実際に描画するかを変更します。
- デフォルト値はtrueです。

#### Parameters

- `val`: `bool`
  - draw時に描画する場合はtrue

#### See Also

- `Sprite#visible`

### `Sprite#vanish`

#### Description

- vanishメソッドはSpriteを無効化します。
- デフォルトは有効状態で、一度無効化すると有効状態に戻す手段はありません。

### `Sprite#vanished?`

#### Description

- Sprite#vanishによって無効化されている場合に真を返します。
- 無効状態のSpriteオブジェクトは描画、衝突判定されません。
- Sprite.cleanで配列から削除されます。

#### Returns

- `bool`

### `Sprite#param_hash`

#### Description

- Window.draw_exに渡すことのできるHashオブジェクトを返します。

#### Returns

- `Hash`

### `Sprite#offset_sync`

#### Description

- オフセット同期モードである場合に真を返します。
- デフォルト値はfalseです。

#### Returns

- `bool`

#### See Also

- `Sprite#offset_sync=`

### `Sprite#offset_sync=(val)`

#### Description

- オフセット同期モードにするかを変更します。
- オフセット同期モードではSprite#center_x, Sprite#center_yに設定した位置がx/yの位置にくるように補正されます。
- デフォルト値はfalseです。

#### Parameters

- `val`: `bool`
  - 真偽値

#### See Also

- `Sprite#offset_sync`

