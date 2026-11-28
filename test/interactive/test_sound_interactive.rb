# test/interactive/test_sound_interactive.rb - Sound API 対話テスト（聴覚＋自動確認）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_sound_interactive.rb
#   ruby -Ilib test/interactive/test_sound_interactive.rb --auto   # 自動チェックのみ
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#   各ページの固有キー（B/N/Z/M/X 等）はページ内に記載
#
# 構成:
#   Part 1: GL 自動チェック（起動時に実行、コンソール＋0ページ目に結果表示）
#   Part 2: 再生・設定の聴覚確認ページ
#
# 評価基準は test/README.md の「テスト評価フォーム（Sound）」を参照。
# 制約事項は doc/limitation.md §6 を参照。
# なお旧形式の聴覚テスト test/interactive/test_sound.rb も引き続き利用できる。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby'
require 'tmpdir'

RESOURCES = File.join(File.dirname(__FILE__), '..', '..', 'resources')
WAV_PATH  = File.join(RESOURCES, 'maou_se_system49.wav')
OGG_PATH  = File.join(RESOURCES, 'maou_game_battle21.ogg')
MP3_PATH  = File.join(RESOURCES, 'maou_game_battle21.mp3')

# -------------------------------------------------------------------
# Part 1: GL 自動チェック（doc/Sound.md のふるまいを検証）
# -------------------------------------------------------------------

CHECKS = []
check = lambda do |name, cond|
  CHECKS << [name, !!cond]
  puts "#{cond ? 'PASS' : 'FAIL'}: #{name}"
end
check_raises = lambda do |name, klass, &block|
  begin
    block.call
    CHECKS << [name, false]
    puts "FAIL: #{name} (no exception)"
  rescue klass
    CHECKS << [name, true]
    puts "PASS: #{name}"
  rescue => e
    CHECKS << [name, false]
    puts "FAIL: #{name} (wrong exception: #{e.class})"
  end
end
check_skip = lambda do |name|
  puts "SKIP: #{name}"
end

AUDIO_OK = (DXRubyGL.audio_init != 0) rescue false
puts "audio_init: #{AUDIO_OK}"

