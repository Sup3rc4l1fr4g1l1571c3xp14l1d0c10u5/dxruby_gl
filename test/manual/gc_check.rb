# test/manual/gc_check.rb - GC による解放の手動確認 (H2)
#
# 毎フレーム作って捨てる Image（描画キュー経由を含む）が GC で解放され、
# 生存数が増え続けないことを確かめる。ウィンドウが開く（約 10 秒）。
#
# 実行方法（リポジトリのルートで）: bundle exec ruby -Ilib test/manual/gc_check.rb
# 合格: 最後に "OK (bounded)"。macOS arm64 では peak live=61, final live=1。
require 'dxruby'
n = 0
peak = 0
Window.loop do
  img = Image.new(256, 256, [255, 255, 0, 0])
  Window.draw(n % 400, 100, img)          # 描画キュー経由でも解放されること
  GC.start if n % 60 == 0
  live = DXRuby::NativeLifetime.live_count(:image)
  peak = live if live > peak
  Window.caption = "frame #{n} live images #{live}"
  n += 1
  break if n >= 600
end
GC.start
2.times { Window.loop { break } } # 解放はフレーム境界で行われる
live = DXRuby::NativeLifetime.live_count(:image)
puts "frames=#{n} peak live=#{peak} final live=#{live}"
puts(peak < 200 ? 'OK (bounded)' : 'NG (images are not released)')
