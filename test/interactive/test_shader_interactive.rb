# test/interactive/test_shader_interactive.rb - Shader API 対話テスト（目視＋自動確認）
#
# 実行方法（リポジトリルートから）:
#   ruby -Ilib test/interactive/test_shader_interactive.rb
#   ruby -Ilib test/interactive/test_shader_interactive.rb --auto   # 自動チェックのみ
#
# 操作:
#   SPACE : 次のページへ / ESC : 終了
#
# 構成:
#   Part 1: GL 自動チェック（起動時に実行、コンソール＋0ページ目に結果表示）
#   Part 2: 各 API の描画・表示確認ページ
#
# 評価基準は test/README.md の「テスト評価フォーム（Shader）」を参照。
# 制約事項は doc/limitation.md §8.1／§8.2 を参照。
# 引数検証のうちウィンドウ不要分は test/unit/test_shader_unit.rb で行う。

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))
require 'dxruby'

# -------------------------------------------------------------------
# Part 1: GL 自動チェック（doc/Shader.md のふるまいを検証）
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

PASS_FRAG = <<~GLSL
  in vec2 vTexCoord;
  in vec4 vColor;
  out vec4 FragColor;
  uniform sampler2D tex0;
  void main() {
    FragColor = texture(tex0, vTexCoord) * vColor;
  }
GLSL

