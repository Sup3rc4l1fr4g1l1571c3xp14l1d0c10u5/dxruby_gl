# encoding: utf-8
# samples/sample_midi.rb - MIDI再生の機能確認サンプル
#
# 実行方法: ruby samples/sample_midi.rb [midファイル]（リポジトリルートから）
#   引数なしでは内蔵の短いフレーズ（約8秒）を合成して再生します。
#   引数ありでは指定 .mid ファイルを再生します。
#
# 実装機能（doc/limitation.md §6）の確認用：
#   P=再生 O=停止 / 1=1回 9=無限ループ / S=start位置 D=リセット
#   G=区間ループ H=解除 / Z/X=音量 C/V=フェード / B=パン / F=周波数
#   M=重ね再生 / R=リロード / ESC=終了

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', 'lib'))
require 'dxruby'
require 'tmpdir'

# 最小SMFビルダー（format0・96tpb）。notes は [音程, 長さtick] の列。
def build_mid(notes, program = 0)
  ev = [0x00, 0xC0, program].pack('C*')
  notes.each do |key, len|
    ev += [0x00, 0x90, key, 0x40].pack('C*')
    # 可変長デルタ（2バイトまで対応で十分）
    ev += (len < 128 ? [len].pack('C') : [0x80 | (len >> 7), len & 0x7F].pack('C*'))
    ev += [0x80, key, 0x40].pack('C*')
  end
  ev += [0x00, 0xFF, 0x2F, 0x00].pack('C*')
  "MThd\x00\x00\x00\x06\x00\x00\x00\x01\x00\x60".b +
    'MTrk'.b + [ev.bytesize].pack('N') + ev
end

# ドレミファソラシド〜（4分=96tick=0.5秒 ×16音＝約8秒）
SCALE = [60, 62, 64, 65, 67, 69, 71, 72, 72, 71, 69, 67, 65, 64, 62, 60]
INLINE_MID = build_mid(SCALE.map { |k| [k, 96] })

if ARGV[0] && File.exist?(ARGV[0])
  mid_path = ARGV[0]
  title_file = File.basename(ARGV[0])
else
  # 内蔵フレーズを一時ファイルに固定（リロード時も同じ物を使う）
  mid_path = File.join(Dir.tmpdir, 'dxruby_gl_sample_phrase.mid')
  File.binwrite(mid_path, INLINE_MID)
  title_file = '内蔵フレーズ（約8秒）'
end
bgm = Sound.new(mid_path)

font = Font.new(18)
volume = 230
pan_state = 0      # 0=中央 1=左 2=右
freq_state = 44100

Window.caption = 'MIDI Demo'
Window.loop do
  break if Input.key_push?(K_ESCAPE)

  bgm.play if Input.key_push?(K_P)
  bgm.stop if Input.key_push?(K_O)

  if Input.key_push?(K_1)
    bgm.loop_count = 1
  end
  if Input.key_push?(K_9)
    bgm.loop_count = -1
  end

  # start 位置（ms近似。変更は次回 play から反映）
  if Input.key_push?(K_S)
    bgm.start = 4000
    bgm.play
  end
  if Input.key_push?(K_D)
    bgm.start = 0
    bgm.play
  end

  # 区間ループ（ms近似。回数消化後は loop_end 以降を最後まで再生）
  if Input.key_push?(K_G)
    bgm.loop_start = 2000
    bgm.loop_end = 4000
    bgm.play
  end
  if Input.key_push?(K_H)
    bgm.loop_start = 0
    bgm.loop_end = 0
    bgm.play
  end

  if Input.key_push?(K_Z)
    volume = [volume - 25, 0].max
    bgm.set_volume(volume)
  end
  if Input.key_push?(K_X)
    volume = [volume + 25, 255].min
    bgm.set_volume(volume)
  end
  # フェード（2秒。無音からの復帰・終了レベルの正確性を目と耳で確認）
  if Input.key_push?(K_C)
    bgm.set_volume(0, 2000)
    volume = 0
  end
  if Input.key_push?(K_V)
    bgm.set_volume(230, 2000)
    volume = 230
  end

  if Input.key_push?(K_B)
    pan_state = (pan_state + 1) % 3
    bgm.pan = [-10000, 0, 10000][pan_state]
  end

  # 周波数（pitch 代替。テンポも連動して変わる点に注意）
  if Input.key_push?(K_F)
    freq_state = (freq_state == 44100 ? 22050 : 44100)
    bgm.frequency = freq_state
  end

  # 重ね再生（1 voice ずつ追加）
  3.times { bgm.play } if Input.key_push?(K_M)

  # リロード（dispose → new）
  if Input.key_push?(K_R)
    bgm.stop
    bgm.dispose unless bgm.disposed?
    bgm = Sound.new(mid_path)
    bgm.loop_count = -1
  end

  Window.draw_font(10, 10, "MIDI Demo: #{title_file}", font, { color: C_WHITE })
  Window.draw_font(10, 40, "状態: #{bgm.playing? ? '再生中' : '停止中'}  loop_count=#{bgm.loop_count}", font,
    { color: (bgm.playing? ? C_GREEN : C_WHITE) })
  Window.draw_font(10, 70, "P=再生 O=停止 / 1=1回 9=無限 / S=start4秒 D=解除", font, { color: C_WHITE })
  Window.draw_font(10, 100, "G=区間2-4秒 H=解除 / start=#{bgm.start} loop=#{bgm.loop_start}-#{bgm.loop_end}", font,
    { color: C_WHITE })
  Window.draw_font(10, 130, "Z/X=音量(#{volume}) C/V=フェード / pan=#{bgm.pan}", font, { color: C_WHITE })
  Window.draw_font(10, 160, "B=パン切替 F=周波数(#{bgm.frequency}Hz) M=重ね×3 R=リロード", font,
    { color: C_WHITE })
  Window.draw_font(10, 190, "SoundFont: #{File.basename(Sound.soundfont_path)}", font, { color: C_CYAN })
  Window.draw_font(10, 430, 'ESC: 終了', font, { color: C_GREEN })
end

bgm.stop
bgm.dispose unless bgm.disposed?
