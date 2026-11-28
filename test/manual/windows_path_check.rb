# test/manual/windows_path_check.rb - ファイルパスと文字列エンコーディングの手動確認
#
# CP932 で表せない文字（한글・é）を含むフォルダで、画像・音声・SoundFont・
# SoundEffect・フォント・スクリーンショットの読み書きと、Shift_JIS の
# キャプション・文字描画を確認する。単体テストの日本語パスは CP932 で
# 表せる文字だけなので、Windows で UTF-16 のパスを開けているかはこの
# スクリプトで確かめる。ウィンドウが開き、音が鳴る。
#
# 実行方法（リポジトリのルートで）: bundle exec ruby -Ilib test/manual/windows_path_check.rb
# 合格: 全項目 OK、最後に ALL OK（終了コード 0）。音が鳴ることも耳で確認する。
require 'dxruby'
require 'fileutils'
require 'tmpdir'

SJIS = Encoding::Windows_31J
base = Dir.mktmpdir('dxgl')
dir  = File.join(base, '検証_한글_é') # 한글・é は CP932 で表せない文字
FileUtils.mkdir_p(dir)
res  = File.expand_path(File.join(__dir__, '..', '..', 'resources'))
$ng = 0

def check(name)
  yield
  puts "OK  #{name}"
rescue StandardError, ScriptError => e
  $ng += 1
  puts "NG  #{name}: #{e.class}: #{e.message}"
end

check('Image save/load') do
  path = File.join(dir, '画像_한.png')
  Image.new(4, 3, [255, 10, 20, 30]).save(path, FORMAT_PNG)
  raise 'file not created' unless File.exist?(path)
  img = Image.load(path)
  raise "pixel #{img[1, 1].inspect}" unless img[1, 1] == [255, 10, 20, 30]
end

check('Image load (Shift_JIS path)') do
  path = File.join(base, '画像.png')
  Image.new(2, 2, [255, 1, 2, 3]).save(path.encode(SJIS), FORMAT_PNG)
  raise 'pixel' unless Image.load(path.encode(SJIS))[0, 0] == [255, 1, 2, 3]
end

{ 'Sound WAV' => 'maou_se_system49.wav', 'Sound OGG' => 'maou_game_battle21.ogg',
  'Sound MIDI' => 'maou_game_boss08.mid' }.each do |label, file|
  check(label) do
    path = File.join(dir, "音_한#{File.extname(file)}")
    FileUtils.cp(File.join(res, file), path)
    s = Sound.new(path)
    s.play
    sleep 1
    s.stop
    s.dispose
  end
end

check('Sound.soundfont_path') do
  sf = File.join(dir, 'bank_한.sf2')
  FileUtils.cp(Sound.soundfont_path, sf)
  Sound.soundfont_path = sf
  Sound.new(File.join(dir, '音_한.mid')).dispose
ensure
  Sound.soundfont_path = nil
end

check('SoundEffect save/load') do
  path = File.join(dir, '効果音_한.wav')
  SoundEffect.new(50, WAVE_SIN) { [440, 100] }.save(path)
  raise 'file not created' unless File.exist?(path)
  raise 'empty' if SoundEffect.new(path).to_a.empty?
end

check('Font.install') do
  src = ['C:/Windows/Fonts/arial.ttf', '/System/Library/Fonts/Supplemental/Arial.ttf'].find { |f| File.exist?(f) }
  path = File.join(dir, "フォント_한_#{Process.pid}.ttf")
  FileUtils.cp(src, path)
  names = Font.install(path)
  raise "install returned #{names.inspect}" if names.nil? || names.empty?
end

check('screenshot + Shift_JIS caption/text') do
  shot = File.join(dir, '画面_한.png')
  font = Font.new(24)
  Window.caption = 'キャプション確認'.encode(SJIS)
  frames = 0
  Window.loop do
    Window.draw_font(10, 10, '日本語テキスト'.encode(SJIS), font)
    frames += 1
    Window.get_screen_shot(shot, FORMAT_PNG) if frames == 3
    break if frames >= 6
  end
  raise 'screenshot not created' unless File.exist?(shot)
  raise "caption #{Window.caption.inspect}" unless Window.caption == 'キャプション確認'
end

puts($ng.zero? ? 'ALL OK' : "#{$ng} NG")
FileUtils.rm_rf(base)
exit($ng.zero? ? 0 : 1)
