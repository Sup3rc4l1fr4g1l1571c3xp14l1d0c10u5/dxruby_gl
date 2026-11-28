#--
# sound.rb - DXRuby::Sound (Sound API互換)
#++

module DXRuby
  # 音声ファイルを再生するクラスです。BGM や長めの効果音に使います。
  #
  #   bgm = Sound.new("bgm.mid")
  #   bgm.play
  #
  #   se = Sound.new("hit.wav")
  #   se.set_volume(200)
  #   se.play if Input.key_push?(K_Z)
  #
  # 再生できる形式は wav / ogg / mp3 / flac と MIDI（.mid / .midi）です。
  #
  # MIDI は同梱の SoundFont を使ってソフトウェアで合成します。Windows 標準の
  # MIDI 音源とは音色が異なります。SoundFont は Sound.soundfont_path= で差し替えられます。
  #
  # play は呼ぶたびに新しく再生を始めるので、同じ Sound を重ねて鳴らせます。
  # stop はそれらをすべて止めます。
  #
  # Sound は参照がなくなっても自動では解放されません（再生中の音が途中で
  # 止まらないようにするためです）。不要になったら dispose してください。
  #
  # オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] の
  # 「6. Sound」を参照してください。
  class Sound
    attr_reader :ptr # :nodoc:

    # 同梱している SoundFont（GeneralUser GS）のパス
    BUNDLED_SOUNDFONT = File.expand_path('GeneralUser-GS.sf2', __dir__)
    @@soundfont_path = nil

    # MIDI の合成に使う SoundFont のパスを返します。変更していなければ同梱のものです。
    def self.soundfont_path
      @@soundfont_path || BUNDLED_SOUNDFONT
    end

    # MIDI の合成に使う SoundFont（.sf2）を差し替えます。+nil+ で同梱のものに戻します。
    # これ以降に読み込む Sound から有効です（dxruby_gl の拡張）。
    def self.soundfont_path=(path)
      @@soundfont_path = path
      path
    end

    # Internal: point native MIDI synthesis at the active SoundFont bank.
    # Best-effort (a missing bank only fails later MIDI loads, never WAV).
    def self._ensure_soundfont! # :nodoc:
      DXRubyGL.sound_set_soundfont(DXRuby._to_utf8(soundfont_path))
    rescue StandardError
      0
    end

    # 音声ファイルを読み込みます。ファイルが無い、形式が読めない、音声出力を
    # 初期化できない場合は DXRubyError を送出します。
    def initialize(filename)
      raise TypeError, "filename must be a String" unless filename.is_a?(String)
      DXRubyGL.audio_init
      Sound._ensure_soundfont!
      @ptr = DXRubyGL.sound_new
      raise DXRubyError, "Failed to create Sound" if @ptr.nil? || @ptr.null?
      ok = DXRubyGL.sound_load(@ptr, DXRuby._to_utf8(filename))
      unless ok != 0
        raise DXRubyError, "Load error - LoadObjectFromFile"
      end
    end

    # 音声ファイルの内容（バイト列）を入れた文字列から Sound を作ります。
    #
    # str :: 音声データ
    # type :: TYPE_WAV（wav などの音声データ）または TYPE_MIDI
    #
    # 読み込めない場合は DXRubyError を送出します。
    def self.load_from_memory(str, type)
      raise TypeError, "string must be a String" unless str.is_a?(String)
      raise TypeError, "type must be an Integer" unless type.is_a?(Integer)
      unless type == DXRubyGL::TYPE_MIDI || type == DXRubyGL::TYPE_WAV
        raise ArgumentError, "type must be TYPE_MIDI or TYPE_WAV"
      end
      DXRubyGL.audio_init
      Sound._ensure_soundfont!
      obj = allocate
      obj.instance_variable_set(:@ptr, DXRubyGL.sound_new)
      raise DXRubyError, "Failed to create Sound" if obj.ptr.nil? || obj.ptr.null?
      bin = str.dup.force_encoding(Encoding::ASCII_8BIT)
      mem = FFI::MemoryPointer.new(:char, bin.bytesize)
      mem.put_bytes(0, bin)
      ok = DXRubyGL.sound_load_memory(obj.ptr, mem, bin.bytesize, type.to_i)
      unless ok != 0
        raise DXRubyError, "Load error - LoadObjectFromFile"
      end
      obj
    end

    class << self
      alias loadFromMemory load_from_memory
    end

    def _check_disposed! # :nodoc:
      if DXRubyGL.sound_is_disposed(@ptr) != 0
        raise DXRubyError, "disposed Sound"
      end
    end
    private :_check_disposed!

    # 音を止めて破棄します。以後この Sound を使うと DXRubyError になります。
    def dispose
      _check_disposed!
      DXRubyGL.sound_dispose(@ptr)
      self
    end

    # 破棄済みなら +true+ を返します。
    def disposed?
      DXRubyGL.sound_is_disposed(@ptr) != 0
    end

    # 再生を始めます。再生中に呼ぶと、鳴っている音はそのままで、もう 1 つ重ねて
    # 再生します。+self+ を返します。
    def play
      _check_disposed!
      DXRubyGL.sound_play(@ptr)
      self
    end

    # この Sound が鳴らしている音をすべて止めます。+self+ を返します。
    def stop
      _check_disposed!
      DXRubyGL.sound_stop(@ptr)
      self
    end

    # 音量を設定します。
    #
    # volume :: 0（無音）〜255（最大）。既定は 230
    # time::
    #   0 より大きい値を指定すると、そのミリ秒をかけて今の音量から変化させます
    #   （フェードイン・フェードアウト）
    #
    # +self+ を返します。
    def set_volume(volume, time = 0)
      _check_disposed!
      raise TypeError, "volume must be an Integer" unless volume.is_a?(Integer)
      raise TypeError, "time must be an Integer" unless time.is_a?(Integer)
      v = volume.to_i
      v = 0 if v < 0
      v = 255 if v > 255
      t = time.to_i
      t = 0 if t < 0
      DXRubyGL.sound_set_volume(@ptr, v, t)
      self
    end
    alias setVolume set_volume

    # 左右の定位を返します。
    def pan
      _check_disposed!
      DXRubyGL.sound_get_pan(@ptr)
    end

    # 左右の定位を -10000（左）〜10000（右）で設定します。0 が中央です。
    def pan=(val)
      _check_disposed!
      raise TypeError, "pan must be an Integer" unless val.is_a?(Integer)
      v = val.to_i
      v = -10000 if v < -10000
      v = 10000 if v > 10000
      DXRubyGL.sound_set_pan(@ptr, v)
      val
    end

    # 再生する周波数（Hz）を返します。既定は音声ファイルのサンプリング周波数です。
    def frequency
      _check_disposed!
      DXRubyGL.sound_get_frequency(@ptr)
    end

    # 再生する周波数（Hz）を設定します。元の周波数より大きくすると速く高く、
    # 小さくすると遅く低く再生されます。再生中の音にもすぐ反映されます。
    # MIDI の場合は 44100 が等速です。0 以下は DXRubyError になります。
    def frequency=(val)
      _check_disposed!
      raise TypeError, "frequency must be an Integer" unless val.is_a?(Integer)
      raise DXRubyError, "frequency setting error - setFrequency" if val.to_i <= 0
      DXRubyGL.sound_set_frequency(@ptr, val.to_i)
      val
    end

    # 再生を始める位置を返します。
    def start
      _check_disposed!
      DXRubyGL.sound_get_start(@ptr)
    end

    # 再生を始める位置をミリ秒で設定します（オリジナルは MIDI のティック単位です）。
    # 次の play から有効です。
    def start=(val)
      _check_disposed!
      raise TypeError, "start must be an Integer" unless val.is_a?(Integer)
      DXRubyGL.sound_set_start(@ptr, val.to_i)
      val
    end

    # 繰り返しの開始位置を返します。
    def loop_start
      _check_disposed!
      DXRubyGL.sound_get_loop_start(@ptr)
    end

    # 繰り返しの開始位置をミリ秒で設定します。MIDI で loop_end とともに設定すると、
    # その区間を繰り返します。次の play から有効です。
    def loop_start=(val)
      _check_disposed!
      raise TypeError, "loop_start must be an Integer" unless val.is_a?(Integer)
      DXRubyGL.sound_set_loop_start(@ptr, val.to_i)
      val
    end
    alias loopStart= loop_start=

    # 繰り返しの終了位置を返します。
    def loop_end
      _check_disposed!
      DXRubyGL.sound_get_loop_end(@ptr)
    end

    # 繰り返しの終了位置をミリ秒で設定します。loop_start= を参照してください。
    def loop_end=(val)
      _check_disposed!
      raise TypeError, "loop_end must be an Integer" unless val.is_a?(Integer)
      DXRubyGL.sound_set_loop_end(@ptr, val.to_i)
      val
    end
    alias loopEnd= loop_end=

    # 繰り返しの設定を返します。
    def loop_count
      _check_disposed!
      DXRubyGL.sound_get_loop_count(@ptr)
    end

    # 繰り返しの設定をします。1 で 1 回だけ再生し、それ以外の値（-1 など）では
    # 無限に繰り返します（回数を指定した繰り返しはできません）。
    # 既定は wav などが 1、MIDI が -1 です。
    def loop_count=(val)
      _check_disposed!
      raise TypeError, "loop_count must be an Integer" unless val.is_a?(Integer)
      DXRubyGL.sound_set_loop_count(@ptr, val.to_i)
      val
    end
    alias loopCount= loop_count=

    # 再生中なら +true+ を返します（dxruby_gl の拡張）。
    def playing?
      return false if disposed?
      DXRubyGL.sound_is_playing(@ptr) != 0
    end
  end
end
