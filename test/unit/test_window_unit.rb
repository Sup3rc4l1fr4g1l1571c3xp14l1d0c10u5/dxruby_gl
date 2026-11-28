# test/unit/test_window_unit.rb - Window API 単体テスト（ウィンドウ不要）

# 実行方法:
#   ruby -Ilib test/unit/test_window_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - pending 設定の保持・取得 (width/height/x/y/caption/scale/fps/...)
#   - blend シンボル変換、ダイアログ用フィルタ変換
#   - 定数値、before_call/after_call、get_load 等
# ウィンドウ生成が必要な描画・ダイアログ・スクリーンショットは
# test/interactive/test_window_interactive.rb（対話テスト）で確認する。
#
# 注意: DXRubyGL の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_WINDOW_LOADED = true
rescue LoadError
  DXRUBY_WINDOW_LOADED = false
end

class TestWindowUnit < Minitest::Test
  # 保存・復元する Window 内部状態（クラス変数）
  PENDING_VARS = %i[
    @@pending_x @@pending_y @@pending_width @@pending_height
    @@pending_caption @@pending_fps @@pending_windowed @@pending_bgcolor
    @@pending_scale @@pending_frameskip @@pending_min_filter
    @@pending_mag_filter @@pending_ox @@pending_oy
  ].freeze

  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_WINDOW_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    @saved = {}
    PENDING_VARS.each do |v|
      @saved[v] = DXRuby::Window.class_variable_get(v)
    end
  end

  def teardown
    return unless DXRUBY_WINDOW_LOADED
    PENDING_VARS.each do |v|
      DXRuby::Window.class_variable_set(v, @saved[v])
    end
    DXRuby::Window.before_call.clear
    DXRuby::Window.after_call.clear
  end

  # ----------------------------------------------------------
  # 定数
  # ----------------------------------------------------------

  def test_filter_constants_match_d3d_values
    assert_equal 1, TEXF_POINT
    assert_equal 2, TEXF_LINEAR
    assert_equal 7, TEXF_GAUSSIANQUAD
  end

  def test_format_constants
    assert_equal 0, FORMAT_JPG
    assert_equal 0, FORMAT_JPEG
    assert_equal 1, FORMAT_PNG
    assert_equal 2, FORMAT_BMP
    assert_equal 3, FORMAT_DDS
  end

  # ----------------------------------------------------------
  # 開閉状態（未生成時）
  # ----------------------------------------------------------

  def test_created_closed_before_init
    assert_equal false, Window.created?
    assert_equal true, Window.closed?
  end

  def test_close_without_window_returns_nil
    assert_nil Window.close
  end

  def test_loop_without_block_raises
    assert_raises(LocalJumpError) { Window.loop }
  end

  # ----------------------------------------------------------
  # 位置・サイズ（pending）
  # ----------------------------------------------------------

  def test_width_height_pending
    Window.width = 800
    Window.height = 600
    assert_equal 800, Window.width
    assert_equal 600, Window.height
  end

  def test_x_y_pending
    Window.x = 100
    Window.y = 200
    assert_equal 100, Window.x
    assert_equal 200, Window.y
  end

  def test_x_y_default_zero_when_unset
    # No position request yet: getters report 0 and initialization must
    # leave the window at the OS default position (no move to (0,0)).
    assert_equal 0, Window.x
    assert_equal 0, Window.y
  end

  def test_resize_pending
    assert_nil Window.resize(320, 240)
    assert_equal 320, Window.width
    assert_equal 240, Window.height
  end

  def test_caption_pending
    Window.caption = 'unit test'
    assert_equal 'unit test', Window.caption
  end

  def test_caption_default
    # DXRuby parity: windows are decorated and show a default title.
    # (Pending value - no window is created in unit tests.)
    assert_equal 'DXRubyGL Application', Window.caption
  end

  def test_scale_pending
    Window.scale = 2.0
    assert_in_delta 2.0, Window.scale, 1e-6
  end

  # ----------------------------------------------------------
  # フルスクリーン・FPS
  # ----------------------------------------------------------

  def test_windowed_fullscreen_pending
    assert_equal true, Window.windowed?
    assert_equal false, Window.full_screen?
    Window.windowed = false
    assert_equal false, Window.windowed?
    assert_equal true, Window.full_screen?
    Window.full_screen = false
    assert_equal true, Window.windowed?
    assert_equal false, Window.full_screen?
  end

  def test_fps_setting_value
    # fps は設定値を返す（実測値ではない）
    Window.fps = 30
    assert_equal 30, Window.fps
    Window.fps = nil
    assert_nil Window.fps
    Window.fps = 0
    assert_equal 0, Window.fps
  end

  def test_frameskip_pending
    Window.frameskip = true
    assert_equal true, Window.frameskip?
    Window.frameskip = false
    assert_equal false, Window.frameskip?
  end

  # ----------------------------------------------------------
  # bgcolor / filter / ox-oy
  # ----------------------------------------------------------

  def test_bgcolor_roundtrip
    Window.bgcolor = [10, 20, 30]
    assert_equal [10, 20, 30], Window.bgcolor
    Window.bgcolor = 0xFF112233
    assert_equal [0x11, 0x22, 0x33], Window.bgcolor
  end

  def test_filter_pending
    Window.min_filter = TEXF_POINT
    Window.mag_filter = TEXF_GAUSSIANQUAD
    assert_equal TEXF_POINT, Window.min_filter
    assert_equal TEXF_GAUSSIANQUAD, Window.mag_filter
  end

  def test_filter_default_is_point
    # ライブラリ既定は TEXF_POINT (GL_NEAREST)。setup/teardown が
    # pending 値を保存・復元するため、ここで見えるのはロード時既定値。
    assert_equal TEXF_POINT, Window.min_filter
    assert_equal TEXF_POINT, Window.mag_filter
  end

  def test_ox_oy_pending
    Window.ox = 12
    Window.oy = -34
    assert_equal 12, Window.ox
    assert_equal(-34, Window.oy)
  end

  # ----------------------------------------------------------
  # その他（未生成時）
  # ----------------------------------------------------------

  def test_before_after_call_hash
    assert_kind_of Hash, Window.before_call
    assert_kind_of Hash, Window.after_call
    Window.before_call[:t] = proc { }
    Window.after_call[:t] = proc { }
    assert_equal 1, Window.before_call.size
    assert_equal 1, Window.after_call.size
  end

  def test_get_load_initial
    assert_equal 0.0, Window.get_load
    assert_equal 0.0, Window.getLoad
  end

  def test_running_time_before_init
    assert_equal 0.0, Window.running_time
  end

  def test_active_before_init
    assert_equal false, Window.active?
  end

  def test_screen_modes_type
    # glfwInit の成否によらず配列を返すことだけ確認
    assert_kind_of Array, Window.get_screen_modes
    cur = Window.get_current_modes
    assert_kind_of Array, cur
    assert_equal 3, cur.length
  end

  # ----------------------------------------------------------
  # ウィンドウ生成の失敗（GLFW 初期化失敗・GL コンテキスト生成失敗）
  #   失敗を無視して初期化済み扱いにすると、次の GL 呼び出し
  #   （Image.new など）が未ロードの GL 関数を呼んでプロセスごと落ちる。
  # ----------------------------------------------------------

  def with_native_stubs(stubs)
    originals = stubs.keys.map { |name| [name, DXRubyGL.method(name)] }
    stubs.each { |name, blk| DXRubyGL.define_singleton_method(name, &blk) }
    yield
  ensure
    originals.each { |name, orig| DXRubyGL.define_singleton_method(name, orig) }
    DXRuby::Window.class_variable_set(:@@initialized, false)
  end

  def test_create_raises_when_glfw_init_fails
    calls = []
    with_native_stubs(
      window_init: -> { 0 },
      window_create: ->(*) { calls << :window_create; 1 },
      audio_init: -> { calls << :audio_init; 1 }
    ) do
      e = assert_raises(DXRuby::DXRubyError) { Window.create(320, 240) }
      assert_match(/GLFW/, e.message)
      assert_empty calls, '初期化失敗後はウィンドウ生成・音声初期化に進まない'
      refute Window.class_variable_get(:@@initialized), '失敗時は初期化済みにしない'
    end
  end

  def test_create_raises_when_window_creation_fails
    calls = []
    with_native_stubs(
      window_init: -> { 1 },
      window_create: ->(*) { 0 },
      window_set_caption: ->(*) { calls << :window_set_caption },
      audio_init: -> { calls << :audio_init; 1 }
    ) do
      e = assert_raises(DXRuby::DXRubyError) { Window.create(320, 240) }
      assert_match(/window/i, e.message)
      assert_empty calls, '生成失敗後は設定の反映・音声初期化に進まない'
      refute Window.class_variable_get(:@@initialized)
    end
  end

  def test_gl_object_creation_raises_instead_of_calling_gl_without_context
    calls = []
    with_native_stubs(
      window_init: -> { 1 },
      window_create: ->(*) { 0 },
      audio_init: -> { 1 },
      image_create: ->(*) { calls << :image_create; FFI::Pointer::NULL }
    ) do
      assert_raises(DXRuby::DXRubyError) { Image.new(8, 8) }
      assert_empty calls, 'GL コンテキスト無しで image_create を呼ばない'
      refute Window.class_variable_get(:@@initialized)
    end
  end

  # ----------------------------------------------------------
  # 内部ヘルパー: blend 変換
  # ----------------------------------------------------------

  def test_blend_to_int_symbols
    w = DXRuby::Window
    assert_equal 0, w._blend_to_int(nil)
    assert_equal 0, w._blend_to_int(:alpha)
    assert_equal 1, w._blend_to_int(:none)
    assert_equal 4, w._blend_to_int(:add)
    assert_equal 5, w._blend_to_int(:add2)
    assert_equal 6, w._blend_to_int(:sub)
    assert_equal 7, w._blend_to_int(:sub2)
  end

  def test_blend_to_int_passthrough_and_unknown
    w = DXRuby::Window
    assert_equal 4, w._blend_to_int(4)
    assert_equal 0, w._blend_to_int(:unknown_symbol)
  end

  # ----------------------------------------------------------
  # 内部ヘルパー: NFD フィルタ変換
  # ----------------------------------------------------------

  def test_filter_to_nfd_spec_basic
    w = DXRuby::Window
    assert_equal 'jpg', w._filter_to_nfd_spec([['JPEGファイル(*.jpg)', '*.jpg']])
    assert_equal 'jpg,png', w._filter_to_nfd_spec([['画像', '*.jpg;*.png']])
    assert_equal '', w._filter_to_nfd_spec(nil)
  end

  def test_filter_to_nfd_spec_multiple_groups_merged
    w = DXRuby::Window
    spec = w._filter_to_nfd_spec([['A', '*.jpg'], ['B', '*.png']])
    assert_equal 'jpg,png', spec
  end

  def test_filter_to_nfd_spec_invalid
    w = DXRuby::Window
    assert_raises(TypeError) { w._filter_to_nfd_spec('*.jpg') }
    assert_raises(TypeError) { w._filter_to_nfd_spec([['only-name']]) }
  end
end