begin
  # --- Core.new: コンパイル ---
  core = Shader::Core.new(PASS_FRAG)
  check.call('valid fragment compiles', !core.disposed?)
  check_raises.call('broken GLSL raises DXRubyError', DXRuby::DXRubyError) do
    Shader::Core.new('void main( { broken !!!')
  end
  check_raises.call('HLSL is rejected', DXRuby::DXRubyError) do
    Shader::Core.new(<<~HLSL)
      texture tex0;
      sampler Samp0 = sampler_state { Texture = <tex0>; };
      float4 PS(float2 input : TEXCOORD0) : COLOR0 { return tex2D(Samp0, input); }
      technique Normal { pass P0 { PixelShader = compile ps_2_0 PS(); } }
    HLSL
  end

  # --- Core.new: サンプラー・param ---
  c2 = Shader::Core.new(PASS_FRAG, { :a => :float },
    { :wrap_u => :repeat, :wrap_v => :repeat, :filter => :nearest })
  check.call('sampler opts accepted',
    c2.sampler_opts == { :wrap_u => 1, :wrap_v => 1, :filter => 0 })
  check.call('param includes technique',
    Shader::Core.new(PASS_FRAG).param[:technique] == :technique)
  check.call('param roundtrips declarations',
    Shader::Core.new(PASS_FRAG, { 'k' => :float, :n => :int }).param[:k] == :float)

  # --- Shader.new / technique / setter・getter ---
  sh = Shader.new(core)
  check.call('technique default nil', sh.technique.nil?)
  sh.technique = 'Normal'
  check.call('technique= roundtrip', sh.technique == 'Normal')
  check_raises.call('technique= non-string raises TypeError', TypeError) { sh.technique = 123 }
  check_raises.call('Shader.new non-core raises TypeError', TypeError) { Shader.new('x') }
  check_raises.call('Shader.new bad technique name raises TypeError', TypeError) do
    Shader.new(core, 123)
  end

  cf = Shader::Core.new(PASS_FRAG, { :bright => :float, :mode => :int, :sub => :texture })
  sf = Shader.new(cf, 'T1')
  check.call('technique via ctor', sf.technique == 'T1')
  ssym = Shader.new(cf, :SymTech)
  check.call('technique symbol preserved', ssym.technique == :SymTech)
  sf.bright = [0.5, 0.5, 0.5]
  sf.mode = 2
  check.call('float getter', sf.bright == [0.5, 0.5, 0.5])
  check.call('int getter', sf.mode == 2)
  check.call('unset getter nil', sf.sub.nil?)

  # --- dispose ---
  cd = Shader::Core.new(PASS_FRAG)
  check.call('disposed? false', cd.disposed? == false)
  check.call('dispose returns self', cd.dispose.equal?(cd))
  check.call('disposed? true', cd.disposed? == true)
  check_raises.call('double dispose raises', DXRuby::DXRubyError) { cd.dispose }
  check_raises.call('Shader.new with disposed core raises', DXRuby::DXRubyError) do
    Shader.new(cd)
  end

  # --- draw_shader: パススルー一致・別名 ---
  img = Image.new(32, 32, [0, 0, 255])
  rt_plain = RenderTarget.new(32, 32)
  rt_plain.draw(0, 0, img)
  rt_plain.update
  rt_sh = RenderTarget.new(32, 32)
  rt_sh.draw_shader(0, 0, img, Shader.new(core))
  rt_sh.update
  a = rt_plain.to_image
  b = rt_sh.to_image
  same = [0, 15, 31].all? do |x|
    [0, 15, 31].all? { |y| a.get_pixel(x, y) == b.get_pixel(x, y) }
  end
  check.call('passthrough matches plain draw', same)
  check.call('draw_shader alias', rt_sh.respond_to?(:drawShader))
  check.call('Window draw_shader alias', Window.respond_to?(:drawShader))

  # --- uniform: 強制赤 ---
  red_frag = <<~GLSL
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    void main() {
      vec4 c = texture(tex0, vTexCoord);
      c.r = 1.0;
      FragColor = c * vColor;
    }
  GLSL
  rt_red = RenderTarget.new(32, 32)
  rt_red.draw_shader(0, 0, img, Shader.new(Shader::Core.new(red_frag)))
  rt_red.update
  px = rt_red.to_image.get_pixel(16, 16)
  check.call('forced red (magenta)', ((px >> 16) & 0xFF) == 255 && (px & 0xFF) == 255)

  # --- uniform: float/int/texture/matrix/vector ---
  mix_frag = <<~GLSL
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    uniform sampler2D sub;
    uniform float k;
    uniform int n;
    uniform vec4 vc;
    uniform mat4 m;
    void main() {
      vec4 a = texture(tex0, vTexCoord);
      vec4 b = texture(sub, vTexCoord);
      vec4 c = mix(a, b, k) + vc * 0.0 + (m * vec4(0.0, 0.0, 0.0, 1.0)) * 0.0;
      if (n == 123) { c.b = 1.0; }
      FragColor = c * vColor;
    }
  GLSL
  mc = Shader::Core.new(mix_frag,
    { :k => :float, :n => :int, :sub => :texture, :vc => :float, :m => :float })
  ms = Shader.new(mc)
  ms.k = 0.5
  ms.n = 123
  ms.vc = Vector.new(0.0, 0.0, 0.0, 0.0)
  ms.m = Matrix.new
  sub_img = Image.new(32, 32, [255, 0, 0])
  ms.sub = sub_img
  rt_mix = RenderTarget.new(32, 32)
  rt_mix.draw_shader(0, 0, img, ms)
  rt_mix.update
  mpx = rt_mix.to_image.get_pixel(16, 16)
  mr = (mpx >> 16) & 0xFF
  mg = (mpx >> 8) & 0xFF
  mb = mpx & 0xFF
  # mix(blue, red, 0.5) => ~127,0,127、n==123 で b=255
  check.call('mix+int+texture uniforms', (mr - 127).abs <= 2 && mg <= 2 && mb == 255)
  check_raises.call('texture param rejects Integer', DXRuby::DXRubyError) do
    ms.sub = 123
    Window.draw_shader(0, 0, img, ms)
  end
  ms.sub = sub_img
  check_raises.call('float array over 16 raises', DXRuby::DXRubyError) do
    ms.k = Array.new(17, 0.5)
    Window.draw_shader(0, 0, img, ms)
  end
  ms.k = 0.5

  # --- スナップショット意味論（§8.2）: 予約後の変更は反映されない ---
  rt_snap = RenderTarget.new(32, 32)
  rt_snap.draw_shader(0, 0, img, ms)
  ms.k = 0.0
  ms.n = 0
  rt_snap.update
  spx = rt_snap.to_image.get_pixel(16, 16)
  check.call('queued draw keeps snapshot', (((spx >> 16) & 0xFF) - 127).abs <= 2 && (spx & 0xFF) == 255)
  ms.k = 0.5
  ms.n = 123

  # --- Window.draw_shader ---
  n = 0
  Window.loop do
    Window.draw_shader(0, 0, img, Shader.new(core))
    n += 1
    break if n >= 2
  end
  check.call('window loop with draw_shader ran', n == 2)

  # --- RT ソース＋wrap=repeat ---
  rtsrc = RenderTarget.new(32, 32)
  rtsrc.draw_box_fill(0, 0, 32, 32, [0, 255, 0])
  wrap_frag = <<~GLSL
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    void main() {
      FragColor = texture(tex0, fract(vTexCoord * 2.0)) * vColor;
    }
  GLSL
  wc = Shader::Core.new(wrap_frag, {}, { :wrap_u => :repeat, :wrap_v => :repeat })
  rt_w = RenderTarget.new(32, 32)
  rt_w.draw_shader(0, 0, rtsrc, Shader.new(wc))
  rt_w.update
  wpx = rt_w.to_image.get_pixel(16, 16)
  check.call('RT source + repeat wrap draws green', ((wpx >> 8) & 0xFF) == 255)

  # --- draw_ex with :shader ---
  rt_ex = RenderTarget.new(32, 32)
  rt_ex.draw_ex(0, 0, img, { :shader => Shader.new(core) })
  rt_ex.update
  same_ex = [0, 15, 31].all? do |x|
    [0, 15, 31].all? { |y| a.get_pixel(x, y) == rt_ex.to_image.get_pixel(x, y) }
  end
  check.call('draw_ex identity+shader matches plain', same_ex)
  rt_rot = RenderTarget.new(64, 64)
  rt_rot.draw_ex(32, 32, img, { :angle => 45.0, :shader => Shader.new(core) })
  rt_rot.update
  check.call('draw_ex rotated+shader draws something', rt_rot.to_image.get_pixel(48, 48) != 0)
  check_raises.call('draw_ex bad shader raises TypeError', TypeError) do
    rt_rot.draw_ex(0, 0, img, { :shader => 123 })
  end
  cd2 = Shader::Core.new(PASS_FRAG)
  sd2 = Shader.new(cd2)
  cd2.dispose
  check_raises.call('draw_ex disposed core raises DXRubyError', DXRuby::DXRubyError) do
    rt_rot.draw_ex(0, 0, img, { :shader => sd2 })
  end
  rt_ab = RenderTarget.new(32, 32)
  rt_ab.draw_ex(0, 0, img, { :alpha => 128, :blend => :add, :shader => Shader.new(core) })
  rt_ab.update
  check.call('draw_ex alpha/blend+shader runs', true)
  n = 0
  Window.loop do
    Window.draw_ex(10, 10, img, { :angle => 30.0, :shader => Shader.new(core) })
    n += 1
    break if n >= 2
  end
  check.call('Window.draw_ex with shader ran', n == 2)

  # --- Sprite#shader ---
  sp0 = Sprite.new(0, 0, img)
  check.call('shader default nil', sp0.shader.nil?)
  sp0.shader = Shader.new(core)
  check.call('shader= roundtrip', sp0.shader.is_a?(Shader))
  check.call('param_hash includes shader', sp0.param_hash[:shader].equal?(sp0.shader))
  sp1 = Sprite.new({ :x => 5, :y => 6, :image => img, :shader => sp0.shader })
  check.call('Sprite.new hash accepts shader', sp1.shader.equal?(sp0.shader))
  t1 = RenderTarget.new(64, 64)
  sp = Sprite.new(8, 8, img)
  sp.target = t1
  sp.angle = 30.0
  sp.alpha = 200
  sp.shader = Shader.new(core)
  sp.draw
  t1.update
  t2 = RenderTarget.new(64, 64)
  t2.draw_ex(8, 8, img, sp.param_hash)
  t2.update
  same_sp = [8, 20, 40].all? do |x|
    [8, 20, 40].all? { |y| t1.to_image.get_pixel(x, y) == t2.to_image.get_pixel(x, y) }
  end
  check.call('sprite draw with shader == draw_ex(param_hash)', same_sp)
  check.call('sprite draw returns self', sp.draw.equal?(sp))
  sv = Sprite.new(0, 0, img)
  sv.visible = false
  sv.shader = Shader.new(core)
  sv.target = RenderTarget.new(16, 16)
  check.call('invisible shader draw no-op', sv.draw.equal?(sv))
  sn = Sprite.new(0, 0)
  sn.shader = Shader.new(core)
  check.call('nil-image shader draw no-op', sn.draw.equal?(sn))
  check_raises.call('bad sprite shader raises TypeError at draw', TypeError) do
    sb = Sprite.new(0, 0, img)
    sb.shader = 123
    sb.target = RenderTarget.new(16, 16)
    sb.draw
  end
  t3 = RenderTarget.new(64, 64)
  s3 = Sprite.new(4, 4, img)
  s3.target = t3
  s3.shader = Shader.new(core)
  Sprite.draw([s3])
  t3.update
  check.call('Sprite.draw array with shader draws', t3.to_image.get_pixel(10, 10) != 0)
