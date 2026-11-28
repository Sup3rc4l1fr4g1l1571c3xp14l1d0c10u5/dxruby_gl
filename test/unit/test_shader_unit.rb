# test/unit/test_shader_unit.rb - Shader API 単体テスト（ウィンドウ不要）
#
# 実行方法:
#   ruby -Ilib test/unit/test_shader_unit.rb
#
# 方針: ウィンドウ生成を伴わない操作のみテストする。
#   - API 形状（Shader／Shader::Core／draw_shader系／draw_ex／Sprite#shader
#     のメソッド・別名の存在。doc/Shader.md、doc/Shader_3A_3ACore.md、
#     doc/Sprite.md、doc/Window.md、doc/RenderTarget.md 対応）
#   - GL 初期化より前に送出される引数検証
#     （不正な型・不明なパラメータ型・空名・重複名・不正なサンプラー値）
#   - 純 Ruby 定数（パラメータ型・ラップ・フィルタの数値対応表）
# GL が必要な生成・描画・ピクセル検証は
# test/interactive/test_shader_interactive.rb（対話テスト、--auto で自動実行可）で行う。
# 詳細は doc/limitation.md §8.1／§8.2 を参照。
#
# 注意: DXRubyGL の FFI バインディングをロードするため、
# ext/dxruby_gl/dxruby_gl.dll のビルドが必要。未ビルド時は全テストをスキップする。

require 'minitest/autorun'

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', '..', 'lib'))

begin
  require 'dxruby'
  DXRUBY_SHADER_LOADED = true
rescue LoadError
  DXRUBY_SHADER_LOADED = false
end

class TestShaderUnit < Minitest::Test
  def setup
    skip 'dxruby_gl ライブラリがビルドされていません (rake compile)' unless DXRUBY_SHADER_LOADED
    # このファイルではウィンドウを生成しないことが前提
    refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
  end

  def teardown
    if DXRUBY_SHADER_LOADED
      refute DXRuby::Window.class_variable_get(:@@initialized), 'window must not be created in unit tests'
    end
  end

  # ----------------------------------------------------------
  # クラス・モジュールの存在
  # ----------------------------------------------------------

  def test_classes_defined
    assert defined?(DXRuby::Shader), 'DXRuby::Shader が定義されていること'
    assert defined?(DXRuby::Shader::Core), 'DXRuby::Shader::Core が定義されていること'
    assert defined?(::Shader), 'トップレベル Shader が公開されていること'
    assert_same DXRuby::Shader, ::Shader
  end

  # ----------------------------------------------------------
  # インスタンスメソッドの存在（GL 初期化なしで確認できる範囲）
  # ----------------------------------------------------------

  def test_core_methods_exist
    %i[
      dispose disposed? param
    ].each do |m|
      assert_respond_to DXRuby::Shader::Core.allocate, m, "Shader::Core##{m} が定義されていること"
    end
  end

  def test_shader_methods_exist
    %i[
      core technique technique=
    ].each do |m|
      assert_respond_to DXRuby::Shader.allocate, m, "Shader##{m} が定義されていること"
    end
  end

  def test_draw_entry_points_exist
    %i[draw_shader drawShader draw_ex drawEx].each do |m|
      assert_respond_to DXRuby::Window, m, "Window.#{m} が定義されていること"
    end
    %i[
      draw_shader drawShader draw_ex drawEx
    ].each do |m|
      assert_respond_to DXRuby::RenderTarget.allocate, m, "RenderTarget##{m} が定義されていること"
    end
    %i[shader shader= param_hash draw].each do |m|
      assert_respond_to DXRuby::Sprite.allocate, m, "Sprite##{m} が定義されていること"
    end
  end

  # ----------------------------------------------------------
  # 純 Ruby 定数（パラメータ型・ラップ・フィルタの数値対応表）
  # ----------------------------------------------------------

  def test_param_type_mapping
    m = DXRuby::Shader::Core::PARAM_TYPE_TO_INT
    assert_equal 0, m[:int]
    assert_equal 1, m[:float]
    assert_equal 2, m[:texture]
    assert_equal 0, m['int']
    assert_equal 1, m['float']
    assert_equal 2, m['texture']
    assert_equal [:int, :float, :texture], DXRuby::Shader::Core::PARAM_TYPE_TO_SYM
  end

  def test_wrap_mapping
    m = DXRuby::Shader::Core::WRAP_TO_INT
    assert_equal 0, m[:clamp]
    assert_equal 1, m[:repeat]
    assert_equal 2, m[:border]
    assert_equal 1, m['repeat']
    assert_equal 2, m[2]
  end

  def test_filter_mapping
    m = DXRuby::Shader::Core::FILTER_TO_INT
    assert_equal 0, m[:nearest]
    assert_equal 1, m[:linear]
    assert_equal 1, m['linear']
    assert_equal 0, m[0]
  end

  # ----------------------------------------------------------
  # Core.new の引数検証（GL 初期化前に送出されるもの）
  # ----------------------------------------------------------

  def test_core_new_rejects_non_string_source
    assert_raises(TypeError) { DXRuby::Shader::Core.new(123) }
    assert_raises(TypeError) { DXRuby::Shader::Core.new(nil) }
  end

  def test_core_new_rejects_non_hash_option
    assert_raises(TypeError) { DXRuby::Shader::Core.new('src', 123) }
    assert_raises(TypeError) { DXRuby::Shader::Core.new('src', {}, 123) }
  end

  def test_core_new_rejects_unknown_param_type
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', { :x => :bool })
    end
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', { :x => 'double' })
    end
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', { :x => nil })
    end
  end

  def test_core_new_rejects_empty_param_name
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', { '' => :float })
    end
  end

  def test_core_new_rejects_duplicate_param_name
    # Symbol と String は正規化後に同一名となる
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', { 'a' => :float, :a => :float })
    end
  end

  def test_core_new_rejects_invalid_sampler_opts
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', {}, { :wrap_u => :nope })
    end
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', {}, { :wrap_v => :nope })
    end
    assert_raises(DXRuby::DXRubyError) do
      DXRuby::Shader::Core.new('src', {}, { :filter => :nope })
    end
  end

  # ----------------------------------------------------------
  # Shader.new の引数検証（GL 初期化なしで送出されるもの）
  # ----------------------------------------------------------

  def test_shader_new_requires_core
    assert_raises(ArgumentError) { DXRuby::Shader.new }
    assert_raises(TypeError) { DXRuby::Shader.new('not-a-core') }
    assert_raises(TypeError) { DXRuby::Shader.new(nil) }
  end

  def test_technique_writer_rejects_non_string_without_core
    # technique= は Core に触れないため GL 不要
    s = DXRuby::Shader.allocate
    assert_raises(TypeError) { s.technique = 123 }
    assert_raises(TypeError) { s.technique = :sym }
    s.technique = 'Normal'
    assert_equal 'Normal', s.technique
  end
end
