#--
# vector.rb - DXRuby::Vector (4-component vector, DXRuby compatible)
# Pure Ruby.
#++

module DXRuby
  # ==========================================================================
  # Vector - 4-component vector (DXRuby compatible)
  # ==========================================================================

  # 4 要素（x, y, z, w）のベクトルです。座標の計算や、Shader の <tt>:float</tt> 型
  # パラメータ（vec4）に渡す値として使います。
  #
  #   pos = Vector.new(100, 50)
  #   dir = Vector.new(1, 0).rotate(45)     # 45 度回転
  #   pos = pos + dir * 4
  #   pos.x                                 # => 102.82...
  #
  # 演算の結果は新しい Vector で返ります（元のベクトルは変わりません）。
  # 角度はすべて度で指定します。
  class Vector
    # 要素を入れた 4 要素の配列（<tt>[x, y, z, w]</tt>）
    attr_accessor :v

    # ベクトルを作ります。省略した要素は x, y, z が 0.0、w が 1.0 になります。
    def initialize(v1 = 0.0, v2 = 0.0, v3 = 0.0, v4 = 1.0)
      @v = [v1.to_f, v2.to_f, v3.to_f, v4.to_f]
    end

    # --- DXRuby compatible class methods ---

    # 2 つのベクトルの外積（x, y, z の 3 要素で計算）を返します。
    def self.cross_product(v1, v2)
      v1.cross(v2)
    end

    # 2 つのベクトルの内積（4 要素すべてで計算）を返します。
    def self.dot_product(v1, v2)
      v1 * v2
    end

    # 2 つのベクトルの距離（4 要素すべてで計算）を返します。
    def self.distance(v1, v2)
      dx = v1.v[0] - v2.v[0]
      dy = v1.v[1] - v2.v[1]
      dz = v1.v[2] - v2.v[2]
      dw = v1.v[3] - v2.v[3]
      Math.sqrt(dx * dx + dy * dy + dz * dz + dw * dw)
    end

    # +i+ 番目（0〜3）の要素を返します。
    def [](i)
      @v[i]
    end

    # +i+ 番目（0〜3）の要素を設定します。
    def []=(i, val)
      @v[i] = val.to_f
    end

    # x 要素を返します。
    def x; @v[0]; end
    # y 要素を返します。
    def y; @v[1]; end
    # z 要素を返します。
    def z; @v[2]; end
    # w 要素を返します。
    def w; @v[3]; end

    # x 要素を設定します。
    def x=(val); @v[0] = val.to_f; end
    # y 要素を設定します。
    def y=(val); @v[1] = val.to_f; end
    # z 要素を設定します。
    def z=(val); @v[2] = val.to_f; end
    # w 要素を設定します。
    def w=(val); @v[3] = val.to_f; end

    # x, y だけを取り出したベクトル（z は 0、w は 1）を返します。
    def xy
      Vector.new(@v[0], @v[1], 0.0, 1.0)
    end

    # x, y, z だけを取り出したベクトル（w は 1）を返します。
    def xyz
      Vector.new(@v[0], @v[1], @v[2], 1.0)
    end

    # 和を返します。相手が Vector なら要素ごとの和、数値なら各要素にその数値を
    # 足したベクトルです。
    def +(other)
      case other
      when Vector
        Vector.new(@v[0] + other.v[0], @v[1] + other.v[1],
                   @v[2] + other.v[2], @v[3] + other.v[3])
      when Numeric
        Vector.new(@v[0] + other, @v[1] + other,
                   @v[2] + other, @v[3] + other)
      else
        raise TypeError, "Cannot add Vector with #{other.class}"
      end
    end

    # 差を返します。相手が Vector なら要素ごとの差、数値なら各要素からその数値を
    # 引いたベクトルです。
    def -(other)
      case other
      when Vector
        Vector.new(@v[0] - other.v[0], @v[1] - other.v[1],
                   @v[2] - other.v[2], @v[3] - other.v[3])
      when Numeric
        Vector.new(@v[0] - other, @v[1] - other,
                   @v[2] - other, @v[3] - other)
      else
        raise TypeError, "Cannot subtract Vector with #{other.class}"
      end
    end

    # 積を返します。相手が数値なら各要素をその数値倍したベクトル、Matrix なら
    # その行列で変換したベクトル（行ベクトルとして左から掛ける）、Vector なら
    # 内積（数値）です。
    def *(other)
      case other
      when Numeric
        Vector.new(@v[0] * other, @v[1] * other,
                   @v[2] * other, @v[3] * other)
      when Matrix
        # Vector * Matrix (row vector * matrix)
        result = []
        4.times do |j|
          sum = 0.0
          4.times do |i|
            sum += @v[i] * other.m[i][j]
          end
          result << sum
        end
        Vector.new(*result)
      when Vector
        # Dot product
        sum = 0.0
        4.times { |i| sum += @v[i] * other.v[i] }
        sum
      else
        raise TypeError, "Cannot multiply Vector with #{other.class}"
      end
    end

    # 商を返します。相手が数値なら各要素をその数値で割ったベクトル、Vector なら
    # 要素ごとに割ったベクトルです。
    def /(other)
      case other
      when Numeric
        Vector.new(@v[0] / other, @v[1] / other,
                   @v[2] / other, @v[3] / other)
      when Vector
        Vector.new(@v[0] / other.v[0], @v[1] / other.v[1],
                   @v[2] / other.v[2], @v[3] / other.v[3])
      else
        raise TypeError, "Cannot divide Vector by #{other.class}"
      end
    end

    # すべての要素の符号を反転したベクトルを返します。
    def -@
      Vector.new(-@v[0], -@v[1], -@v[2], -@v[3])
    end

    # 内積（4 要素すべてで計算）を返します。
    def dot(other)
      raise TypeError, "Dot product requires Vector" unless other.is_a?(Vector)
      sum = 0.0
      4.times { |i| sum += @v[i] * other.v[i] }
      sum
    end

    # 外積（x, y, z の 3 要素で計算。w はそのまま）を返します。
    def cross(other)
      raise TypeError, "Cross product requires Vector" unless other.is_a?(Vector)
      Vector.new(
        @v[1] * other.v[2] - @v[2] * other.v[1],
        @v[2] * other.v[0] - @v[0] * other.v[2],
        @v[0] * other.v[1] - @v[1] * other.v[0],
        @v[3]
      )
    end

    # 長さ（x, y, z の 3 要素で計算）を返します。
    def length
      Math.sqrt(@v[0] ** 2 + @v[1] ** 2 + @v[2] ** 2)
    end

    # w も含めた 4 要素での長さを返します（dxruby_gl の拡張）。
    def length4
      Math.sqrt(@v[0] ** 2 + @v[1] ** 2 + @v[2] ** 2 + @v[3] ** 2)
    end

    # 長さを 1 にしたベクトルを返します（x, y, z の長さで各要素を割ります）。
    # 長さがほぼ 0 の場合は <tt>Vector.new</tt> と同じベクトルを返します。
    def normalize
      len = length
      return Vector.new if len < 1e-10
      Vector.new(@v[0] / len, @v[1] / len, @v[2] / len, @v[3] / len)
    end

    # XY 平面上で回転したベクトルを返します。
    #
    # angle :: 回転角（度）
    # center :: 回転の中心（Vector）。省略すると原点
    def rotate(angle, center = nil)
      rad = angle * Math::PI / 180.0
      c = Math.cos(rad)
      s = Math.sin(rad)
      x = @v[0]
      y = @v[1]
      if center
        raise TypeError, "center must be a Vector" unless center.is_a?(Vector)
        x -= center.v[0]
        y -= center.v[1]
      end
      nx = x * c - y * s
      ny = x * s + y * c
      if center
        nx += center.v[0]
        ny += center.v[1]
      end
      Vector.new(nx, ny, @v[2], @v[3])
    end

    # :call-seq:
    #   translate(x) -> Vector
    #   translate(x, y) -> Vector
    #   translate(x, y, z) -> Vector
    #   translate(x, y, z, w) -> Vector
    #
    # 指定した量だけ平行移動したベクトルを返します。
    def translate(*args)
      if args.length < 1 || args.length > 4
        raise DXRubyError, "wrong number of arguments - Vector_translate"
      end
      vals = @v.dup
      args.each_with_index { |a, i| vals[i] = vals[i] + a.to_f }
      Vector.new(*vals)
    end

    # X 軸まわりに回転したベクトルを返します。
    def rotate_x(angle)
      rad = angle * Math::PI / 180.0
      c = Math.cos(rad)
      s = Math.sin(rad)
      Vector.new(@v[0],
                 -s * @v[1] + c * @v[2],
                 c * @v[1] + s * @v[2],
                 @v[3])
    end

    # Y 軸まわりに回転したベクトルを返します。
    def rotate_y(angle)
      rad = angle * Math::PI / 180.0
      c = Math.cos(rad)
      s = Math.sin(rad)
      Vector.new(s * @v[0] + c * @v[2],
                 @v[1],
                 c * @v[0] - s * @v[2],
                 @v[3])
    end

    # Z 軸まわりに回転したベクトルを返します。
    def rotate_z(angle)
      rad = angle * Math::PI / 180.0
      c = Math.cos(rad)
      s = Math.sin(rad)
      Vector.new(c * @v[0] - s * @v[1],
                 s * @v[0] + c * @v[1],
                 @v[2], @v[3])
    end

    # このベクトルの位置から +other+ の位置へ向かう方向を、XY 平面上の角度（度）で
    # 返します。
    def angle_to(other)
      raise TypeError, "angle_to requires Vector" unless other.is_a?(Vector)
      Math.atan2(other.v[1] - @v[1], other.v[0] - @v[0]) / Math::PI * 180.0
    end

    # 4 要素がすべて等しければ +true+ を返します。
    def ==(other)
      return false unless other.is_a?(Vector)
      @v == other.v
    end

    class << self
      alias crossProduct cross_product
      alias dotProduct dot_product
    end

    # Instance camelCase aliases (original DXRuby compatible)
    alias rotateX rotate_x
    alias rotateY rotate_y
    alias rotateZ rotate_z
    alias angleTo angle_to

    # <tt>[x, y, z, w]</tt> の配列を返します。
    def to_a
      @v.dup
    end

    # 要素数（常に 4）を返します。
    def size
      4
    end

    # 読みやすい形の文字列にして返します。
    def to_s
      "Vector(#{format('%.4f', @v[0])}, #{format('%.4f', @v[1])}, #{format('%.4f', @v[2])}, #{format('%.4f', @v[3])})"
    end

    # to_s と同じです。
    def inspect
      to_s
    end
  end
end
