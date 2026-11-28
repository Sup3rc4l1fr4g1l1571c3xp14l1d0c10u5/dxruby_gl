# test/interactive/test_font_interactive.rb - Font API 対話テスト（目視＋自動確認）
#
# 実行方法:
#   ruby -Ilib test/interactive/test_font_interactive.rb
#   ruby -Ilib test/interactive/test_font_interactive.rb --auto   # 自動チェックのみ
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#
# 構成:
#   Part 1: GL 自動チェック（起動時に実行、コンソール＋0ページ目に結果表示）
#   Part 2: 各 API の描画・表示確認ページ
#
# 評価基準は test/README.md の「テスト評価フォーム（Font）」を参照。
# 制約事項は doc/limitation.md §4 を参照。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby'
require 'stringio'

# -------------------------------------------------------------------
# Part 1: GL 自動チェック（doc/Font.md のふるまいを検証）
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

begin
  # new の各形式
  f24 = Font.new(24)

  check.call('new(size) size==24', f24.size == 24)
  check.call('fontname default nil', f24.fontname.nil?)
  check.call('name non-empty', !f24.name.to_s.empty?)
  check.call('italic default false', f24.italic == false)
  check.call('weight default false', f24.weight == false)
  check.call('auto_fitting default false', f24.auto_fitting == false)
  check.call('disposed? false', f24.disposed? == false)

  f32 = Font.new(32, 'Arial')
  check.call('new(size,name)', f32.size == 32 && f32.fontname == 'Arial')

  fbool = Font.new(24, 'Arial', weight: true, italic: true, auto_fitting: true)
  check.call('option weight:true', fbool.weight == true)
  check.call('option italic:true', fbool.italic == true)
  check.call('option auto_fitting:true', fbool.auto_fitting == true)

  f700 = Font.new(24, 'Arial', weight: 700)
  check.call('option weight:700', f700.weight == 700)

  fleg = Font.new('Arial', 20)
  check.call('legacy (name,size)', fleg.size == 20 && fleg.fontname == 'Arial')

  fstr = Font.new(24, 'Arial', 'weight' => 1000)
  check.call('string key option', fstr.weight == 1000)

  fopt = Font.new(24, { weight: 700 })
  check.call('new(size,option-hash)', fopt.size == 24 && fopt.fontname.nil? && fopt.weight == 700)

  # unknown family falls back to the default font with a warning (DirectWrite parity)
  begin
    old_err = $stderr
    $stderr = StringIO.new
    fmiss = Font.new(24, '__no_such_font_xyz__')
    warn_msg = $stderr.string
  ensure
    $stderr = old_err
  end
  check.call('unknown font no raise', !fmiss.nil?)
  check.call('unknown font warns', warn_msg.include?('__no_such_font_xyz__'))
  check.call('unknown font uses default family', fmiss.name == Font.new(24).name)
  check.call('unknown font keeps requested fontname', fmiss.fontname == '__no_such_font_xyz__')

  # default request loads without a warning
  begin
    old_err = $stderr
    $stderr = StringIO.new
    fdef = Font.new(24)
    def_msg = $stderr.string
  ensure
    $stderr = old_err
  end
  check.call('default font no warning', def_msg.empty?)
  check.call('default font name non-empty', !fdef.name.to_s.empty?)

  # get_width
  check.call('get_width ascii>0', f24.get_width('Hello') > 0)
  check.call('getWidth alias', f24.getWidth('Hello') == f24.get_width('Hello'))
  check.call('get_width japanese>0', f24.get_width('あいう漢字') > 0)
  check.call('get_width newline ignored',
    f24.get_width("A\nB") == f24.get_width('AB') &&
    f24.get_width("A\r\nB") == f24.get_width('AB'))
  check_raises.call('get_width non-string raises TypeError', TypeError) { f24.get_width(123) }

  # weight>=700 は1文字+1pxずつ太い
  fnorm = Font.new(24, 'Arial')
  check.call('bold wider by char count',
    f700.get_width('Hello') == fnorm.get_width('Hello') + 5)

  # auto_fitting
  ffit = Font.new(24, 'Arial', auto_fitting: true)
  check.call('auto_fitting width>0', ffit.get_width('ABC') > 0)
  check.call('auto_fitting width>=normal', ffit.get_width('ABC') >= fnorm.get_width('ABC'))

  # info
  fi = f24.info('A')
  check.call('info struct 7 members',
    fi.is_a?(Struct) &&
    fi.members == %i[gm_blackbox_x gm_blackbox_y gm_cellinc_x
                     gmpt_glyphorigin_x gmpt_glyphorigin_y
                     tm_ascent tm_descent])
  check.call('info values Integer', fi.to_a.all? { |v| v.is_a?(Integer) })
  check.call('info blackbox>0', fi.gm_blackbox_x > 0 && fi.gm_blackbox_y > 0)
  check_raises.call('info empty raises DXRubyError', DXRuby::DXRubyError) { f24.info('') }
  check_raises.call('info non-string raises TypeError', TypeError) { f24.info(123) }

  # default
  check.call('default size 24', Font.default.size == 24)
  prev_default = Font.default
  nd = Font.new(16)
  Font.default = nd
  check.call('default= works', Font.default.equal?(nd))
  Font.default = prev_default
  check_raises.call('default= non-Font raises TypeError', TypeError) { Font.default = 'x' }

  # install
  check_raises.call('install non-string raises TypeError', TypeError) { Font.install(nil) }
  check_raises.call('install missing raises DXRubyError', DXRuby::DXRubyError) do
    Font.install('C:/no_such_font_xyz_12345.ttf')
  end
  if File.exist?('C:/Windows/Fonts/arial.ttf')
    r1 = Font.install('C:/Windows/Fonts/arial.ttf')
    check.call('install returns Array', r1.is_a?(Array))
    r2 = Font.install('C:/Windows/Fonts/arial.ttf')
    check.call('install duplicate -> []', r2 == [])
  else
    puts 'SKIP: install valid-file checks (arial.ttf not found)'
  end

  # TTC 対応 (Windows のみ、Yu Gothic 系が存在する場合)
  if RUBY_PLATFORM =~ /mingw|mswin/ && File.exist?('C:/Windows/Fonts/YuGothM.ttc')
    begin
      old_err = $stderr
      $stderr = StringIO.new
      fyu = Font.new(24, 'Yu Gothic UI')
      yu_msg = $stderr.string
    ensure
      $stderr = old_err
    end
    check.call('ttc Yu Gothic UI no fallback warning', yu_msg.empty?)
    check.call('ttc Yu Gothic UI family', fyu.name.include?('Yu Gothic UI'))
    check.call('ttc Yu Gothic UI japanese width>0', fyu.get_width('あいう漢字') > 0)
    check.call('ttc Yu Gothic UI Bold family',
      Font.new(24, 'Yu Gothic UI Bold').name.include?('Yu Gothic UI'))
    r_ttc = Font.install('C:/Windows/Fonts/YuGothB.ttc')
    check.call('ttc install returns Array', r_ttc.is_a?(Array))
    check.call('ttc duplicate install -> []',
      Font.install('C:/Windows/Fonts/YuGothB.ttc') == [])
  else
    puts 'SKIP: TTC checks (not Windows or YuGothM.ttc not found)'
  end

  # install 後も既定フォントは変わらない (DXRuby 互換: install は名前解決の
  # 候補追加のみで、既定も未知名フォールバック先も置き換えない)
  check.call('default unchanged after install', Font.new(24).name == fdef.name)
  begin
    old_err = $stderr
    $stderr = StringIO.new
    fmiss2 = Font.new(24, '__no_such_font_xyz__')
    miss2_msg = $stderr.string
  ensure
    $stderr = old_err
  end
  check.call('unknown font after install warns', miss2_msg.include?('__no_such_font_xyz__'))
  check.call('unknown font after install uses default family', fmiss2.name == fdef.name)

  # size バリデーション
  check_raises.call('new(0) raises DXRubyError', DXRuby::DXRubyError) { Font.new(0) }
  check_raises.call('new(-5) raises DXRubyError', DXRuby::DXRubyError) { Font.new(-5) }
  check_raises.call('new() raises ArgumentError', ArgumentError) { Font.new }
  check_raises.call('new type error', TypeError) { Font.new('oops') }

  # dispose
  fd = Font.new(16)
  fd.dispose
  check.call('disposed? true', fd.disposed? == true)
  check_raises.call('disposed size raises', DXRuby::DXRubyError) { fd.size }
  check_raises.call('disposed get_width raises', DXRuby::DXRubyError) { fd.get_width('x') }
  check_raises.call('disposed fontname raises', DXRuby::DXRubyError) { fd.fontname }
  check_raises.call('disposed info raises', DXRuby::DXRubyError) { fd.info('A') }
  check_raises.call('double dispose raises', DXRuby::DXRubyError) { fd.dispose }