begin
  # 定数
  check.call('TYPE_MIDI==0', TYPE_MIDI == 0)
  check.call('TYPE_WAV==1', TYPE_WAV == 1)
  check.call('WAVE_RECT==0/SIN==1/SAW==2/TRI==3',
    WAVE_RECT == 0 && WAVE_SIN == 1 && WAVE_SAW == 2 && WAVE_TRI == 3)

  # API 形状
  check.call('load_from_memory/loadFromMemory',
    Sound.respond_to?(:load_from_memory) && Sound.respond_to?(:loadFromMemory))
  check.call('setVolume/loopStart=/loopEnd=/loopCount= aliases',
    Sound.method_defined?(:setVolume) && Sound.method_defined?(:loopStart=) &&
    Sound.method_defined?(:loopEnd=) && Sound.method_defined?(:loopCount=))
  check.call('volume=/loop= removed',
    !Sound.method_defined?(:volume=) && !Sound.method_defined?(:loop=))
  check.call('SoundEffect#disposed?', SoundEffect.method_defined?(:disposed?))
  check.call('SoundEffect#save/to_a/add',
    SoundEffect.method_defined?(:save) && SoundEffect.method_defined?(:to_a) &&
    SoundEffect.method_defined?(:add))

  # 波形生成（オーディオ装置なしでも検証可能）
  calls = 0
  g = SoundEffect.new(500) { calls += 1; [440, 255] }
  check.call('generate length 22050', g.to_a.length == 22050)
  check.call('generate block calls 502', calls == 502)
  check.call('generate rect peak', (g.to_a.map(&:abs).max - 32640.0 / 32767).abs < 1e-9)
  gs = SoundEffect.new(500, WAVE_SIN) { [440, 255] }
  check.call('generate sin peak', (gs.to_a.map(&:abs).max - 32640.0 / 32767).abs < 0.02)
  ga = SoundEffect.new(200, WAVE_RECT) { [440, 100] }
  ga_base = ga.to_a.map(&:abs).max
  check.call('add returns self', ga.add(WAVE_RECT) { [440, 100] }.equal?(ga))
  check.call('add doubles peak', (ga.to_a.map(&:abs).max - ga_base * 2).abs < 1e-9)
  gd1 = SoundEffect.new(100, WAVE_RECT) { [440, 200] }
  gd2 = SoundEffect.new(100, WAVE_RECT) { [440, 200, 0.25] }
  check.call('duty affects waveform', gd1.to_a != gd2.to_a)
  Dir.mktmpdir do |dir|
    path = File.join(dir, 'se_test.wav')
    g.save(path)
    check.call('save wav size', File.size(path) == 44 + 22050 * 2)
    gr = SoundEffect.new(path)
    check.call('save/reload roundtrip', gr.to_a == g.to_a)
    gr.dispose
  end
  check_raises.call('new() ArgumentError', ArgumentError) { SoundEffect.new }
  check_raises.call('new(0) DXRubyError', DXRuby::DXRubyError) { SoundEffect.new(0) { [440, 100] } }
  check_raises.call('block non-array TypeError', TypeError) { SoundEffect.new(10) { 123 } }
  check_raises.call('play after dispose raises', DXRuby::DXRubyError) do
    gd = SoundEffect.new(50) { [440, 100] }
    gd.dispose
    gd.play
  end
  [g, gs, ga, gd1, gd2].each { |o| o.dispose rescue nil }

  if !AUDIO_OK
    check_skip.call('playback checks (no audio device)')
  elsif !File.exist?(WAV_PATH)
    check_skip.call("playback checks (#{WAV_PATH} not found)")
  else
    s = Sound.new(WAV_PATH)
    check.call('new defaults (pan0/loop1/start0/freq>0)',
      s.disposed? == false && s.pan == 0 && s.loop_count == 1 &&
      s.start == 0 && s.loop_start == 0 && s.loop_end == 0 && s.frequency > 0)
    check.call('set_volume returns self', s.set_volume(200).equal?(s))
    check.call('setVolume alias', s.setVolume(100).equal?(s))
    s.set_volume(300)
    check.call('set_volume clamp upper', DXRubyGL.sound_get_volume(s.ptr) == 255)
    s.set_volume(-5)
    check.call('set_volume clamp lower', DXRubyGL.sound_get_volume(s.ptr) == 0)
    s.pan = -5000
    check.call('pan roundtrip', s.pan == -5000)
    s.frequency = 48000
    check.call('frequency roundtrip', s.frequency == 48000)
    check_raises.call('frequency= 0 raises DXRubyError', DXRuby::DXRubyError) { s.frequency = 0 }
    s.start = 100
    s.loop_start = 20
    s.loopStart = 30
    s.loop_end = 6000
    s.loopEnd = 7000
    s.loop_count = -1
    s.loopCount = 1
    check.call('start/loop points roundtrip',
      s.start == 100 && s.loop_start == 30 && s.loop_end == 7000 && s.loop_count == 1)

    # 再生・停止・同時再生
    s.play
    s.play
    sleep 0.3
    check.call('polyphonic play -> playing?', s.playing? == true)
    s.stop
    sleep 0.2
    check.call('stop -> not playing', s.playing? == false)

    # ロード失敗
    check_raises.call('missing file raises DXRubyError', DXRuby::DXRubyError) do
      Sound.new(File.join(RESOURCES, 'no_such_file_xyz.wav'))
    end

    # load_from_memory
    bytes = File.binread(WAV_PATH)
    m = Sound.load_from_memory(bytes, TYPE_WAV)
    check.call('load_from_memory wav', m.disposed? == false && m.loop_count == 1)
    m.play
    sleep 0.3
    check.call('memory voice playing?', m.playing? == true)
    m.stop
    m.dispose
    m2 = Sound.loadFromMemory(bytes, TYPE_WAV)
    check.call('loadFromMemory alias', m2.disposed? == false)
    m2.dispose
    check_raises.call('load_from_memory bad type raises ArgumentError', ArgumentError) do
      Sound.load_from_memory(bytes, 99)
    end
    check_raises.call('load_from_memory garbage raises DXRubyError', DXRuby::DXRubyError) do
      Sound.load_from_memory('not audio data', TYPE_WAV)
    end

    # MIDI 実音再生（同梱 SoundFont で合成）
    Dir.mktmpdir do |dir|
      mid = File.join(dir, 'song.mid')
      track = [0x00, 0xC0, 0x00,
               0x00, 0x90, 0x3C, 0x40,
               0x60, 0x80, 0x3C, 0x40,
               0x00, 0xFF, 0x2F, 0x00].pack('C*')
      File.binwrite(mid, "MThd\x00\x00\x00\x06\x00\x00\x00\x01\x00\x60".b +
        'MTrk'.b + [track.bytesize].pack('N') + track)
      sm = Sound.new(mid)
      sm.play
      sm_playing = sm.playing?
      sm.stop
      check.call('mid synth (loop-1/play/stop)',
        sm.loop_count == -1 && sm_playing == true && sm.playing? == false)
      sm.dispose
    end
    check_raises.call('memory MIDI garbage raises DXRubyError', DXRuby::DXRubyError) do
      Sound.load_from_memory('dummy-midi-bytes', TYPE_MIDI)
    end

    # dispose 系
    s.dispose
    check.call('disposed? true', s.disposed? == true)
    check_raises.call('double dispose raises', DXRuby::DXRubyError) { s.dispose }
    check_raises.call('play after dispose raises', DXRuby::DXRubyError) { s.play }
    check.call('playing? after dispose == false', s.playing? == false)

    # SoundEffect
    se = SoundEffect.new(WAV_PATH)
    check.call('SE load/disposed?', se.disposed? == false)
    se.dispose
    check.call('SE disposed? true', se.disposed? == true)
    check_raises.call('SE double dispose raises', DXRuby::DXRubyError) { se.dispose }
    check_raises.call('SE missing file raises', DXRuby::DXRubyError) do
      SoundEffect.new(File.join(RESOURCES, 'no_such_file_xyz.wav'))
    end

    # 生成音の再生・ループ・単一発声（再playで頭出し再開）
    gp = SoundEffect.new(500) { [440, 200] }
    gp.play
    sleep 0.3
    check.call('generated play -> playing?', gp.playing? == true)
    gp.play
    sleep 0.2
    check.call('replay restarts (playing?)', gp.playing? == true)
    gp.stop
    sleep 0.2
    check.call('generated stop', gp.playing? == false)
    gp.play(true)
    sleep 0.2
    check.call('loop play playing', gp.playing? == true)
    gp.stop
    gp.dispose
  end
