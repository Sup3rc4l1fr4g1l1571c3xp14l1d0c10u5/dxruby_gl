# test/interactive/test_input_interactive.rb - Input API 対話テスト（目視確認）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_input_interactive.rb
#
# doc/Input.md の各 API を実際に操作して目視確認します。
# close_cancel=true で実行するため、×ボタンでは終了せず
# Input.requested_close? の表示で確認します。ESC で終了。
#
# 操作一覧:
#   カーソルキー  : Input.x / Input.y
#   Z/X/C         : pad BUTTON0-2 のキーボード割り当て確認用
#   A             : F1 で P_BUTTON0 に割り当てた後の確認用
#   F1            : set_config(P_BUTTON0, K_A) を設定
#   F2            : set_config をデフォルトに戻す (BUTTON0<-Z)
#   R             : set_repeat ON/OFF 切替（Z 長押しで key_push? の連続発火を確認）
#   M             : set_mouse_pos(320, 240) でカーソルを中央へ
#   H             : mouse_enable= ON/OFF 切替
#   T             : set_cursor 切替 (ARROW/HAND/CROSS/IBEAM)
#   V             : mouse_wheel_pos = 0 にリセット
#   C             : ラッチカウンタ（push/release 検出回数）のクリア
#   マウス移動/ボタン/ホイール: 各 mouse_* の表示で確認
#   パッド        : 接続していれば pad_* の表示で確認
#   ESC           : 終了
#
# 注意: push?/release? は押下・解放したフレームのみ真（約1/60秒）で、
# 瞬時表示では目視できません。そのため本テストでは検出回数をラッチし、
# [push=x release=y] として残します。1回クリックで各1増えるのが正常です。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby'

Window.create(640, 560, "Input Interactive Test")
Window.fps = 60
font = Font.new(16)

# リピート設定の初期状態: dxruby 互換デフォルト（リピート無し）
repeat_on = false
Input.set_repeat(0, 0)

# カーソル切替用
cursors = [IDC_ARROW, IDC_HAND, IDC_CROSS, IDC_IBEAM]
cursor_names = %w[ARROW HAND CROSS IBEAM]
cursor_idx = 0

# マウス表示用
mouse_enabled = true

# Z 長押しカウンタ（リピート確認用）
push_count = 0
down_frames = 0

# push/release ラッチカウンタ（単発フレームを見える化）
# マウス L/R/M、キー Z、パッド B0 の push/release 検出回数
latch = {
  :ml_push => 0, :ml_rel => 0,
  :mr_push => 0, :mr_rel => 0,
  :mm_push => 0, :mm_rel => 0,
  :kz_push => 0, :kz_rel => 0,
  :pb_push => 0, :pb_rel => 0,
}

close_noticed = false
frame = 0