rescue => e
  CHECKS << ["EXCEPTION: #{e.class}: #{e.message}", false]
  puts "EXCEPTION: #{e.class}: #{e.message}"
  puts e.backtrace.first(5)
end

AUTO_FAIL = CHECKS.count { |_, ok| !ok }
puts "AUTO: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed"

if ARGV.include?('--auto') || ENV['FONT_AUTO'] == '1'
  DXRubyGL.window_shutdown
  exit(AUTO_FAIL.zero? ? 0 : 1)
end

# -------------------------------------------------------------------
# Part 2: ページ式 API 確認
# -------------------------------------------------------------------
TESTS = []

def add_test(name, description, &block)
  TESTS << { name: name, description: description, proc: block }
end

add_test('自動チェック結果', 'Part 1 の全項目が PASS であること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 自動チェック結果', font, { color: C_WHITE })
  y = 45
  CHECKS.first(14).each do |name, ok|
    Window.draw_font(10, y, "#{ok ? 'PASS' : 'FAIL'}: #{name[0, 52]}", font,
      { color: ok ? C_GREEN : C_RED })
    y += 26
  end
  Window.draw_font(10, y + 6, "合計: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed", font,
    { color: AUTO_FAIL.zero? ? C_GREEN : C_RED })
end

add_test('サイズと名前', 'サイズ違いの3行と名前表示が正しいこと') do |font, _frame|
  Window.draw_font(10, 10, 'Test: サイズと名前', font, { color: C_WHITE })
  $fz16 ||= Font.new(16)
  $fz24 ||= Font.new(24)
  $fz48 ||= Font.new(48)
  Window.draw_font(30, 60, 'size 16 あいうABC', $fz16, { color: C_WHITE })
  Window.draw_font(30, 100, 'size 24 あいうABC', $fz24, { color: C_YELLOW })
  Window.draw_font(30, 150, 'size 48 ABC', $fz48, { color: C_CYAN })
  Window.draw_font(30, 230, "default size=#{Font.default.size}", font, { color: C_WHITE })
  Window.draw_font(30, 260, "Font.new(24).name=#{Font.new(24).name}", font, { color: C_WHITE })
  Window.draw_font(30, 290, "Font.new(24,'Arial').fontname=#{$fz24.fontname}", font, { color: C_WHITE })
  Window.draw_font(30, 320, "italic=#{$fz24.italic} weight=#{$fz24.weight} auto=#{$fz24.auto_fitting}", font,
    { color: C_WHITE })