rescue => e
  CHECKS << ["EXCEPTION: #{e.class}: #{e.message}", false]
  puts "EXCEPTION: #{e.class}: #{e.message}"
  puts e.backtrace.first(5)
end

AUTO_FAIL = CHECKS.count { |_, ok| !ok }
puts "AUTO: #{CHECKS.length - AUTO_FAIL}/#{CHECKS.length} passed"

if ARGV.include?('--auto') || ENV['SHADER_AUTO'] == '1'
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

$sh_img ||= nil

def sh_checkboard(w, h)
  img = Image.new(w, h)
  img.box_fill(0, 0, w - 1, h - 1, [30, 30, 90])
  img.circle_fill(w / 2, h / 2, [w, h].min / 3, [220, 180, 60])
  img.box(0, 0, w - 1, h - 1, C_WHITE)
  img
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

add_test('パススルー比較', '通常描画とシェーダ描画の見た目が一致すること') do |font, _frame|
  Window.draw_font(10, 10, 'Test: パススルー比較（左=draw／右=draw_shader）', font, { color: C_WHITE })
  $sh_img ||= sh_checkboard(160, 120)
  $sh_pass ||= Shader.new(Shader::Core.new(PASS_FRAG))
  Window.draw(60, 120, $sh_img)
  Window.draw_shader(300, 120, $sh_img, $sh_pass)
  Window.draw_font(60, 260, 'draw', font, { color: C_WHITE })
  Window.draw_font(300, 260, 'draw_shader', font, { color: C_WHITE })
  Window.draw_font(60, 290, '左右が一致すれば正常', font, { color: C_CYAN })