Window.loop(true) do
  frame += 1

  # ---- 操作受付（押された瞬間のみ） ----
  if Input.key_push?(K_R)
    repeat_on = !repeat_on
    if repeat_on
      Input.set_repeat(30, 10)
    else
      Input.set_repeat(0, 0)
    end
  end
  if Input.key_push?(K_F1)
    Input.set_config(P_BUTTON0, K_A, 0)
  end
  if Input.key_push?(K_F2)
    Input.set_config(P_BUTTON0, K_Z, 0)
  end
  if Input.key_push?(K_M)
    Input.set_mouse_pos(320, 240)
  end
  if Input.key_push?(K_H)
    mouse_enabled = !mouse_enabled
    Input.mouse_enable = mouse_enabled
  end
  if Input.key_push?(K_T)
    cursor_idx = (cursor_idx + 1) % cursors.length
    Input.set_cursor(cursors[cursor_idx])
  end
  if Input.key_push?(K_V)
    Input.mouse_wheel_pos = 0
  end

  # リピート確認用カウンタ
  if Input.key_down?(K_Z)
    down_frames += 1
  else
    down_frames = 0
  end
  push_count += 1 if Input.key_push?(K_Z)

  # push/release ラッチ（単発フレームも取りこぼさない）
  latch[:ml_push] += 1 if Input.mouse_push?(M_LBUTTON)
  latch[:ml_rel] += 1 if Input.mouse_release?(M_LBUTTON)
  latch[:mr_push] += 1 if Input.mouse_push?(M_RBUTTON)
  latch[:mr_rel] += 1 if Input.mouse_release?(M_RBUTTON)
  latch[:mm_push] += 1 if Input.mouse_push?(M_MBUTTON)
  latch[:mm_rel] += 1 if Input.mouse_release?(M_MBUTTON)
  latch[:kz_push] += 1 if Input.key_push?(K_Z)
  latch[:kz_rel] += 1 if Input.key_release?(K_Z)
  latch[:pb_push] += 1 if Input.pad_push?(P_BUTTON0, 0)
  latch[:pb_rel] += 1 if Input.pad_release?(P_BUTTON0, 0)
  if Input.key_push?(K_C)
    latch.each_key { |k| latch[k] = 0 }
    push_count = 0
  end

  # ×ボタン検出（close_cancel=true のためループは継続する）
  if Input.requested_close?
    close_noticed = true
  end

  break if Input.key_push?(K_ESCAPE)

  # ---- 表示内容の組み立て ----
  y = 8
  line = lambda do |text|
    Window.draw_font(8, y, text, font)
    y += 20
  end

  line.call("frame=#{frame}  ESC:exit  R:repeat=#{repeat_on ? 'ON' : 'OFF'} (Z hold push_count=#{push_count} down=#{down_frames})")
  line.call("F1:map B0<-A  F2:map B0<-Z(ret)  M:center  H:mouse_enable=#{mouse_enabled}  T:cursor=#{cursor_names[cursor_idx]}  V:wheel reset C:latch clear")
  line.call("close [x] noticed=#{close_noticed} (requested_close? demo)")
  line.call("--- x/y ---")
  line.call("Input.x=#{Input.x} Input.y=#{Input.y}  x(1)=#{Input.x(1)} y(1)=#{Input.y(1)}")
  line.call("--- key (Z) [latch push=#{latch[:kz_push]} release=#{latch[:kz_rel]}] ---")
  line.call("key_down?(Z)=#{Input.key_down?(K_Z)} key_push?(Z)=#{Input.key_push?(K_Z)} key_release?(Z)=#{Input.key_release?(K_Z)}")
  line.call("keys=#{Input.keys.inspect}")
  line.call("--- pad (B0) [latch push=#{latch[:pb_push]} release=#{latch[:pb_rel]}] ---")
  line.call("pad_num=#{Input.pad_num} pad_count(alias)=#{Input.pad_count}")
  line.call("pad_down?(B0)=#{Input.pad_down?(P_BUTTON0)} pad_push?(B0,0)=#{Input.pad_push?(P_BUTTON0, 0)} pad_release?(B0)=#{Input.pad_release?(P_BUTTON0)}")
  line.call("pads=#{Input.pads.inspect} pads(1)=#{Input.pads(1).inspect}")
  line.call("pad_axis=#{Input.pad_axis.inspect}")
  line.call("pad_lstick=#{Input.pad_lstick.inspect} pad_rstick=#{Input.pad_rstick.inspect} pad_pov=#{Input.pad_pov}")
  line.call("pad_lx=#{Input.pad_lx} pad_ly=#{Input.pad_ly} pad_rx=#{Input.pad_rx} pad_ry=#{Input.pad_ry} pov_x=#{Input.pad_pov_x} pov_y=#{Input.pad_pov_y}")
  line.call("--- mouse [latch L:push=#{latch[:ml_push]}/rel=#{latch[:ml_rel]} R:push=#{latch[:mr_push]}/rel=#{latch[:mr_rel]} M:push=#{latch[:mm_push]}/rel=#{latch[:mm_rel]}] ---")
  line.call("pos=(#{Input.mouse_x},#{Input.mouse_y}) pos_x/y=(#{Input.mouse_pos_x},#{Input.mouse_pos_y})")
  line.call("down?(L)=#{Input.mouse_down?(M_LBUTTON)} push?(L)=#{Input.mouse_push?(M_LBUTTON)} release?(L)=#{Input.mouse_release?(M_LBUTTON)}")
  line.call("down?(R)=#{Input.mouse_down?(M_RBUTTON)} down?(M)=#{Input.mouse_down?(M_MBUTTON)} wheel=#{Input.mouse_wheel_pos}")

  # 方向インジケータ
  cx, cy = 520, 470
  Window.draw_circle(cx, cy, 50, [180, 180, 180])
  ix = Input.x
  iy = Input.y
  if ix != 0 || iy != 0
    Window.draw_circle_fill(cx + ix * 25, cy + iy * 25, 9, [255, 255, 0])
  else
    Window.draw_circle_fill(cx, cy, 4, [120, 120, 120])
  end
  # マウス位置ドット
  Window.draw_circle_fill(Input.mouse_x, Input.mouse_y, 3, [255, 0, 0])
end

puts "interactive test ended at frame #{frame}"