end

add_test('太さ・斜体・補正', '4行の見た目と幅の違いが分かること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 太さ・斜体・補正', font, { color: C_WHITE })
  $f_norm ||= Font.new(24, 'Arial')
  $f_bold ||= Font.new(24, 'Arial', weight: 1000)
  $f_ital ||= Font.new(24, 'Arial', italic: true)
  $f_fit ||= Font.new(24, 'Arial', auto_fitting: true)
  Window.draw_font(30, 60, 'Normal ABC 123', $f_norm, { color: C_WHITE })
  Window.draw_font(30, 110, 'Bold ABC 123', $f_bold, { color: C_YELLOW })
  Window.draw_font(30, 160, 'Italic ABC 123', $f_ital, { color: C_CYAN })
  Window.draw_font(30, 210, 'Fitting ABC 123', $f_fit, { color: [255, 0, 255] })
  Window.draw_font(30, 270, "width norm=#{$f_norm.get_width('ABC 123')}", font, { color: C_WHITE })
  Window.draw_font(30, 300, "width bold=#{$f_bold.get_width('ABC 123')} italic=#{$f_ital.get_width('ABC 123')}", font,
    { color: C_WHITE })
  Window.draw_font(30, 330, "width fit=#{$f_fit.get_width('ABC 123')}", font, { color: C_WHITE })
