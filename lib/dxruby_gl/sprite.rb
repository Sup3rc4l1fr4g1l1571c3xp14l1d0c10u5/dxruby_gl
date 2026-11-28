#--
# sprite.rb - DXRuby::Sprite (Sprite API互換)
#++

module DXRuby
  # 位置・画像・衝突判定の範囲をまとめて持つスプライトです。ゲームのキャラクターや
  # 弾を表すのに使います。
  #
  #   class Player < Sprite
  #     def update
  #       self.x += Input.x * 4
  #     end
  #
  #     def hit(enemy)          # Sprite.check で敵と当たったときに呼ばれる
  #       vanish
  #     end
  #   end
  #
  #   player  = Player.new(100, 400, Image.load("player.png"))
  #   enemies = Array.new(10) { |i| Sprite.new(i * 60, 0, enemy_image) }
  #
  #   Window.loop do
  #     Sprite.update([player, enemies])   # 各スプライトの update を呼ぶ
  #     Sprite.check(enemies, player)      # 衝突判定（enemies 側の shot、player 側の hit を呼ぶ）
  #     Sprite.clean(enemies)              # vanish したものを配列から取り除く
  #     Sprite.draw([player, enemies])     # 各スプライトの draw を呼ぶ
  #   end
  #
  # == 衝突判定
  #
  # 判定の範囲は collision= で指定します。指定しなければ画像全体の矩形です。
  # collision_sync が真（既定）なら、回転・拡大縮小に合わせて範囲も変形します。
  # 判定には Sprite.check（まとめて判定し、当たったものに通知する）か、
  # <tt>===</tt> / check（当たっているかどうかだけ調べる）を使います。
  # vanish したスプライト、collision_enable が偽のスプライト、画像も範囲も無い
  # スプライトは判定の対象になりません。
  #
  # == 複製と破棄
  #
  # +dup+ / +clone+ は独立したスプライトを作ります（位置や衝突判定は互いに影響
  # しません。image などは同じオブジェクトを参照します）。参照がなくなれば自動的に
  # 解放されるので、dispose は任意です。
  #
  # オリジナルとの違いは {doc/limitation.md}[rdoc-ref:doc/limitation.md] の
  # 「5. Sprite」を参照してください。
  class Sprite
    attr_reader :ptr # :nodoc:

    # X 座標。画像の左上の位置です（offset_sync が真のときは center_x の位置）
    attr_accessor :x
    # Y 座標。画像の左上の位置です（offset_sync が真のときは center_y の位置）
    attr_accessor :y
    # 描画順。小さいほど奥（先に描かれる）。既定は 0
    attr_accessor :z
    # 表示する画像（Image または RenderTarget）。+nil+ なら描画されません。
    # RenderTarget の場合は等倍で描かれ、回転・拡大縮小・alpha・blend は効きません
    attr_accessor :image
    # 描画先。Window（既定。+nil+ も同じ）または RenderTarget
    attr_accessor :target
    # 回転角（度。時計回り）。既定は 0
    attr_accessor :angle
    # 横方向の倍率。既定は 1
    attr_accessor :scale_x
    # 縦方向の倍率。既定は 1
    attr_accessor :scale_y
    # 不透明度（0〜255）。既定は 255
    attr_accessor :alpha
    # 偽にすると draw で描画されません。既定は +true+
    attr_accessor :visible
    # 偽にすると衝突判定の対象になりません。既定は +true+
    attr_accessor :collision_enable
    # 真（既定）なら、衝突判定の範囲が angle / scale_x / scale_y に合わせて
    # 回転・拡大縮小します。偽なら元の形のまま判定します
    attr_accessor :collision_sync
    # 衝突判定の範囲。collision= を参照してください
    attr_reader :collision
    # 真にすると、x / y が画像の左上ではなく center_x / center_y の位置を
    # 指すようになります（その点を中心に配置・回転したいときに使います）。既定は +false+
    attr_accessor :offset_sync
    # center_x/center_y/blend は本家互換のカスタム accessor を定義するため
    # 上記 attr_accessor には含めない (nil = 自動/既定値)。
    # shader は本家互換のカスタム accessor を下で定義する (既定 nil)。

    BLEND_SYMBOLS = DXRuby::Blend::SYMBOLS # :nodoc:

    def self._blend_to_int(blend) # :nodoc:
      DXRuby::Blend.to_int(blend)
    end

    # DXRuby は Sprite の C 構造体を allocate 時に作成する。
    # サブクラスが super を呼ばなくても @ptr が有効になるようにここで初期化する。
    def self.allocate # :nodoc:
      obj = super
      obj.__send__(:_init_native_defaults)
      obj
    end

    private

    # allocate で呼ばれるデフォルト初期化 (本家 Sprite_allocate 相当)
    def _init_native_defaults # :nodoc:
      @ptr = DXRubyGL.sprite_new
      raise DXRuby::DXRubyError, "Failed to create Sprite" if @ptr.nil? || @ptr.null?
      NativeLifetime.track(self, :sprite_free)
      @disposed = false
      @vanished = false
      @x = 0
      @y = 0
      @z = 0
      @image = nil
      @target = nil
      @angle = 0
      @scale_x = 1
      @scale_y = 1
      @center_x = nil
      @center_y = nil
      @alpha = 255
      @blend = nil
      @visible = true
      @collision_enable = true
      @collision_sync = true
      @collision = nil
      @offset_sync = false
      @shader = nil
      @collision_dirty = false
    end

    public

    # dup / clone: the copy gets its own native sprite. Sharing the pointer
    # would make both objects write their state into one native sprite (a
    # sprite collides with its own copy) and leave the copy dangling once the
    # original is disposed (Sprite#dispose deletes the native object).
    # Ruby-side values are copied shallowly as usual (image, target, shader
    # and the collision array are shared references).
    def initialize_copy(other) # :nodoc:
      super
      # CRuby copies the source's finalizer (sharing its release cell): drop
      # it before anything can raise.
      ObjectSpace.undefine_finalizer(self)
      @_native_cell = nil
      @_native_refs = nil
      remove_instance_variable(:@_applied_collision) if defined?(@_applied_collision)
      # A disposed sprite stays disposed (its stale pointer is never used).
      return self if other.disposed?
      @ptr = DXRubyGL.sprite_new
      raise DXRuby::DXRubyError, "Failed to create Sprite" if @ptr.nil? || @ptr.null?
      NativeLifetime.track(self, :sprite_free)
      DXRubyGL.sprite_vanish(@ptr) if other.vanished?
      @vanished = true if other.vanished?
      # Position / image / collision reach the new native sprite at the next
      # sync_to_native (draw, ===, check, Sprite.check, Sprite.update).
      @collision_dirty = true
      self
    end

    def _check_disposed! # :nodoc:
      raise DXRuby::DXRubyError, "disposed Sprite" if disposed?
    end
    private :_check_disposed!

    # dispose 済みなら +true+ を返します。
    def disposed?
      !!@disposed
    end

    # :call-seq:
    #   Sprite.new(x = 0, y = 0, image = nil) -> Sprite
    #   Sprite.new(option) -> Sprite
    #
    # スプライトを作ります。
    #
    # x, y :: 位置
    # image :: 表示する Image または RenderTarget
    # option::
    #   属性名をキーにした Hash（dxruby_gl の拡張）。
    #   <tt>Sprite.new(x: 10, y: 20, image: img, z: 5, collision: [0, 0, 15, 15])</tt>
    #
    # サブクラスで +initialize+ を定義するときは +super+ を呼んでください。
    def initialize(*args)
      # @ptr は allocate → _init_native_defaults で作成済み
      # ここでは引数があれば各プロパティを上書きする

      if args.length > 0 && args[0].is_a?(Hash)
        option = args[0]
        @x = option[:x]   if option.key?(:x) && !option[:x].nil?
        @y = option[:y]   if option.key?(:y) && !option[:y].nil?
        @z = option[:z]   if option.key?(:z) && !option[:z].nil?
        @image  = option[:image]  if option.key?(:image)
        @target = option[:target] if option.key?(:target)
        @angle   = option[:angle]   if option.key?(:angle)
        @scale_x = option[:scale_x] if option.key?(:scale_x)
        @scale_y = option[:scale_y] if option.key?(:scale_y)
        @center_x = option[:center_x] if option.key?(:center_x)
        @center_y = option[:center_y] if option.key?(:center_y)
        @alpha = option[:alpha] if option.key?(:alpha)
        @blend = option[:blend] if option.key?(:blend)
        @visible = option[:visible] unless option[:visible].nil?
        @collision_enable = option[:collision_enable] unless option[:collision_enable].nil?
        @collision_sync   = option[:collision_sync]   unless option[:collision_sync].nil?
        @collision = option[:collision] if option.key?(:collision)
        @offset_sync = option[:offset_sync] unless option[:offset_sync].nil?
        @shader = option[:shader] if option.key?(:shader)
      elsif args.length > 0
        # Positional args: Sprite.new(x, y, image=nil) (本家 Sprite_initialize 互換)
        @x = args[0] unless args[0].nil?
        @y = args[1] unless args.length < 2 || args[1].nil?
        @image = args[2] if args.length >= 3
      end

      # 衝突形状が指定されていれば dirty 扱いでネイティブに反映
      @collision_dirty = true if @collision.is_a?(Array) && !@collision.empty?

      sync_to_native
    end

    # Sync Ruby properties to native C++ sprite
    def sync_to_native # :nodoc:
      _check_disposed!
      # @ptr が nil の場合（通常は allocate 経由で初期化済みのため来ない）に遅延初期化。
      # 既に設定済みの値は保持する。
      unless @ptr
        saved = {}
        [:@x, :@y, :@z, :@image, :@target, :@angle, :@scale_x, :@scale_y,
         :@center_x, :@center_y, :@alpha, :@blend, :@visible,
         :@collision_enable, :@collision_sync, :@collision, :@offset_sync,
         :@shader, :@vanished, :@collision_dirty].each do |k|
          saved[k] = instance_variable_get(k) if instance_variable_defined?(k)
        end
        _init_native_defaults
        saved.each { |k, v| instance_variable_set(k, v) unless v.nil? }
        @collision_dirty = true
      end
      @x = 0 if @x.nil?
      @y = 0 if @y.nil?
      @z = 0 if @z.nil?
      @angle = 0 if @angle.nil?
      @scale_x = 1 if @scale_x.nil?
      @scale_y = 1 if @scale_y.nil?
      @alpha = 255 if @alpha.nil?
      @visible = true if @visible.nil?
      @collision_enable = true  if @collision_enable.nil?
      @collision_sync   = true  if @collision_sync.nil?
      @offset_sync      = false if @offset_sync.nil?

      # image / target のポインタ解決（型を厳密に判定する。ptr を持つだけの
      # 別クラス（Image の target、Font/Sprite の image など）を渡すと、
      # ネイティブ側で別の型として読まれ未定義動作になるため TypeError）
      image_ptr = nil
      image_rt_ptr = nil
      case @image
      when nil
      when DXRuby::RenderTarget then image_rt_ptr = @image.ptr
      when DXRuby::Image then image_ptr = @image.ptr
      else
        raise TypeError, "Sprite#image must be an Image or RenderTarget (got #{@image.class})"
      end

      target_ptr = nil
      if @target.is_a?(DXRuby::RenderTarget)
        target_ptr = @target.ptr
      elsif !(@target.nil? || @target.equal?(DXRuby::Window)) # Window はモジュール (case/=== 不可)
        raise TypeError, "Sprite#target must be Window or a RenderTarget (got #{@target.class})"
      end

      # ネイティブ側が保持するポインタの持ち主を参照し続ける (GC 解放対策)
      @_native_refs = [@image, @target]

      # 一括同期（FFI呼び出し削減）
      DXRubyGL.sprite_sync_all(
        @ptr,
        @x.to_f, @y.to_f, @z.to_f,
        image_ptr, image_rt_ptr,
        @angle.to_f, @scale_x.to_f, @scale_y.to_f,
        @center_x.nil? ? -1.0 : @center_x.to_f,
        @center_y.nil? ? -1.0 : @center_y.to_f,
        @alpha.to_i, self.class._blend_to_int(@blend),
        @visible ? 1 : 0,
        target_ptr,
        @collision_enable ? 1 : 0,
        @collision_sync   ? 1 : 0,
        @offset_sync      ? 1 : 0
      )

      # 衝突形状の適用: dirty フラグ、または前回反映後に @collision が
      # 変わった（配列のその場書き換えを含む）場合のみ
      if @collision_dirty || !defined?(@_applied_collision) || @collision != @_applied_collision
        _apply_collision_to_native
        @collision_dirty = false
      end
    end

    # --- 本家互換 getter/setter ---

    # 回転・拡大縮小の中心の X 座標（画像内の位置）を返します。設定していなければ
    # 画像の中心です（画像も無ければ +nil+）。
    def center_x
      return @center_x unless @center_x.nil?
      return nil if @image.nil?
      if @image.is_a?(DXRuby::RenderTarget)
        return nil if @image.disposed?
        @image.width / 2.0
      elsif @image.respond_to?(:width) && @image.respond_to?(:disposed?)
        return nil if @image.disposed?
        @image.width / 2.0
      else
        nil
      end
    end

    # 回転・拡大縮小の中心の X 座標（画像内の位置）を設定します。+nil+ で画像の中心に
    # 戻ります。
    def center_x=(val)
      @center_x = val
    end

    # 回転・拡大縮小の中心の Y 座標（画像内の位置）を返します。center_x と同様です。
    def center_y
      return @center_y unless @center_y.nil?
      return nil if @image.nil?
      if @image.is_a?(DXRuby::RenderTarget)
        return nil if @image.disposed?
        @image.height / 2.0
      elsif @image.respond_to?(:height) && @image.respond_to?(:disposed?)
        return nil if @image.disposed?
        @image.height / 2.0
      else
        nil
      end
    end

    # 回転・拡大縮小の中心の Y 座標（画像内の位置）を設定します。
    def center_y=(val)
      @center_y = val
    end

    # 合成方法を返します。既定は +nil+（通常のアルファ合成）です。
    def blend
      @blend
    end

    # 合成方法を設定します。<tt>:alpha</tt>, <tt>:none</tt>, <tt>:add</tt>, <tt>:add2</tt>,
    # <tt>:sub</tt>, <tt>:sub2</tt> または <tt>BLEND_*</tt> 定数で指定します。
    def blend=(val)
      @blend = val
    end

    # 描画に使う Shader を返します。既定は +nil+ です。
    def shader
      @shader
    end

    # 描画に使う Shader を設定します。+nil+ でシェーダなしに戻ります。
    # Shader 以外を設定すると、draw の時点で TypeError になります。
    def shader=(val)
      @shader = val
    end

    # collision shape を C++ に適用する内部メソッド
    # 衝突形状 (@collision) をネイティブに反映する。多形状（配列の配列）は
    # 全形状をネイティブに渡し、組み合わせ判定はネイティブの Collide が行う。
    # 反映した内容を @_applied_collision に控え、sync_to_native で配列の
    # その場書き換え (sprite.collision[0] = 5 など) も検出して再反映する。
    def _apply_collision_to_native # :nodoc:
      _check_disposed!
      return unless @ptr
      shapes = self.class._shape_list(self)
      if shapes == [nil]
        DXRubyGL.sprite_clear_collision(@ptr)
      elsif shapes.size == 1
        set_collision(*shapes[0])
      else
        self.class._set_native_shapes(@ptr, shapes)
      end
      @_applied_collision = self.class._collision_snapshot(@collision)
    end

    # 多形状を1回の FFI 呼び出しで設定する
    def self._set_native_shapes(ptr, shapes) # :nodoc:
      bad = shapes.find { |sh| ![2, 3, 4, 6].include?(sh.length) }
      if bad
        raise ArgumentError, "Invalid collision arguments: expected 2, 3, 4, or 6 values"
      end
      floats = shapes.flatten.map(&:to_f)
      counts = FFI::MemoryPointer.new(:int, shapes.size)
      counts.write_array_of_int(shapes.map(&:length))
      data = FFI::MemoryPointer.new(:float, floats.size)
      data.write_array_of_float(floats)
      DXRubyGL.sprite_set_collision_shapes(ptr, counts, data, shapes.size)
    end

    # @collision の比較用コピー（内側の配列まで複製）
    def self._collision_snapshot(col) # :nodoc:
      return col unless col.is_a?(Array)
      col.map { |e| e.is_a?(Array) ? e.dup : e }
    end

    UNAPPLIED_COLLISION = Object.new.freeze # :nodoc:
    private_constant :UNAPPLIED_COLLISION

    # 毎フレームの処理を書くためのメソッドです。何もしないので、サブクラスで
    # 上書きして使います。Sprite.update から呼ばれます。
    def update
      _check_disposed!
      self
    end

    # このスプライトを target に描画（予約）します。visible が偽、vanish 済み、
    # image が +nil+ のいずれかなら何もしません。+self+ を返します。
    def draw
      Window._check_gl_thread! # a RenderTarget image is rendered here
      sync_to_native
      unless @shader.nil?
        return self if !@visible || vanished? || @image.nil?
        DXRuby._check_shader!(@shader)
        dst = (@target.nil? || @target == DXRuby::Window) ? DXRuby::Window : @target
        dst.draw_ex(@x, @y, @image,
          :angle => @angle, :scale_x => @scale_x, :scale_y => @scale_y,
          :center_x => @center_x, :center_y => @center_y,
          :alpha => @alpha, :blend => @blend, :z => @z,
          :offset_sync => @offset_sync, :shader => @shader)
        return self
      end
      # 描画先キューが描画されるまで画像を保持する (NativeLifetime)
      NativeLifetime.retain(_draw_holder, @image) if @visible && !@image.nil?
      DXRubyGL.sprite_draw(@ptr)
      self
    end

    # 描画先 (target 未指定・Window は Window キュー)
    def _draw_holder # :nodoc:
      @target.is_a?(DXRuby::RenderTarget) ? @target : DXRuby::Window
    end
    private :_draw_holder

    # スプライトを「消えた」状態にします。以後、Sprite.update / Sprite.draw /
    # 衝突判定の対象から外れ、Sprite.clean で配列から取り除かれます。+self+ を返します。
    def vanish
      _check_disposed!
      @vanished = true
      DXRubyGL.sprite_vanish(@ptr) if @ptr
      self
    end

    # vanish 済み（または dispose 済み）なら +true+ を返します。
    def vanished?
      !!(@disposed || @vanished || (@ptr && DXRubyGL.sprite_vanished(@ptr) != 0))
    end

    # 他のスプライトと衝突していれば +true+ を返します。配列を渡した場合は、
    # その中のどれか 1 つとでも衝突していれば +true+ です。shot / hit は呼びません。
    def ===(other)
      sync_to_native
      targets = other.is_a?(Array) ? other.flatten : [other]
      targets.any? do |sp|
        next false unless sp.is_a?(Sprite) && !sp.vanished?
        sp.sync_to_native
        self.class._collide_pair(self, sp)
      end
    end

    # 2スプライト間の衝突判定。多形状（配列の配列）の全組み合わせを試す。
    # ネイティブの衝突形状を一時的に書き換えるため、終了後は必ず復元する。
    # 呼び出し側で両者を sync_to_native 済みであること（===/check/Sprite.check）。
    # 多形状の全組み合わせはネイティブの Collide が判定する（1ペア1回の FFI）。
    def self._collide_pair(s, t) # :nodoc:
      return false if s.disposed? || t.disposed?
      return false unless s.ptr && t.ptr
      DXRubyGL.sprite_collide(s.ptr, t.ptr) != 0
    end

    # スプライトの衝突形状リストを返す。[nil] = 既定（image矩形／未設定）
    def self._shape_list(sp) # :nodoc:
      col = sp.instance_variable_get(:@collision)
      return [nil] unless col.is_a?(Array) && !col.empty?
      if col[0].is_a?(Array)
        shapes = col.reject { |e| !e.is_a?(Array) || e.empty? }
        return [nil] if shapes.empty?
        shapes
      else
        [col]
      end
    end

    # <tt>===</tt> と同じです（dxruby_gl の拡張）。
    def collide?(other)
      self === other
    end

    # 衝突しているスプライトを配列で返します（無ければ空の配列）。+sprites+ には
    # スプライトか、その配列を渡します。shot / hit は呼びません。
    def check(sprites)
      sync_to_native
      targets = sprites.is_a?(Array) ? sprites.flatten : [sprites]
      result = []
      targets.each do |sp|
        next if !sp.is_a?(Sprite) || sp.vanished?
        sp.sync_to_native
        result << sp if self.class._collide_pair(self, sp)
      end
      result
    end

    # 衝突判定の範囲を設定します。座標は画像の左上を原点とした位置です。
    #
    #   sprite.collision = [16, 16]                    # 点
    #   sprite.collision = [16, 16, 12]                # 円（中心 x, y, 半径）
    #   sprite.collision = [0, 0, 31, 31]              # 矩形（左上 x, y, 右下 x, y）
    #   sprite.collision = [16, 0, 0, 31, 31, 31]      # 三角形（3 点の x, y）
    #   sprite.collision = [[0, 0, 31, 15], [8, 16, 23, 31]]   # 複数（どれかが当たれば衝突）
    #
    # +nil+ または空の配列を設定すると、画像全体の矩形に戻ります。
    # 要素の数が 2, 3, 4, 6 以外の場合は ArgumentError になります。
    def collision=(val)
      _check_disposed!
      @collision = val
      if @ptr
        # @ptr が有効な場合は即座に適用
        _apply_collision_to_native
        @collision_dirty = false
      else
        # @ptr がまだない場合は dirty フラグで後で適用
        @collision_dirty = true
      end
      val
    end

    # :call-seq:
    #   set_collision(x, y)
    #   set_collision(x, y, r)
    #   set_collision(x1, y1, x2, y2)
    #   set_collision(x1, y1, x2, y2, x3, y3)
    #
    # 衝突判定の範囲を一時的に設定します（dxruby_gl の拡張）。次に描画や衝突判定を
    # 行うと collision の値に戻るので、通常は collision= を使ってください。
    def set_collision(*args)
      _check_disposed!
      case args.length
      when 2
        DXRubyGL.sprite_set_collision_point(@ptr, args[0].to_f, args[1].to_f)
      when 3
        DXRubyGL.sprite_set_collision_circle(@ptr, args[0].to_f, args[1].to_f, args[2].to_f)
      when 4
        DXRubyGL.sprite_set_collision_rect(@ptr, args[0].to_f, args[1].to_f, args[2].to_f, args[3].to_f)
      when 6
        DXRubyGL.sprite_set_collision_triangle(@ptr, args[0].to_f, args[1].to_f, args[2].to_f, args[3].to_f, args[4].to_f, args[5].to_f)
      else
        raise ArgumentError, "Invalid collision arguments: expected 2, 3, 4, or 6 values"
      end
      # 直接設定した形状は次の sync_to_native で @collision に戻す
      # （修正前も衝突判定時は @collision が使われていた）
      @_applied_collision = UNAPPLIED_COLLISION
      nil
    end

    # 衝突判定の範囲を一時的に画像全体の矩形にします（dxruby_gl の拡張）。
    # set_collision と同じく、次の描画や衝突判定で collision の値に戻ります。
    def set_collision_default
      _check_disposed!
      DXRubyGL.sprite_set_collision_default(@ptr)
      @_applied_collision = UNAPPLIED_COLLISION
      nil
    end

    # スプライトを破棄します（dxruby_gl の拡張）。以後 draw などを呼ぶと DXRubyError に
    # なります。破棄したスプライトは vanish 済みとして扱われます。image は破棄されません。
    def dispose
      _check_disposed!
      DXRubyGL.sprite_dispose(@ptr) # deletes the native sprite
      NativeLifetime.forget(self)
      @disposed = true
      self
    end

    # 配列の中の各オブジェクトの +update+ を呼びます。配列は入れ子にできます。
    # vanish 済みのものは飛ばします。Sprite 以外でも +update+ があれば呼びます。
    # 戻り値は +nil+ です。
    def self.update(ary)
      _update_recursive(ary)
      nil
    end

    def self._update_recursive(ary) # :nodoc:
      list = ary.is_a?(Array) ? ary : [ary]
      list.each do |sp|
        if sp.is_a?(Array)
          _update_recursive(sp)
        else
          next if sp.respond_to?(:vanished?) && sp.vanished?
          sp.update if sp.respond_to?(:update)
          sp.sync_to_native if sp.is_a?(Sprite)
        end
      end
    end

    # 配列の中の各オブジェクトの +draw+ を呼びます。配列は入れ子にできます。
    # vanish 済みのものは飛ばします。戻り値は +nil+ です。
    def self.draw(ary)
      _draw_recursive(ary)
      nil
    end

    def self._draw_recursive(ary) # :nodoc:
      list = ary.is_a?(Array) ? ary : [ary]
      list.each do |sp|
        if sp.is_a?(Array)
          _draw_recursive(sp)
        else
          next if sp.respond_to?(:vanished?) && sp.vanished?
          sp.draw if sp.respond_to?(:draw)
        end
      end
    end

    # 配列から、vanish 済みのスプライトと +nil+ を取り除きます（配列そのものを
    # 書き換えます）。入れ子の配列の中も処理します。戻り値は +nil+ です。
    def self.clean(ary)
      return nil unless ary.is_a?(Array)
      ary.each_with_index do |sp, i|
        if sp.is_a?(Array)
          clean(sp)
        elsif sp.nil? || (sp.respond_to?(:vanished?) && sp.vanished?)
          ary[i] = nil
        end
      end
      ary.compact!
      nil
    end

    # 衝突判定 (本家 Sprite_check 互換)。
    #   Sprite.check(o, d=nil, shot=:shot, hit=:hit) -> bool
    # - o/d は単体または配列（ネスト可）。Sprite以外は無視。
    # - d省略時・oと同一オブジェクト時は両者の hit を呼ぶ。別配列時は o側 shot / d側 hit。
    # - shot/hit に nil を渡すと呼ばない。String/Symbol を受け付ける。
    # - 引数なしメソッド定義にも対応（arityを見て呼び分ける）。
    # - 戻り値 :discard でそのオブジェクトの以後の判定を抑制する。
    # - どれかひとつでも衝突していれば true。
    # Normalize shooters/targets into flat lists (extracted from check).
    def self._check_lists(shooters, targets) # :nodoc:
      self_check = targets.nil? || shooters.equal?(targets)
      o_list = shooters.is_a?(Array) ? shooters.flatten : [shooters]
      d_list = self_check ? o_list : (targets.is_a?(Array) ? targets.flatten : [targets])
      [o_list, d_list, self_check]
    end

    # Collect colliding pairs (extracted from check: self-check iterates the
    # upper triangle, cross-check the full product).
    def self._collision_pairs(o_valid, d_valid, self_check) # :nodoc:
      pairs = []
      if self_check
        (0...o_valid.size).each do |i|
          ((i + 1)...o_valid.size).each do |j|
            s = o_valid[i]
            t = o_valid[j]
            next if s.equal?(t)
            pairs << [s, t] if _collide_pair(s, t)
          end
        end
      else
        o_valid.each do |s|
          d_valid.each do |t|
            next if s.equal?(t)
            pairs << [s, t] if _collide_pair(s, t)
          end
        end
      end
      pairs
    end

    # Fire shot/hit callbacks for detected pairs (extracted from check).
    # :discard suppresses later pairs containing the same object.
    def self._dispatch_hits(pairs, self_check, shot_id, shot_disabled, hit_id, hit_disabled) # :nodoc:
      discarded = {}
      pairs.each do |s, t|
        next if discarded[s.object_id] || discarded[t.object_id]
        next if s.vanished? || t.vanished?
        if self_check
          unless hit_disabled
            _call_callback(s, hit_id, t, discarded) unless discarded[s.object_id]
            _call_callback(t, hit_id, s, discarded) unless discarded[t.object_id]
          end
        else
          unless shot_disabled
            _call_callback(s, shot_id, t, discarded) unless discarded[s.object_id]
          end
          unless hit_disabled
            _call_callback(t, hit_id, s, discarded) unless discarded[t.object_id]
          end
        end
      end
    end

    # スプライト同士の衝突をまとめて判定し、当たったスプライトのメソッドを呼びます。
    # 1 つでも衝突があれば +true+ を返します。
    #
    #   Sprite.check(bullets, enemies)    # 弾の shot(敵)、敵の hit(弾) が呼ばれる
    #   Sprite.check(enemies)             # enemies 同士。両方の hit が呼ばれる
    #
    # shooters :: 攻撃側のスプライト、またはその配列（入れ子可）
    # targets :: 防御側のスプライト、またはその配列。省略すると +shooters+ 同士を判定します
    # shot :: 衝突したとき攻撃側で呼ぶメソッドの名前（既定 <tt>:shot</tt>）。+nil+ で呼ばない
    # hit :: 衝突したとき防御側で呼ぶメソッドの名前（既定 <tt>:hit</tt>）。+nil+ で呼ばない
    #
    # 呼ばれるメソッドには相手のスプライトが渡されます（引数なしで定義しても構いません）。
    # メソッドが定義されていなければ呼びません。メソッドが <tt>:discard</tt> を返すと、
    # そのスプライトはこの呼び出しの残りの衝突で通知されなくなります。
    # +shooters+ 同士を判定する場合は、両方のスプライトで +hit+ を呼びます。
    def self.check(shooters, targets = nil, shot = :shot, hit = :hit)
      o_list, d_list, self_check = _check_lists(shooters, targets)

      shot_id, shot_disabled = _callback_id(shot, :shot)
      hit_id, hit_disabled = _callback_id(hit, :hit)
      # 同一配列チェック時は shot 側も hit を使う (本家 sprite.c 準拠)
      shot_id = hit_id if self_check

      # 全スプライトの状態をネイティブに同期
      (o_list + d_list).uniq.each do |sp|
        sp.sync_to_native if sp.is_a?(Sprite) && sp.ptr
      end

      # 有効なスプライトのみ抽出 (非Sprite・vanished・collision無効は除外。
      # 本家 make_volume 準拠: collision_enable=false / vanish / imageもcollisionも無しは対象外)
      o_valid = o_list.select { |sp| _collidable?(sp) }
      d_valid = self_check ? o_valid : d_list.select { |sp| _collidable?(sp) }

      pairs = _collision_pairs(o_valid, d_valid, self_check)
      hitflag = !pairs.empty?

      # 衝突お知らせコールバック (本家と同様に検出後に一括実行)
      _dispatch_hits(pairs, self_check, shot_id, shot_disabled, hit_id, hit_disabled)

      hitflag
    end

    def self._collidable?(sp) # :nodoc:
      return false unless sp.is_a?(Sprite) && !sp.vanished?
      return false unless sp.collision_enable
      col = sp.instance_variable_get(:@collision)
      return true if col.is_a?(Array) && !col.empty?
      img = sp.image
      return false if img.nil?
      return false if img.respond_to?(:disposed?) && img.disposed?
      true
    end

    # shot/hit 引数を正規化する。[id, disabled?] を返す。
    def self._callback_id(val, default_name) # :nodoc:
      return [default_name, true] if val.nil?
      case val
      when Symbol
        [val, false]
      when String
        [val.to_sym, false]
      else
        raise TypeError, "wrong argument type #{val.class} (expected String or Symbol)"
      end
    end

    # コールバックを arity に応じて呼び分け、:discard なら抑制登録する。
    def self._call_callback(obj, method_id, other, discarded) # :nodoc:
      return unless obj.respond_to?(method_id)
      result = obj.method(method_id).arity == 0 ? obj.send(method_id) : obj.send(method_id, other)
      discarded[obj.object_id] = true if result == :discard
      result
    end

    # このスプライトの描画の設定を、Window.draw_ex の +option+ に渡せる Hash で返します。
    def param_hash
      {
        :angle => @angle,
        :alpha => @alpha,
        :z => @z,
        :scale_x => @scale_x,
        :scale_y => @scale_y,
        :center_x => @center_x,
        :center_y => @center_y,
        :shader => @shader,
        :blend => @blend,
        :offset_sync => @offset_sync,
      }
    end
  end
end
