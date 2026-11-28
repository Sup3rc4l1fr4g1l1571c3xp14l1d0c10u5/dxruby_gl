#--
# matrix.rb - DXRuby::Matrix (4x4 matrix, DXRuby compatible)
# Pure Ruby.
#++

module DXRuby
  # ==========================================================================
  # Matrix - 4x4 matrix (DXRuby compatible)
  # ==========================================================================

  # 4×4 の行列です。座標変換の計算や、Shader の <tt>:float</tt> 型パラメータ（mat4）に
  # 渡す値として使います。
  #
  #   m = Matrix.create_rotation_z(30) * Matrix.create_translation(100, 50, 0)
  #   v = Vector.new(10, 0, 0) * m        # ベクトルを回転してから平行移動する
  #
  # ベクトルは行ベクトルとして左から掛けます（<tt>Vector * Matrix</tt>）。行列の積は
  # 左から順に適用されます。角度はすべて度で指定します。
  class Matrix
    # 要素を入れた 4×4 の配列（<tt>m[行][列]</tt>）
    attr_accessor :m

    # :call-seq:
    #   Matrix.new -> Matrix
    #   Matrix.new(m11, m12, ..., m44) -> Matrix
    #   Matrix.new(array) -> Matrix
    #
    # 行列を作ります。引数なしでは単位行列、16 個の数値（または 16 要素の配列）を
    # 渡すと、それを 1 行目から順に並べた行列になります。
    def initialize(*args)
      if args.length == 16
        # 16 floats: row-major order
        @m = [
          [args[0],  args[1],  args[2],  args[3]],
          [args[4],  args[5],  args[6],  args[7]],
          [args[8],  args[9],  args[10], args[11]],
          [args[12], args[13], args[14], args[15]]
        ]
      elsif args.length == 1 && args[0].is_a?(Array) && args[0].length == 16
        a = args[0]
        @m = [
          [a[0],  a[1],  a[2],  a[3]],
          [a[4],  a[5],  a[6],  a[7]],
          [a[8],  a[9],  a[10], a[11]],
          [a[12], a[13], a[14], a[15]]
        ]
      else
        # Identity matrix
        @m = [
          [1.0, 0.0, 0.0, 0.0],
          [0.0, 1.0, 0.0, 0.0],
          [0.0, 0.0, 1.0, 0.0],
          [0.0, 0.0, 0.0, 1.0]
        ]
      end
    end

    # 単位行列を返します。
    def self.identity
      new
    end

    # --- DXRuby compatible class methods ---

    # 平行移動の行列を返します。
    def self.create_translation(x, y, z = 0.0)
      translate(x, y, z)
    end

    # 拡大・縮小の行列を返します。+sy+ を省略すると +sx+ と同じ倍率になります。
    def self.create_scale(sx, sy = nil, sz = 1.0)
      if sy.nil?
        sy = sx
      end
      scale(sx, sy, sz)
    end

    # Z 軸まわり（画面上の 2 次元の回転）の回転行列を返します。
    def self.create_rotation(angle)
      rotate_z(angle)
    end

    # X 軸まわりの回転行列を返します。
    def self.create_rotation_x(angle)
      rotate_x(angle)
    end

    # Y 軸まわりの回転行列を返します。
    def self.create_rotation_y(angle)
      rotate_y(angle)
    end

    # Z 軸まわりの回転行列を返します。
    def self.create_rotation_z(angle)
      rotate_z(angle)
    end

    # 視点の位置と向きを表すビュー行列を返します。
    #
    # eye :: 視点の位置（Vector）
    # at :: 見ている点（Vector）
    # up :: 上方向（Vector）
    def self.look_at(eye, at, up)
      # Compute forward (z), right (x), up (y) vectors
      zaxis = (at - eye).normalize
      xaxis = zaxis.cross(up).normalize
      yaxis = xaxis.cross(zaxis)

      new(
        xaxis.x, yaxis.x, -zaxis.x, 0.0,
        xaxis.y, yaxis.y, -zaxis.y, 0.0,
        xaxis.z, yaxis.z, -zaxis.z, 0.0,
        -xaxis.dot(eye), -yaxis.dot(eye), zaxis.dot(eye), 1.0
      )
    end

    # 透視投影の行列を、近いほうのクリップ面の幅と高さから作って返します。
    def self.create_projection(width, height, near_z, far_z)
      f = far_z
      n = near_z
      new(
        2.0 * n / width, 0.0, 0.0, 0.0,
        0.0, 2.0 * n / height, 0.0, 0.0,
        0.0, 0.0, f / (f - n), 1.0,
        0.0, 0.0, -n * f / (f - n), 0.0
      )
    end

    # 透視投影の行列を、視野角から作って返します。
    #
    # fov_y :: 縦方向の視野角（度）
    # aspect :: 縦横比（幅 ÷ 高さ）
    # near_z, far_z :: 近いほう・遠いほうのクリップ面までの距離
    def self.create_projection_fov(fov_y, aspect, near_z, far_z)
      h = 1.0 / Math.tan(fov_y * Math::PI / 360.0)
      w = h / aspect
      f = far_z
      n = near_z
      new(
        w, 0.0, 0.0, 0.0,
        0.0, h, 0.0, 0.0,
        0.0, 0.0, f / (f - n), 1.0,
        0.0, 0.0, -n * f / (f - n), 0.0
      )
    end

    # 正射影（平行投影）の行列を返します。
    def self.create_projection_ortho(width, height, near_z, far_z)
      f = far_z
      n = near_z
      new(
        2.0 / width, 0.0, 0.0, 0.0,
        0.0, 2.0 / height, 0.0, 0.0,
        0.0, 0.0, 1.0 / (f - n), 0.0,
        0.0, 0.0, -n / (f - n), 1.0
      )
    end

    # --- Short aliases ---

    # Matrix.create_translation と同じです。
    def self.translate(x, y, z = 0.0)
      new(
        1.0, 0.0, 0.0, 0.0,
        0.0, 1.0, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        x,   y,   z,   1.0
      )
    end

    # 拡大・縮小の行列を返します（+sy+ は省略できません）。
    def self.scale(sx, sy, sz = 1.0)
      new(
        sx,   0.0, 0.0, 0.0,
        0.0,  sy,  0.0, 0.0,
        0.0, 0.0,  sz,  0.0,
        0.0, 0.0, 0.0, 1.0
      )
    end

    # Matrix.create_rotation_z と同じです。
    def self.rotate_z(angle)
      rad = angle * Math::PI / 180.0
      c = Math.cos(rad)
      s = Math.sin(rad)
      new(
        c,   s,   0.0, 0.0,
        -s,  c,   0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        0.0, 0.0, 0.0, 1.0
      )
    end

    # Matrix.create_rotation_x と同じです。
    def self.rotate_x(angle)
      rad = angle * Math::PI / 180.0
      c = Math.cos(rad)
      s = Math.sin(rad)
      new(
        1.0, 0.0, 0.0, 0.0,
        0.0, c,   s,   0.0,
        0.0, -s,  c,   0.0,
        0.0, 0.0, 0.0, 1.0
      )
    end

    # Matrix.create_rotation_y と同じです。
    def self.rotate_y(angle)
      rad = angle * Math::PI / 180.0
      c = Math.cos(rad)
      s = Math.sin(rad)
      new(
        c,   0.0, -s,  0.0,
        0.0, 1.0, 0.0, 0.0,
        s,   0.0, c,   0.0,
        0.0, 0.0, 0.0, 1.0
      )
    end

    # Matrix.create_translation と同じです（オリジナルの名前）。
    def self.translation(x, y = 0.0, z = 0.0)
      translate(x, y, z)
    end

    # Matrix.create_scale と同じです（オリジナルの名前）。
    def self.scaling(sx, sy = nil, sz = 1.0)
      create_scale(sx, sy, sz)
    end

    # Matrix.create_rotation と同じです（オリジナルの名前）。
    def self.rotation(angle)
      rotate_z(angle)
    end

    # Matrix.create_rotation_x と同じです（オリジナルの名前）。
    def self.rotation_x(angle)
      rotate_x(angle)
    end

    # Matrix.create_rotation_y と同じです（オリジナルの名前）。
    def self.rotation_y(angle)
      rotate_y(angle)
    end

    # Matrix.create_rotation_z と同じです（オリジナルの名前）。
    def self.rotation_z(angle)
      rotate_z(angle)
    end

    # Matrix.create_projection と同じです（オリジナルの名前）。
    def self.projection(width, height, near_z, far_z)
      create_projection(width, height, near_z, far_z)
    end

    # Matrix.create_projection_fov と同じです（オリジナルの名前）。
    def self.projection_fov(fov_y, aspect, near_z, far_z)
      create_projection_fov(fov_y, aspect, near_z, far_z)
    end

    # Matrix.create_projection_ortho と同じです（オリジナルの名前）。
    def self.projection_ortho(width, height, near_z, far_z)
      create_projection_ortho(width, height, near_z, far_z)
    end

    class << self
      alias lookAt look_at
      alias projectionFov projection_fov
      alias projectionOrtho projection_ortho
      alias rotationX rotation_x
      alias rotationY rotation_y
      alias rotationZ rotation_z
    end

    # +row+ 行目を 4 要素の配列で返します。<tt>matrix[1][2]</tt> で要素を取り出せます。
    def [](row)
      @m[row]
    end

    # +row+ 行目を 4 要素の配列で置き換えます。
    def []=(row, val)
      @m[row] = val
    end

    # 積を返します。相手が Matrix なら行列の積、数値なら各要素をその数値倍した行列、
    # Vector ならそのベクトルを列ベクトルとして右から掛けた結果の Vector です
    # （通常のベクトルの変換には <tt>Vector * Matrix</tt> を使います）。
    def *(other)
      if other.is_a?(Matrix)
        result = Matrix.new
        4.times do |i|
          4.times do |j|
            sum = 0.0
            4.times do |k|
              sum += @m[i][k] * other.m[k][j]
            end
            result.m[i][j] = sum
          end
        end
        result
      elsif other.is_a?(Vector)
        # Matrix * Vector (column vector): result[i] = sum_j(m[i][j] * v[j])
        # Note: DXRuby convention is Vector * Matrix (row vector).
        # This Matrix * Vector treats the vector as a column vector.
        result = []
        4.times do |i|
          sum = 0.0
          4.times do |j|
            sum += @m[i][j] * other[j]
          end
          result << sum
        end
        Vector.new(*result)
      elsif other.is_a?(Numeric)
        # Scalar multiplication
        result = Matrix.new
        4.times do |i|
          4.times do |j|
            result.m[i][j] = @m[i][j] * other
          end
        end
        result
      else
        raise TypeError, "Cannot multiply Matrix with #{other.class}"
      end
    end

    # 要素ごとの和を返します。
    def +(other)
      raise TypeError, "Cannot add Matrix with #{other.class}" unless other.is_a?(Matrix)
      result = Matrix.new
      4.times do |i|
        4.times do |j|
          result.m[i][j] = @m[i][j] + other.m[i][j]
        end
      end
      result
    end

    # 要素ごとの差を返します。
    def -(other)
      raise TypeError, "Cannot subtract Matrix with #{other.class}" unless other.is_a?(Matrix)
      result = Matrix.new
      4.times do |i|
        4.times do |j|
          result.m[i][j] = @m[i][j] - other.m[i][j]
        end
      end
      result
    end

    # 転置行列を返します。
    def transpose
      result = Matrix.new
      4.times do |i|
        4.times do |j|
          result.m[i][j] = @m[j][i]
        end
      end
      result
    end

    # 行列式を返します。
    def determinant
      # 4x4 determinant using cofactor expansion
      d = 0.0
      4.times do |j|
        d += @m[0][j] * cofactor(0, j)
      end
      d
    end

    # 逆行列を返します。逆行列が無い場合（行列式が 0）は RuntimeError になります。
    def inverse
      det = determinant
      raise "Matrix is not invertible (determinant = 0)" if det.abs < 1e-10
      result = Matrix.new
      4.times do |i|
        4.times do |j|
          result.m[i][j] = cofactor(j, i) / det
        end
      end
      result
    end

    # 16 個の要素を 1 行目から順に並べた配列で返します。
    def to_a
      @m.flatten
    end

    # 読みやすい形の文字列にして返します。
    def to_s
      rows = @m.map { |r| r.map { |v| format("%.4f", v) }.join(", ") }
      "Matrix[\n  #{rows.join("\n  ")}\n]"
    end

    # to_s と同じです。
    def inspect
      to_s
    end

    private

    def cofactor(row, col)
      # Compute cofactor C(row, col) = (-1)^(row+col) * minor(row, col)
      sign = ((row + col) % 2 == 0) ? 1.0 : -1.0
      sign * minor_determinant(row, col)
    end

    def minor_determinant(skip_row, skip_col)
      # 3x3 determinant from the submatrix excluding skip_row and skip_col
      sub = []
      4.times do |i|
        next if i == skip_row
        row = []
        4.times do |j|
          next if j == skip_col
          row << @m[i][j]
        end
        sub << row
      end
      # 3x3 determinant
      sub[0][0] * (sub[1][1] * sub[2][2] - sub[1][2] * sub[2][1]) -
      sub[0][1] * (sub[1][0] * sub[2][2] - sub[1][2] * sub[2][0]) +
      sub[0][2] * (sub[1][0] * sub[2][1] - sub[1][1] * sub[2][0])
    end
  end
end