end

add_test('日本語と幅', '日本語が読め、幅表示が計算と一致すること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: 日本語と幅', font, { color: C_WHITE })
  $f_jp ||= Font.new(24)
  Window.draw_font(30, 60, 'あいうえお漢字カナ', $f_jp, { color: C_WHITE })
  Window.draw_font(30, 110, 'Hello こんにちは 123', $f_jp, { color: C_YELLOW })
  w1 = $f_jp.get_width('あいう')
  w2 = $f_jp.get_width("A\nB")
  w3 = $f_jp.get_width('AB')
  Window.draw_font(30, 170, "get_width('あいう')=#{w1}", font, { color: C_CYAN })
  Window.draw_font(30, 200, "改行無視: A\\nB=#{w2} AB=#{w3} (一致が正)", font,
    { color: w2 == w3 ? C_GREEN : C_RED })
  Window.draw_font(30, 250, 'A\nB の描画↓（ABと詰めて表示）', font, { color: C_WHITE })
  Window.draw_font(30, 280, "A\nB", $f_jp, { color: C_WHITE })
end

add_test('info', '7項目の値が表示されること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: info', font, { color: C_WHITE })
  $f_info ||= Font.new(24)
  ia = $f_info.info('A')
  ij = $f_info.info('あ')
  Window.draw_font(30, 60, "info('A') =", font, { color: C_YELLOW })
  Window.draw_font(30, 90, "blackbox=#{ia.gm_blackbox_x}x#{ia.gm_blackbox_y} cellinc=#{ia.gm_cellinc_x}", font,
    { color: C_WHITE })
  Window.draw_font(30, 120, "origin=(#{ia.gmpt_glyphorigin_x},#{ia.gmpt_glyphorigin_y}) ascent=#{ia.tm_ascent} descent=#{ia.tm_descent}", font,
    { color: C_WHITE })
  Window.draw_font(30, 170, "info('あ') =", font, { color: C_YELLOW })
  Window.draw_font(30, 200, "blackbox=#{ij.gm_blackbox_x}x#{ij.gm_blackbox_y} cellinc=#{ij.gm_cellinc_x}", font,
    { color: C_WHITE })
  Window.draw_font(30, 230, "origin=(#{ij.gmpt_glyphorigin_x},#{ij.gmpt_glyphorigin_y}) ascent=#{ij.tm_ascent} descent=#{ij.tm_descent}", font,
    { color: C_WHITE })
end

add_test('edge/shadowとImage描画', '縁取り・影とImage上の文字が見えること') do |font, frame|
  Window.draw_font(10, 10, 'Test: edge/shadowとImage描画', font, { color: C_WHITE })
  $f_ex ||= Font.new(28, 'Arial', weight: true)
  Window.draw_font_ex(30, 60, 'Edge + Shadow ABC', $f_ex,
    { color: C_WHITE, edge_width: 2, edge_color: C_RED, shadow: true, shadow_x: 3, shadow_y: 3 })
  Window.draw_font_ex(30, 120, '改行無視 AB', $f_ex, { color: C_YELLOW })
  $f_img ||= begin
    img = Image.new(340, 60)
    img.box_fill(0, 0, 339, 59, [20, 20, 60])
    f = Font.new(24)
    img.draw_font(10, 8, 'Image上の文字', f, [255, 255, 255])
    img
  end
  Window.draw(30, 200, $f_img)
  Window.draw_font(30, 270, 'Image#draw_font の結果↑', font, { color: C_CYAN })
  _ = frame
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
Window.bgcolor = [40, 40, 40]
Window.caption = 'DXRuby GL Font対話テスト'

font = Font.new(18)
p font.name
test_idx = 0
frame = 0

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

  if Input.key_push?(K_SPACE)
    test_idx = (test_idx + 1) % TESTS.size
    frame = 0
  end

  break if Input.key_push?(K_ESCAPE)
end