rescue => e
  CHECKS << ["EXCEPTION: #{e.class}: #{e.message}", false]
  puts "EXCEPTION: #{e.class}: #{e.message}"
  puts e.backtrace.first(5)
end

AUTO_FAIL = CHECKS.count { |_, ok| !ok }
puts "AUTO: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed"

if ARGV.include?('--auto')
  DXRubyGL.audio_shutdown
  DXRubyGL.window_shutdown rescue nil
  exit(AUTO_FAIL.zero? ? 0 : 1)
end

# -------------------------------------------------------------------
# Part 2: ページ式 聴覚確認
# -------------------------------------------------------------------
TESTS = []

def add_test(name, description, &block)
  TESTS << { name: name, description: description, proc: block }
end

add_test('自動チェック結果', 'Part 1 の全項目が PASS であること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 自動チェック結果', font, { color: C_WHITE })
  y = 45
  CHECKS.first(16).each do |name, ok|
    Window.draw_font(10, y, "#{ok ? 'PASS' : 'FAIL'}: #{name[0, 52]}", font,
      { color: ok ? C_GREEN : C_RED })
    y += 24
  end
  Window.draw_font(10, y + 4, "合計: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed", font,
    { color: AUTO_FAIL.zero? ? C_GREEN : C_RED })
