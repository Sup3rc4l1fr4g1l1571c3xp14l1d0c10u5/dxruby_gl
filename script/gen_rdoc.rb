# script/gen_rdoc.rb - API リファレンス (RDoc) を生成する
#
# 実行方法（リポジトリのルートで）:
#   bundle exec rake rdoc          # 通常はこちら（rdoc/index.html に生成）
#   ruby script/gen_rdoc.rb [rdoc の引数...]
#
# 対象ファイルは .document、オプションは .rdoc_options に書いてあります。
#
# rdoc コマンドを直接呼ばずにこのスクリプトを通す理由: rdoc gem が複数の場所に
# 入っている環境（Ruby 同梱のものと gem install したもの）では、2 つの rdoc が
# 混ざって読み込まれて "Invalid output formatter" で失敗することがあります。
# ここでは見つかった rdoc を 1 つずつ、その rdoc 自身のライブラリだけを使う形で
# 起動し、最初に成功したものを採用します。
require 'rbconfig'

root = File.expand_path('..', __dir__)
args = ARGV.empty? ? ['--output', 'rdoc', '--force-output'] : ARGV
specs = Gem::Specification.find_all_by_name('rdoc').sort_by(&:version).reverse
abort 'rdoc gem が見つかりません (gem install rdoc)' if specs.empty?

# Ruby 同梱の rdoc（gem の探索順で後ろに来る）を先に試す
ok = specs.reverse.any? do |spec|
  lib = File.join(spec.full_gem_path, 'lib')
  system(RbConfig.ruby, '-W0', '-I', lib, spec.bin_file('rdoc'), *args, chdir: root)
end
abort 'rdoc の実行に失敗しました' unless ok
