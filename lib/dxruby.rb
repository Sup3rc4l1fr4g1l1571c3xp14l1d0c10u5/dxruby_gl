#--
# dxruby.rb - DXRuby互換シム
# このファイルを $LOAD_PATH に入れることで、
#   require 'dxruby'
# が dxruby_gl ライブラリを読み込み、DXRubyと同じトップレベル定数を提供します。
#
# 使い方:
#   ruby -I path/to/dxruby_gl/lib path/to/sample.rb
#
# または lib/ フォルダと同じ場所にこのファイルがある場合は require 'dxruby' が直接使える
#++

require_relative 'dxruby_gl'

# DXRuby::Image の別名（<tt>require 'dxruby'</tt> で定義されます）。
Image        = DXRuby::Image        unless defined?(Image)
# DXRuby::Font の別名。
Font         = DXRuby::Font         unless defined?(Font)
# DXRuby::Sprite の別名。
Sprite       = DXRuby::Sprite       unless defined?(Sprite)
# DXRuby::Sound の別名。
Sound        = DXRuby::Sound        unless defined?(Sound)
# DXRuby::SoundEffect の別名。
SoundEffect  = DXRuby::SoundEffect  unless defined?(SoundEffect)
# DXRuby::RenderTarget の別名。
RenderTarget = DXRuby::RenderTarget unless defined?(RenderTarget)
# DXRuby::Shader の別名。
Shader       = DXRuby::Shader       unless defined?(Shader)
# DXRuby::Window の別名。
Window       = DXRuby::Window       unless defined?(Window)
# DXRuby::Input の別名。
Input        = DXRuby::Input        unless defined?(Input)
# DXRuby::Matrix の別名。
Matrix       = DXRuby::Matrix       unless defined?(Matrix)
# DXRuby::Vector の別名。
Vector       = DXRuby::Vector       unless defined?(Vector)

# K_*, C_*, P_*, WAVE_*, BLEND_*, FORMAT_*, TEXF_* 定数を展開
# Object.const_set/const_defined? を明示的に使う（Ruby 3.x ではトップレベルで
# const_defined? を暗黙呼び出しすると NoMethodError になるため）
DXRubyGL.constants.each do |c|
  Object.const_set(c, DXRubyGL.const_get(c)) unless Object.const_defined?(c)
end

# ============================================================
# プロセス終了時の確実なクリーンアップ
#
# 背景スレッド（miniaudio）が残るとプロセスが終了できないため、
# at_exit で必ず _shutdown を呼び出す。
# 通常終了・例外発生・Signal どれでも呼ばれる。
# ============================================================
at_exit do
  begin
    DXRuby::Window._shutdown
  rescue
    # 既に終了済みなどの場合は無視
  end
end

# Ctrl+C (SIGINT) での終了を確実にするためのハンドラ
# at_exit が呼ばれた後に exit するだけでよい
Signal.trap("INT") do
  exit(1)
end