end

# BGM 用の共有状態
$bgm = nil
$bgm_file = nil
[OGG_PATH, MP3_PATH].each do |f|
  if File.exist?(f)
    begin
      $bgm = Sound.new(f)
      $bgm_file = f
    rescue DXRuby::DXRubyError
      $bgm = nil
    end
    break if $bgm
  end
end
$bgm_volume = 230
$bgm_pan = 0
$bgm_freq = nil

add_test('BGM操作', 'B=再生 N=停止、各キーで音の変化を聴き取ること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: BGM操作（Sound）', font, { color: C_WHITE })
  if $bgm.nil?
    Window.draw_font(10, 60, 'BGMファイルが見つかりません', font, { color: C_RED })
  else
    $bgm_freq ||= $bgm.frequency
    if Input.key_push?(K_B)
      $bgm.loop_count = -1
      $bgm.play
    end
    $bgm.stop if Input.key_push?(K_N)
    if Input.key_push?(K_UP)
      $bgm_volume = [$bgm_volume + 10, 255].min
      $bgm.set_volume($bgm_volume)
    end
    if Input.key_push?(K_DOWN)
      $bgm_volume = [$bgm_volume - 10, 0].max
      $bgm.set_volume($bgm_volume)
    end
    if Input.key_push?(K_LEFT)
      $bgm_pan = [$bgm_pan - 1000, -10000].max
      $bgm.pan = $bgm_pan
    end
    if Input.key_push?(K_RIGHT)
      $bgm_pan = [$bgm_pan + 1000, 10000].min
      $bgm.pan = $bgm_pan
    end
    if Input.key_push?(K_L)
      $bgm.loop_count = -1
    end
    if Input.key_push?(K_K)
      $bgm.loop_count = 1
    end
    if Input.key_push?(K_F)
      $bgm_freq += 1000
      $bgm.frequency = $bgm_freq
    end
    if Input.key_push?(K_G)
      $bgm_freq = [$bgm_freq - 1000, 1000].max
      $bgm.frequency = $bgm_freq
    end
    playing = $bgm.playing?
    Window.draw_font(10, 50, "ファイル: #{File.basename($bgm_file)}", font, { color: C_YELLOW })
    Window.draw_font(10, 80, "状態: #{playing ? '再生中' : '停止中'} (B=再生 N=停止)", font,
      { color: playing ? C_GREEN : C_WHITE })
    Window.draw_font(10, 110, "音量: #{$bgm_volume} (UP/DOWN ±10)", font, { color: C_WHITE })
    Window.draw_font(10, 140, "パン: #{$bgm_pan} (LEFT/RIGHT ±1000)", font, { color: C_WHITE })
    Window.draw_font(10, 170, "loop_count: #{$bgm.loop_count} (L=無限-1 K=1回)", font, { color: C_WHITE })
    Window.draw_font(10, 200, "周波数: #{$bgm.frequency}Hz (F=+1k G=-1k)", font, { color: C_WHITE })
    Window.draw_font(10, 240, '音量・パン・速度の変化を聴き取ってください', font, { color: C_CYAN })
  end
end

