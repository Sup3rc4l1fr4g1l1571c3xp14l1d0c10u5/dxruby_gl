#--
# sound_effect.rb - DXRuby::SoundEffect (SoundEffect API互換)
#++

module DXRuby
  # 波形を計算して作る効果音です。音声ファイルを用意しなくても、周波数と音量の
  # 変化をブロックで指定して音を作れます。
  #
  #   # 0.5 秒かけて高さが下がっていく矩形波
  #   f = 1200
  #   se = SoundEffect.new(500, WAVE_RECT) do
  #     f -= 1
  #     [f, 80]              # [周波数(Hz), 音量(0〜255)]
  #   end
  #   se.play
  #
  # ブロックは 1 秒あたり +resolution+ 回（既定 1000 回）呼ばれ、その時点の
  # <tt>[周波数, 音量]</tt> または <tt>[周波数, 音量, デューティー比]</tt> を返します。
  # 周波数は 20〜22050、音量は 0〜255、デューティー比は 0.0〜1.0（既定 0.5。
  # 矩形波の山の割合）の範囲に丸められます。音は 44100Hz・16 ビット・モノラルです。
  #
  # add で別の波形を重ねられます。1 つの SoundEffect が同時に鳴らせる音は 1 つで、
  # play はいつも先頭から鳴らし直します。重ねて鳴らすにはオブジェクトを分けてください。
  #
  # SoundEffect は参照がなくなっても自動では解放されません。不要になったら
  # dispose してください。
  #
  # オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] の
  # 「7. SoundEffect」を参照してください。
  class SoundEffect
    # サンプリング周波数（Hz）
    SAMPLE_RATE = 44100

    attr_reader :ptr # :nodoc:

    # :call-seq:
    #   SoundEffect.new(time, wave_type = WAVE_RECT, resolution = 1000) { [frequency, volume] } -> SoundEffect
    #   SoundEffect.new(time, wave_type = WAVE_RECT, resolution = 1000) { [frequency, volume, duty] } -> SoundEffect
    #   SoundEffect.new(filename) -> SoundEffect
    #
    # 効果音を作ります。
    #
    # time :: 音の長さ（ミリ秒。1 以上の整数）
    # wave_type::
    #   波形。WAVE_RECT（矩形波）, WAVE_SIN（サイン波）, WAVE_SAW（ノコギリ波）,
    #   WAVE_TRI（三角波）
    # resolution :: ブロックを 1 秒あたり何回呼ぶか（1〜44100）
    # filename::
    #   音声ファイルのパス。ファイルの内容を効果音として読み込みます
    #   （dxruby_gl の拡張）
    #
    # ブロックには作成中の SoundEffect が渡されます。ブロックが無い場合は
    # LocalJumpError、配列以外を返した場合は TypeError、+time+ や +resolution+ が
    # 1 未満の場合と読み込みの失敗は DXRubyError になります。
    def initialize(*args, &block)
      DXRubyGL.audio_init
      @ptr = DXRubyGL.soundeffect_new
      raise DXRubyError, "Failed to create SoundEffect" if @ptr.nil? || @ptr.null?
      if args.length == 1 && args[0].is_a?(String)
        # Load from file (dxruby_gl extension)
        ok = DXRubyGL.soundeffect_load(@ptr, DXRuby._to_utf8(args[0]))
        unless ok != 0
          raise DXRubyError, "Load error - LoadObjectFromFile"
        end
        @gen_time = nil
      elsif args.length >= 1 && args.length <= 3 && args[0].is_a?(Numeric)
        time = args[0]
        wave_type = args.length >= 2 ? args[1] : DXRubyGL::WAVE_RECT
        resolution = args.length >= 3 ? args[2] : 1000
        raise TypeError, "time must be an Integer" unless time.is_a?(Integer)
        raise TypeError, "wave_type must be an Integer" unless wave_type.is_a?(Integer)
        raise TypeError, "resolution must be an Integer" unless resolution.is_a?(Integer)
        raise DXRubyError, "invalid time" if time < 1
        raise DXRubyError, "invalid resolution" if resolution < 1
        resolution = 44100 if resolution > 44100
        raise LocalJumpError, "no block given" if block.nil?
        n_samples = SAMPLE_RATE * time / 1000
        steps = _collect_steps(n_samples, resolution, 'initialize', &block)
        mem = _steps_to_memory(steps)
        ok = DXRubyGL.soundeffect_generate(@ptr, time, wave_type.to_i, resolution, mem, steps.length / 3)
        unless ok != 0
          raise DXRubyError, "Failure to create the SoundBuffer - CreateSoundBuffer"
        end
        @gen_time = time
      else
        raise ArgumentError, "wrong number of arguments (given #{args.length}, expected 1..3)"
      end
    end

    def _check_disposed! # :nodoc:
      if DXRubyGL.soundeffect_is_disposed(@ptr) != 0
        raise DXRubyError, "disposed SoundEffect"
      end
    end
    private :_check_disposed!

    # Collects block [frequency, volume, duty?] steps on the original schedule
    # (first call at sample 0, then every 44100/resolution samples).
    def _collect_steps(n_samples, resolution, where, &block) # :nodoc:
      step = SAMPLE_RATE / resolution
      step = 1 if step < 1
      steps = []
      i = 0
      while i < n_samples
        if (i % step).zero?
          ret = block.call(self)
          unless ret.is_a?(Array)
            raise TypeError, "invalid value - SoundEffect_#{where}"
          end
          f = _to_double(ret[0])
          vol = _to_double(ret[1])
          duty = (ret.length > 2 && !ret[2].nil?) ? _to_double(ret[2]) : 0.5
          f = [[20.0, f].max, SAMPLE_RATE / 2.0].min
          vol = [[0.0, vol].max, 255.0].min
          duty = [[0.0, duty].max, 1.0].min
          steps.concat([f, vol, duty])
        end
        i += 1
      end
      steps
    end
    private :_collect_steps

    def _to_double(v) # :nodoc:
      raise TypeError, "invalid value" if v.nil?
      raise TypeError, "invalid value" unless v.respond_to?(:to_f)
      v.to_f
    end
    private :_to_double

    def _steps_to_memory(steps) # :nodoc:
      mem = FFI::MemoryPointer.new(:double, steps.length)
      mem.put_array_of_double(0, steps)
      mem
    end
    private :_steps_to_memory

    # 先頭から再生します。再生中に呼ぶと鳴らし直します。+loop+ を真にすると
    # stop するまで繰り返します。+self+ を返します。
    def play(loop = false)
      _check_disposed!
      DXRubyGL.soundeffect_play(@ptr, loop ? 1 : 0)
      self
    end

    # 再生を止めます。+self+ を返します。
    def stop
      _check_disposed!
      DXRubyGL.soundeffect_stop(@ptr)
      self
    end

    # 音を WAV ファイルに保存します。保存できなければ DXRubyError を送出します。
    # +self+ を返します。
    def save(path)
      _check_disposed!
      raise TypeError, "path must be a String" unless path.is_a?(String)
      ok = DXRubyGL.soundeffect_save(@ptr, DXRuby._to_utf8(path))
      unless ok != 0
        raise DXRubyError, "Write failure - save"
      end
      self
    end

    # 音の波形を、-1.0〜1.0 の Float を並べた配列で返します。
    def to_a
      _check_disposed!
      n = DXRubyGL.soundeffect_get_sample_count(@ptr)
      return [] if n <= 0
      mem = FFI::MemoryPointer.new(:double, n)
      got = DXRubyGL.soundeffect_get_samples(@ptr, mem, n)
      mem.get_array_of_double(0, got)
    end

    # 再生の音量を 0.0〜1.0 で設定します（dxruby_gl の拡張）。
    def volume=(val)
      _check_disposed!
      DXRubyGL.soundeffect_set_volume(@ptr, val.to_f)
    end

    # 再生の音量を返します。既定は 1.0 です（dxruby_gl の拡張）。
    def volume
      _check_disposed!
      DXRubyGL.soundeffect_get_volume(@ptr)
    end

    # 再生中なら +true+ を返します（dxruby_gl の拡張）。
    def playing?
      return false if disposed?
      DXRubyGL.soundeffect_is_playing(@ptr) != 0
    end

    # 左右の定位を -1.0（左）〜1.0（右）で設定します（dxruby_gl の拡張）。
    def pan=(val)
      _check_disposed!
      DXRubyGL.soundeffect_set_pan(@ptr, val.to_f)
    end

    # 左右の定位を返します。既定は 0.0（中央）です（dxruby_gl の拡張）。
    def pan
      _check_disposed!
      DXRubyGL.soundeffect_get_pan(@ptr)
    end

    # 再生の速さを周波数で設定します。48000 が等速で、それより大きいと速く高く、
    # 小さいと遅く低くなります。0 以下で等速に戻ります（dxruby_gl の拡張）。
    def frequency=(val)
      _check_disposed!
      DXRubyGL.soundeffect_set_frequency(@ptr, val.to_f)
    end

    # frequency= で設定した値を返します。既定は 0.0（等速）です（dxruby_gl の拡張）。
    def frequency
      _check_disposed!
      DXRubyGL.soundeffect_get_frequency(@ptr)
    end

    # 音を止めて破棄します。以後この SoundEffect を使うと DXRubyError になります。
    def dispose
      if DXRubyGL.soundeffect_is_disposed(@ptr) != 0
        raise DXRubyError, "disposed SoundEffect"
      end
      DXRubyGL.soundeffect_dispose(@ptr)
      self
    end

    # 破棄済みなら +true+ を返します。
    def disposed?
      DXRubyGL.soundeffect_is_disposed(@ptr) != 0
    end

    # :call-seq:
    #   add(wave_type = WAVE_RECT, resolution = 1000) { [frequency, volume] } -> self
    #   add(wave_type = WAVE_RECT, resolution = 1000) { [frequency, volume, duty] } -> self
    #
    # 今の音に、別の波形を重ねます（加算合成）。ブロックの書き方は SoundEffect.new と
    # 同じです。和音や、複数の音色を混ぜた音を作るときに使います。
    def add(wave_type = DXRubyGL::WAVE_RECT, resolution = 1000, &block)
      _check_disposed!
      raise TypeError, "wave_type must be an Integer" unless wave_type.is_a?(Integer)
      raise TypeError, "resolution must be an Integer" unless resolution.is_a?(Integer)
      raise DXRubyError, "invalid resolution" if resolution < 1
      resolution = 44100 if resolution > 44100
      raise LocalJumpError, "no block given" if block.nil?
      n_samples = DXRubyGL.soundeffect_get_sample_count(@ptr)
      if n_samples <= 0
        raise DXRubyError, "Failure to lock the SoundBuffer - Lock"
      end
      steps = _collect_steps(n_samples, resolution, 'add', &block)
      mem = _steps_to_memory(steps)
      ok = DXRubyGL.soundeffect_mix(@ptr, wave_type.to_i, resolution, mem, steps.length / 3)
      unless ok != 0
        raise DXRubyError, "Failure to lock the SoundBuffer - Lock"
      end
      self
    end
  end
end