end

add_test('エフェクト', 'グレースケール・赤強調・波打ちが見えること') do |font, frame|
  Window.draw_font(10, 10, 'Test: エフェクト', font, { color: C_WHITE })
  $sh_img ||= sh_checkboard(160, 120)
  $sh_gray ||= Shader.new(Shader::Core.new(<<~GLSL))
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    void main() {
      vec4 c = texture(tex0, vTexCoord);
      float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
      FragColor = vec4(g, g, g, c.a) * vColor;
    }
  GLSL
  $sh_red ||= Shader.new(Shader::Core.new(<<~GLSL))
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    void main() {
      vec4 c = texture(tex0, vTexCoord);
      c.r = 1.0;
      FragColor = c * vColor;
    }
  GLSL
  $sh_wave_core ||= Shader::Core.new(<<~GLSL, { :t => :float }, { :wrap_u => :repeat })
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    uniform float t;
    void main() {
      vec2 uv = vTexCoord + vec2(sin(vTexCoord.y * 40.0 + t) * 0.03, 0.0);
      FragColor = texture(tex0, uv) * vColor;
    }
  GLSL
  $sh_wave = Shader.new($sh_wave_core)
  $sh_wave.t = frame * 0.15
  Window.draw_shader(40, 120, $sh_img, $sh_gray)
  Window.draw_font(40, 260, 'grayscale', font, { color: C_WHITE })
  Window.draw_shader(240, 120, $sh_img, $sh_red)
  Window.draw_font(240, 260, 'red boost', font, { color: C_WHITE })
  Window.draw_shader(440, 120, $sh_img, $sh_wave)
  Window.draw_font(440, 260, 'wave（うねうね動く）', font, { color: C_WHITE })