$poly = nil
$poly_count = 0
add_test('同時再生', 'Z連打で声が重なること（停止せず重ねられる）') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 同時再生（Sound#play の重ね掛け）', font, { color: C_WHITE })
  if !File.exist?(WAV_PATH)
    Window.draw_font(10, 60, 'WAVファイルが見つかりません', font, { color: C_RED })
  else
    $poly ||= Sound.new(WAV_PATH)
    if Input.key_push?(K_Z)
      $poly.play
      $poly_count += 1
    end
    $poly.stop if Input.key_push?(K_X)
    Window.draw_font(10, 60, 'Z=重ねて再生 X=全停止', font, { color: C_WHITE })
    Window.draw_font(10, 90, "再生要求回数: #{$poly_count}", font, { color: C_YELLOW })
    Window.draw_font(10, 120, "playing?: #{$poly.playing?}", font,
      { color: $poly.playing? ? C_GREEN : C_WHITE })
    Window.draw_font(10, 160, 'Zを素早く3回押してもエラーなく重なれば正', font, { color: C_CYAN })
  end
end

$mem_sound = nil
add_test('メモリ再生', 'M=メモリから再生（load_from_memory）') do |font, _frame|
  Window.draw_font(10, 10, 'Test: メモリ再生（Sound.load_from_memory）', font, { color: C_WHITE })
  if !File.exist?(WAV_PATH)
    Window.draw_font(10, 60, 'WAVファイルが見つかりません', font, { color: C_RED })
  else
    if Input.key_push?(K_M)
      $mem_sound ||= Sound.load_from_memory(File.binread(WAV_PATH), TYPE_WAV)
      $mem_sound.play
    end
    $mem_sound&.stop if Input.key_push?(K_S)
    Window.draw_font(10, 60, 'M=メモリ再生 S=停止', font, { color: C_WHITE })
    Window.draw_font(10, 90, "状態: #{$mem_sound ? ($mem_sound.playing? ? '再生中' : '停止中') : '未ロード'}", font,
      { color: C_WHITE })
    Window.draw_font(10, 120, 'ファイル再生と同じ音が出れば正', font, { color: C_CYAN })
  end
end

add_test('MIDI再生', 'MIDIは同梱SoundFontで発音すること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: MIDI再生（P=再生 O=停止）', font, { color: C_WHITE })
  $mid ||= begin
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'song.mid')
      track = [0x00, 0xC0, 0x00,
               0x00, 0x90, 0x3C, 0x40,
               0x60, 0x80, 0x3C, 0x40,
               0x00, 0xFF, 0x2F, 0x00].pack('C*')
      File.binwrite(path, "MThd\x00\x00\x00\x06\x00\x00\x00\x01\x00\x60".b +
        'MTrk'.b + [track.bytesize].pack('N') + track)
      s = Sound.new(path)
      { obj: s, loop: s.loop_count }
    end
  rescue => e
    { error: e.message }
  end
  if $mid[:error]
    Window.draw_font(10, 60, "SKIP: #{$mid[:error]}", font, { color: C_RED })
  else
    if Input.key_push?(K_P)
      $mid[:obj].play
    end
    $mid[:obj].stop if Input.key_push?(K_O)
    Window.draw_font(10, 60, "loop_count既定=#{$mid[:loop]}（-1が正）", font, { color: C_WHITE })
    Window.draw_font(10, 90, 'P=再生 O=停止（発音すること）', font, { color: C_WHITE })
    Window.draw_font(10, 120, "playing?: #{$mid[:obj].playing?}", font,
      { color: $mid[:obj].playing? ? C_GREEN : C_WHITE })
    Window.draw_font(10, 160, 'P→発音＋再生中 O→停止中なら正', font, { color: C_CYAN })
  end
end

$se = nil
add_test('効果音', 'X=SE再生 C=SE停止（SoundEffect）') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 効果音（SoundEffect）', font, { color: C_WHITE })
  if !File.exist?(WAV_PATH)
    Window.draw_font(10, 60, 'WAVファイルが見つかりません', font, { color: C_RED })
  else
    $se ||= SoundEffect.new(WAV_PATH)
    $se.play if Input.key_push?(K_X)
    $se.stop if Input.key_push?(K_C)
    Window.draw_font(10, 60, 'X=再生 C=停止', font, { color: C_WHITE })
    Window.draw_font(10, 90, "disposed?: #{$se.disposed?}", font, { color: C_WHITE })
  end
