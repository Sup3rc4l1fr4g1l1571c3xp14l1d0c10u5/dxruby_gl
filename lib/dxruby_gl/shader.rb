#--
# shader.rb - DXRuby::Shader (GLSL draw_shader API互換)
#++

module DXRuby
  # Shared strict validation for user shaders (extracted: Window/RenderTarget/
  # Sprite repeated the type + disposed-Core checks verbatim). FFI ABI unchanged.
  def self._check_shader!(shader) # :nodoc:
    raise TypeError, "shader must be a Shader" unless shader.is_a?(Shader)
    raise DXRubyError, "disposed Shader::Core" if shader.core.disposed?
    shader
  end

  # 画像を描くときに使うシェーダです。Window.draw_shader / RenderTarget#draw_shader、
  # draw_ex の <tt>:shader</tt> オプション、Sprite#shader= で使います。
  #
  # オリジナルの DXRuby は HLSL を使いますが、dxruby_gl は GLSL 3.30 の
  # フラグメントシェーダを使います。HLSL で書かれたシェーダは書き直しが必要です。
  #
  #   glsl = <<~GLSL
  #     in vec2 vTexCoord;            // 描画元のテクスチャ座標
  #     in vec4 vColor;               // 頂点の色（draw_ex の :color と :alpha）
  #     out vec4 FragColor;
  #     uniform sampler2D tex0;       // 描画元の画像（自動的に設定されます）
  #     uniform float level;          // 自分で宣言したパラメータ
  #
  #     void main() {
  #       vec4 c = texture(tex0, vTexCoord) * vColor;
  #       FragColor = vec4(c.rgb * level, c.a);
  #     }
  #   GLSL
  #
  #   core   = Shader::Core.new(glsl, level: :float)
  #   shader = Shader.new(core)
  #   shader.level = 0.5                      # パラメータごとにメソッドが作られます
  #
  #   Window.loop do
  #     Window.draw_shader(0, 0, image, shader)
  #   end
  #
  # シェーダのプログラム本体は Shader::Core が持ち、Shader はそのパラメータの値を
  # 持ちます。1 つの Core から値の違う Shader をいくつも作れます。
  #
  # パラメータの値は、描画メソッドを呼んだ時点のものが使われます。呼んだ後で値を
  # 変えても、すでに予約した描画には影響しません。
  #
  # オリジナルの technique（複数のパスの切り替え）には対応していません。名前は
  # 互換のために保持するだけで、描画は常に 1 つのプログラムで行います。
  #
  # シェーダの書き方とパラメータの詳しい説明は {doc/Shader.md}[rdoc-ref:doc/Shader.md] と
  # {doc/Shader_3A_3ACore.md}[rdoc-ref:doc/Shader_3A_3ACore.md]、実装上の制約は
  # {doc/limitation.md}[rdoc-ref:doc/limitation.md] の「8.2 Shader の制約」を参照してください。
  class Shader
    # この Shader が使っている Shader::Core
    attr_reader :core

    # シェーダのプログラム本体です。GLSL のソースをコンパイルして保持します。
    #
    # GLSL のソースには次の宣言が必要です（欠けているとエラーになります）。
    #
    #   in vec2 vTexCoord;        // 描画元のテクスチャ座標
    #   in vec4 vColor;           // 頂点の色
    #   out vec4 FragColor;       // 出力する色
    #   uniform sampler2D tex0;   // 描画元の画像
    #
    # バージョン指定の行が無ければ、先頭に <tt>#version 330 core</tt> が自動的に付きます。
    # 頂点シェーダは共通のものが使われ、変更できません。
    #
    # +dup+ / +clone+ は同じプログラムを共有します。
    class Core
      # :stopdoc:
      include NativeLifetime::SharedCopy
      # :startdoc:

      PARAM_TYPE_TO_INT = { # :nodoc:
        :int => 0, :float => 1, :texture => 2,
        "int" => 0, "float" => 1, "texture" => 2,
      }.freeze
      PARAM_TYPE_TO_SYM = [:int, :float, :texture].freeze # :nodoc:

      WRAP_TO_INT = { # :nodoc:
        :clamp => 0, :repeat => 1, :border => 2,
        "clamp" => 0, "repeat" => 1, "border" => 2,
        0 => 0, 1 => 1, 2 => 2,
      }.freeze
      FILTER_TO_INT = { # :nodoc:
        :nearest => 0, :linear => 1,
        "nearest" => 0, "linear" => 1,
        0 => 0, 1 => 1,
      }.freeze

      attr_reader :ptr, :param_types, :sampler_opts # :nodoc:

      # GLSL のフラグメントシェーダをコンパイルします。
      #
      #   core = Shader::Core.new(glsl, { level: :float, mask: :texture }, { wrap: :repeat })
      #
      # glsl :: GLSL のソース
      # option::
      #   シェーダに渡すパラメータの宣言。<tt>{ 名前 => 型 }</tt> の Hash で、
      #   型は <tt>:int</tt>, <tt>:float</tt>, <tt>:texture</tt> のいずれか。
      #   GLSL 側に同じ名前の uniform を宣言しておきます。最大 8 個
      # sampler_opts::
      #   テクスチャの読み取り方（dxruby_gl の拡張）。
      #   <tt>:wrap_u</tt>, <tt>:wrap_v</tt>（または両方まとめて <tt>:wrap</tt>）に
      #   <tt>:clamp</tt>（既定）, <tt>:repeat</tt>, <tt>:border</tt>、
      #   <tt>:filter</tt> に <tt>:linear</tt>（既定）, <tt>:nearest</tt>
      #
      # 型と値の対応:
      #
      # <tt>:int</tt> :: 整数、または整数の配列（16 要素まで）
      # <tt>:float</tt> :: 数値、数値の配列（16 要素まで）、Matrix（mat4）、Vector（vec4）
      # <tt>:texture</tt> :: Image または RenderTarget（sampler2D）
      #
      # コンパイルに失敗した場合は、エラーの内容を含む DXRubyError を送出します。
      def initialize(glsl, option = {}, sampler_opts = {})
        raise TypeError, "glsl must be a String" unless glsl.is_a?(String)
        option = {} if option.nil?
        raise TypeError, "option must be a Hash" unless option.is_a?(Hash)
        sampler_opts = {} if sampler_opts.nil?
        raise TypeError, "sampler_opts must be a Hash" unless sampler_opts.is_a?(Hash)

        # Normalize param declarations (preserve insertion order).
        @param_types = {}
        option.each do |k, v|
          name = k.is_a?(Symbol) ? k.to_s : k.to_s
          if name.empty?
            raise DXRuby::DXRubyError, "Invalid shader param name"
          end
          type_int = PARAM_TYPE_TO_INT[v]
          if type_int.nil?
            raise DXRuby::DXRubyError, "Unknown shader param type #{v.inspect} for '#{name}' (expected :int/:float/:texture)"
          end
          if @param_types.key?(name)
            raise DXRuby::DXRubyError, "Duplicate shader param name '#{name}'"
          end
          @param_types[name] = PARAM_TYPE_TO_SYM[type_int]
        end

        # Normalize sampler options.
        wrap_u = sampler_opts[:wrap_u] || sampler_opts["wrap_u"] ||
                 sampler_opts[:wrap_s] || sampler_opts["wrap_s"] ||
                 sampler_opts[:wrap] || sampler_opts["wrap"]
        wrap_v = sampler_opts[:wrap_v] || sampler_opts["wrap_v"] ||
                 sampler_opts[:wrap_t] || sampler_opts["wrap_t"] ||
                 sampler_opts[:wrap] || sampler_opts["wrap"]
        filter = sampler_opts[:filter] || sampler_opts["filter"] ||
                 sampler_opts[:min_filter] || sampler_opts["min_filter"] ||
                 sampler_opts[:mag_filter] || sampler_opts["mag_filter"]
        wrap_s = wrap_u.nil? ? 0 : WRAP_TO_INT[wrap_u]
        wrap_t = wrap_v.nil? ? 0 : WRAP_TO_INT[wrap_v]
        filt = filter.nil? ? 1 : FILTER_TO_INT[filter]
        if wrap_s.nil?
          raise DXRuby::DXRubyError, "Invalid wrap_u value #{wrap_u.inspect} (expected :clamp/:repeat/:border)"
        end
        if wrap_t.nil?
          raise DXRuby::DXRubyError, "Invalid wrap_v value #{wrap_v.inspect} (expected :clamp/:repeat/:border)"
        end
        if filt.nil?
          raise DXRuby::DXRubyError, "Invalid filter value #{filter.inspect} (expected :linear/:nearest)"
        end
        @sampler_opts = { :wrap_u => wrap_s, :wrap_v => wrap_t, :filter => filt }

        # GL context is required for compilation.
        Window._ensure_initialized

        names = @param_types.keys
        types = names.map { |n| PARAM_TYPE_TO_INT[@param_types[n]] }
        name_ptrs = FFI::MemoryPointer.new(:pointer, names.length)
        name_bufs = names.map { |n| FFI::MemoryPointer.from_string(n) }
        name_bufs.each_with_index do |b, i|
          name_ptrs.put_pointer(i * FFI::Pointer.size, b)
        end
        type_buf = FFI::MemoryPointer.new(:int, types.length)
        types.each_with_index do |t, i|
          type_buf.put_int32(i * 4, t)
        end
        log_buf = FFI::MemoryPointer.new(:char, 4096)
        src = DXRuby._to_utf8(glsl)
        ptr = DXRubyGL.shader_core_create(src, name_ptrs, type_buf, names.length, log_buf, 4096)
        if ptr.nil? || ptr.null?
          msg = log_buf.get_string(0)
          msg = msg.force_encoding(Encoding::UTF_8)
          raise DXRuby::DXRubyError, "Shader compile error - #{msg}"
        end
        @ptr = ptr
        NativeLifetime.track(self, :shader_core_free)
        DXRubyGL.shader_core_set_sampler(@ptr, wrap_s, wrap_t, filt)
        self
      end

      def _check_disposed! # :nodoc:
        if DXRubyGL.shader_core_is_disposed(@ptr) != 0
          raise DXRuby::DXRubyError, "disposed Shader::Core"
        end
      end
      private :_check_disposed!

      # プログラムを破棄します。以後この Core を使う描画は DXRubyError になります。
      def dispose
        _check_disposed!
        Window._check_gl_thread! # deletes the GL program
        DXRubyGL.shader_core_dispose(@ptr)
        self
      end

      # 破棄済みなら +true+ を返します。
      def disposed?
        DXRubyGL.shader_core_is_disposed(@ptr) != 0
      end

      # The native uniform cache keeps the last texture pointer per param
      # across draws: keep its owner alive (GC release, NativeLifetime).
      def _retain_texture(name, tex) # :nodoc:
        (@_applied_textures ||= {})[name] = tex
      end

      # 宣言されているパラメータを <tt>{ 名前（Symbol）=> 型 }</tt> の Hash で返します。
      # 互換のため <tt>:technique => :technique</tt> も含みます。
      def param
        _check_disposed!
        h = {}
        @param_types.each do |name, sym|
          h[name.to_sym] = sym
        end
        h[:technique] = :technique
        h
      end
    end

    # Shader::Core から Shader を作ります。Core に宣言したパラメータごとに、
    # 値を読み書きするメソッド（+名前+ と <tt>名前=</tt>）がこのオブジェクトに作られます。
    #
    # core :: Shader::Core
    # technique_name :: 互換のための引数です（保持するだけで、描画には使いません）
    def initialize(core, technique_name = nil)
      raise TypeError, "core must be a Shader::Core" unless core.is_a?(Core)
      if core.disposed?
        raise DXRuby::DXRubyError, "disposed Shader::Core"
      end
      unless technique_name.nil? || technique_name.is_a?(String) || technique_name.is_a?(Symbol)
        raise TypeError, "technique_name must be a String"
      end
      @core = core
      @technique = technique_name
      @params = {}

      # Dynamic setter/getter per declared param (except :technique,
      # which uses the real technique/technique= methods below).
      core.param_types.each_key do |name|
        next if name == "technique"
        pname = name.dup.freeze
        define_singleton_method(pname) do
          @params[pname]
        end
        define_singleton_method("#{pname}=") do |val|
          @params[pname] = val
        end
      end
      self
    end

    # Texture param values (Image/RenderTarget) referenced natively by a
    # queued shader draw (NativeLifetime.shader_refs).
    def _texture_values # :nodoc:
      @core.param_types.filter_map do |name, type|
        next unless type == :texture
        val = @params[name]
        val if val.is_a?(Image) || val.is_a?(RenderTarget)
      end
    end

    # Shader.new または technique= で指定した technique 名を返します。
    def technique
      @technique
    end

    # technique 名を設定します（互換のために保持するだけで、描画には使いません）。
    # 文字列以外は TypeError になります。
    def technique=(name)
      raise TypeError, "technique name must be a String" unless name.is_a?(String)
      @technique = name
    end

    # Push current @params values to the native uniform cache.
    # Called automatically by draw_shader.
    def _apply_to_native # :nodoc:
      raise DXRuby::DXRubyError, "disposed Shader::Core" if @core.disposed?
      @core.param_types.each do |name, type|
        next unless @params.key?(name)
        val = @params[name]
        next if val.nil?
        case type
        when :int
          ints = val.is_a?(Array) ? val : [val]
          unless ints.all? { |e| e.is_a?(Numeric) }
            raise TypeError, "shader param '#{name}' must be an Integer or Array of Integer"
          end
          ints = ints.map(&:to_i)
          if ints.empty? || ints.length > 16
            raise DXRuby::DXRubyError, "shader param '#{name}' array size out of range (1..16)"
          end
          buf = FFI::MemoryPointer.new(:int, ints.length)
          buf.put_array_of_int(0, ints)
          unless DXRubyGL.shader_set_int(@core.ptr, name, buf, ints.length) != 0
            raise DXRuby::DXRubyError, "failed to set shader param '#{name}'"
          end
        when :float
          if val.is_a?(Matrix)
            ary = val.to_a.map(&:to_f)
            unless ary.length == 16
              raise DXRuby::DXRubyError, "shader param '#{name}' Matrix must have 16 elements"
            end
            buf = FFI::MemoryPointer.new(:float, 16)
            buf.put_array_of_float(0, ary)
            unless DXRubyGL.shader_set_matrix(@core.ptr, name, buf) != 0
              raise DXRuby::DXRubyError, "failed to set shader param '#{name}'"
            end
          elsif val.is_a?(Vector)
            ary = val.to_a.map(&:to_f)
            unless ary.length == 4
              raise DXRuby::DXRubyError, "shader param '#{name}' Vector must have 4 elements"
            end
            buf = FFI::MemoryPointer.new(:float, 4)
            buf.put_array_of_float(0, ary)
            unless DXRubyGL.shader_set_vector(@core.ptr, name, buf) != 0
              raise DXRuby::DXRubyError, "failed to set shader param '#{name}'"
            end
          else
            floats = val.is_a?(Array) ? val : [val]
            unless floats.all? { |e| e.is_a?(Numeric) }
              raise TypeError, "shader param '#{name}' must be Numeric, Array, Matrix or Vector"
            end
            floats = floats.map(&:to_f)
            if floats.empty? || floats.length > 16
              raise DXRuby::DXRubyError, "shader param '#{name}' array size out of range (1..16)"
            end
            buf = FFI::MemoryPointer.new(:float, floats.length)
            buf.put_array_of_float(0, floats)
            unless DXRubyGL.shader_set_float(@core.ptr, name, buf, floats.length) != 0
              raise DXRuby::DXRubyError, "failed to set shader param '#{name}'"
            end
          end
        when :texture
          if val.is_a?(Image)
            if val.disposed?
              raise DXRuby::DXRubyError, "disposed Image"
            end
            unless DXRubyGL.shader_set_texture_image(@core.ptr, name, val.ptr) != 0
              raise DXRuby::DXRubyError, "failed to set shader param '#{name}'"
            end
            @core._retain_texture(name, val)
          elsif val.is_a?(RenderTarget)
            if val.disposed?
              raise DXRuby::DXRubyError, "disposed RenderTarget"
            end
            unless DXRubyGL.shader_set_texture_rt(@core.ptr, name, val.ptr) != 0
              raise DXRuby::DXRubyError, "failed to set shader param '#{name}'"
            end
            @core._retain_texture(name, val)
          else
            raise DXRuby::DXRubyError, "Argument error(texture) - shader param '#{name}'"
          end
        end
      end
      nil
    end
  end
end
