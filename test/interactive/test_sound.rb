# test/interactive/test_sound.rb - サウンドテスト（人間による聴覚確認が必要）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_sound.rb
#
# resources/ フォルダ内の音声ファイルを使って以下をテスト:
#   - Sound (BGM: ループ再生, 停止, 音量, パン)
#   - SoundEffect (SE: 単発再生, 音量)

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby_gl'

include DXRuby

RESOURCES = File.join(File.dirname(__FILE__), '..', '..', 'resources')
WAV_FILE  = File.join(RESOURCES, 'maou_se_system49.wav')
OGG_FILE  = File.join(RESOURCES, 'maou_game_battle21.ogg')
MP3_FILE  = File.join(RESOURCES, 'maou_game_battle21.mp3')
FLAC_FILE = File.join(RESOURCES, 'hires_sample_44_1kHz_24bit.flac')

Window.caption = "Sound Test"
font = Font.new(18)
small = Font.new(14)

# BGMをロード
bgm = nil
bgm_file = nil
[OGG_FILE, MP3_FILE].each do |f|
  if File.exist?(f)
    bgm = Sound.new(f)
    bgm_file = f
    break
  end
end

# SEをロード
se = nil
[WAV_FILE].each do |f|
  if File.exist?(f)
    se = SoundEffect.new(f)
    break
  end
end

bgm_volume = 230
se_volume  = 1.0
bgm_pan    = 0
bgm_playing = false

Window.loop do
  Window.draw_font(10, 10, "Sound / SoundEffect テスト", font, {color: C_WHITE})

  # BGM操作
  Window.draw_font(10, 50, "=== BGM (Sound) ===", font, {color: C_CYAN})
  Window.draw_font(10, 75,  "B: BGM #{bgm_playing ? '再生中' : '停止中'}", font,
    {color: (bgm_playing ? C_GREEN : C_WHITE)})
  Window.draw_font(10, 100, "N: BGM停止", font, {color: C_WHITE})
  Window.draw_font(10, 125, "音量: #{bgm_volume} (0-255)  UP/DOWN: ±10", font, {color: C_WHITE})
  Window.draw_font(10, 150, "パン: #{bgm_pan} (-10000..10000)  LEFT/RIGHT: ±1000", font, {color: C_WHITE})
  Window.draw_font(10, 175, "ファイル: #{bgm_file ? File.basename(bgm_file) : 'なし'}", small, {color: C_YELLOW})

  if bgm
    if Input.key_push?(K_B)
      bgm.loop_count = -1
      bgm.play
      bgm_playing = true
    end
    if Input.key_push?(K_N)
      bgm.stop
      bgm_playing = false
    end
    if Input.key_push?(K_UP)
      bgm_volume = [bgm_volume + 10, 255].min
      bgm.set_volume(bgm_volume)
    end
    if Input.key_push?(K_DOWN)
      bgm_volume = [bgm_volume - 10, 0].max
      bgm.set_volume(bgm_volume)
    end
    if Input.key_push?(K_LEFT)
      bgm_pan = [bgm_pan - 1000, -10000].max
      bgm.pan = bgm_pan
    end
    if Input.key_push?(K_RIGHT)
      bgm_pan = [bgm_pan + 1000, 10000].min
      bgm.pan = bgm_pan
    end
    bgm_playing = bgm.playing?
  else
    Window.draw_font(10, 200, "BGMファイルが見つかりません", font, {color: C_RED})
  end

  # SE操作
  Window.draw_font(10, 230, "=== SE (SoundEffect) ===", font, {color: C_CYAN})
  Window.draw_font(10, 255, "Z: SE再生 (wav)", font, {color: C_WHITE})
  Window.draw_font(10, 280, "X: SE停止", font, {color: C_WHITE})

  if se
    se.play if Input.key_push?(K_Z)
    se.stop if Input.key_push?(K_X)
  else
    Window.draw_font(10, 280, "SEファイルが見つかりません", font, {color: C_RED})
  end

  # FLAC テスト
  Window.draw_font(10, 320, "=== FLAC テスト ===", font, {color: C_CYAN})
  if File.exist?(FLAC_FILE)
    $flac_se ||= SoundEffect.new(FLAC_FILE)
    Window.draw_font(10, 345, "F: FLAC再生 (#{File.basename(FLAC_FILE)})", font, {color: C_WHITE})
    $flac_se.play if Input.key_push?(K_F)
  else
    Window.draw_font(10, 345, "FLACファイルが見つかりません", font, {color: C_RED})
  end

  Window.draw_font(10, 440, "ESC: 終了", font, {color: C_GREEN})
  break if Input.key_push?(K_ESCAPE)
end

bgm&.stop
bgm&.dispose
se&.dispose
$flac_se&.dispose