end

$gen1 = $gen2 = $gen3 = nil
$gen_saved = nil
add_test('波形生成', 'Z/X/C=生成音の試聴 V=和音をWAV保存') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 波形生成（SoundEffect.new/add）', font, { color: C_WHITE })
  begin
    $gen1 ||= begin
      v = 100.0
      c = 60
      f = 1300
      SoundEffect.new(500) do
        c -= 1
        if c < 0
          v -= 0.2
          f = 1760
        end
        [f, v]
      end
    end
    $gen2 ||= begin
      s = SoundEffect.new(1000, WAVE_TRI) { [110, 80] }
      s.add(WAVE_RECT) { [275, 40] }
      s.add(WAVE_RECT) { [330, 40] }
      s
    end
    $gen3 ||= begin
      f = 0
      v = 150.0
      SoundEffect.new(500, WAVE_SIN) do
        f += 1
        v -= 0.2
        [880 + Math.sin(f) * 200, v]
      end
    end
    $gen1.play if Input.key_push?(K_Z)
    $gen2.play if Input.key_push?(K_X)
    $gen3.play if Input.key_push?(K_C)
    if Input.key_push?(K_V)
      $gen_saved = File.join(Dir.tmpdir, 'dxruby_gl_chord.wav')
      $gen2.save($gen_saved)
    end
    Window.draw_font(10, 60, 'Z=かきーん X=和音 C=FM風', font, { color: C_WHITE })
    Window.draw_font(10, 90, 'V=和音をWAV保存', font, { color: C_WHITE })
    Window.draw_font(10, 120, "保存先: #{$gen_saved || '（未保存）'}", font, { color: C_YELLOW })
    Window.draw_font(10, 160, '3種の音色が聴き分けられれば正', font, { color: C_CYAN })
  rescue => e
    Window.draw_font(10, 60, "ERROR: #{e.message[0, 60]}", font, { color: C_RED })
  end
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
Window.bgcolor = [40, 40, 40]
Window.caption = 'DXRuby GL Sound対話テスト'

font = Font.new(18)
test_idx = 0
frame = 0
page_dump = ENV['SOUND_PAGE_DUMP'] == '1'

Window.loop do
  frame += 1

  Window.draw_font(10, 430, "テスト #{test_idx + 1}/#{TESTS.size}: #{TESTS[test_idx][:name]}", font,
    { color: C_CYAN })
  Window.draw_font(10, 450, 'SPACE=次へ ESC=終了', font, { color: C_GREEN })

  begin
    TESTS[test_idx][:proc].call(font, frame)
  rescue => e
    Window.draw_font(10, 200, "ERROR: #{e.message[0, 60]}", font, { color: C_RED })
    Window.draw_font(10, 225, e.backtrace.first.to_s[0, 80], font, { color: C_RED })
  end

  if page_dump
    # ヘッドレス検証用：各ページ2フレーム描画して自動で進む
    if frame >= 2
      test_idx += 1
      frame = 0
      break if test_idx >= TESTS.size
    end
  elsif Input.key_push?(K_SPACE)
    test_idx = (test_idx + 1) % TESTS.size
    frame = 0
  end

  break if Input.key_push?(K_ESCAPE)
end

# 後始末（再生中の声を止めて解放）
[$bgm, $poly, $mem_sound, $gen1, $gen2, $gen3].each do |s|
  begin
    s&.stop
    s&.dispose unless s&.disposed?
  rescue
  end
end
begin
  $mid[:obj]&.stop rescue nil
end
begin
  $se&.dispose unless $se&.disposed? rescue nil
end