end

add_test('変形＋テクスチャ合成', '回転・拡縮と2枚合成（kで混合）が見えること') do |font, frame|
  Window.draw_font(10, 10, 'Test: 変形＋テクスチャ合成', font, { color: C_WHITE })
  $sh_img ||= sh_checkboard(160, 120)
  $sh_img2 ||= Image.new(160, 120, [180, 40, 40]).circle_fill(80, 60, 45, [40, 180, 180])
  $sh_mix_core ||= Shader::Core.new(<<~GLSL, { :k => :float, :sub => :texture })
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    uniform sampler2D sub;
    uniform float k;
    void main() {
      FragColor = mix(texture(tex0, vTexCoord), texture(sub, vTexCoord), k) * vColor;
    }
  GLSL
  $sh_mix = Shader.new($sh_mix_core)
  $sh_mix.k = (Math.sin(frame * 0.05) * 0.5 + 0.5).round(3)
  $sh_mix.sub = $sh_img2
  Window.draw_ex(80, 130, $sh_img,
    { :angle => frame % 360, :scale_x => 0.9, :scale_y => 0.9, :shader => $sh_mix })
  Window.draw_font(80, 300, '回転＋2枚合成（kが0〜1で往復）', font, { color: C_WHITE })
  Window.draw_ex(360, 130, $sh_img,
    { :alpha => 160, :blend => :add, :shader => Shader.new(Shader::Core.new(PASS_FRAG)) })
  Window.draw_font(360, 300, 'alpha=160 blend=:add', font, { color: C_WHITE })
end

add_test('Sprite連携', 'shader付きスプライトが回転しながら動くこと') do |font, frame|
  Window.draw_font(10, 10, 'Test: Sprite連携', font, { color: C_WHITE })
  $sh_img ||= sh_checkboard(120, 90)
  $sh_sp_wave_core ||= Shader::Core.new(<<~GLSL, { :t => :float }, { :wrap_u => :repeat })
    in vec2 vTexCoord;
    in vec4 vColor;
    out vec4 FragColor;
    uniform sampler2D tex0;
    uniform float t;
    void main() {
      vec2 uv = vTexCoord + vec2(0.0, sin(vTexCoord.x * 30.0 + t) * 0.04);
      FragColor = texture(tex0, uv) * vColor;
    }
  GLSL
  s = Sprite.new(120 + (frame * 2 % 200), 150, $sh_img)
  s.angle = frame % 360
  s.shader = Shader.new($sh_sp_wave_core)
  s.shader.t = frame * 0.2
  s.draw
  Window.draw_font(120, 300, 'shader付きSprite（移動＋回転＋波）', font, { color: C_WHITE })
  Window.draw_font(120, 330, "param_hash[:shader]=#{s.param_hash[:shader].class}", font,
    { color: C_CYAN })
end

# -------------------------------------------------------------------
# メインループ
# -------------------------------------------------------------------
# SHADER_PAGE_DUMP=1: ヘッドレス検証用。各ページを2フレームずつ描画して
# 終了する（キー入力不要。ページ内で例外があれば非ゼロ終了）。
if ENV['SHADER_PAGE_DUMP'] == '1'
  font_dump = Font.new(18)
  page = 0
  fcount = 0
  failed = false
  Window.loop do
    fcount += 1
    begin
      TESTS[page][:proc].call(font_dump, fcount)
    rescue => e
      puts "PAGE FAIL #{page} (#{TESTS[page][:name]}): #{e.class}: #{e.message}"
      failed = true
    end
    if fcount >= 2
      page += 1
      fcount = 0
      break if page >= TESTS.size
    end
  end
  puts(failed ? 'PAGES: FAIL' : "PAGES: all #{TESTS.size} pages rendered")
  DXRubyGL.window_shutdown
  exit(failed ? 1 : 0)
end

Window.bgcolor = [40, 40, 40]
Window.caption = 'DXRuby GL Shader対話テスト'

font = Font.new(18)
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
