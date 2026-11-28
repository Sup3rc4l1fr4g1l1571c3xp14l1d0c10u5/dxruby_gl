# run_sjis.rb - Shift-JIS エンコードの Ruby スクリプトを UTF-8 環境で実行するローダー
#
# オリジナル DXRuby 向けに Shift_JIS で書かれたスクリプト（サンプルなど）を、
# スクリプトのあるディレクトリをカレントにして実行します。
#   使い方: ruby script/run_sjis.rb <script_path>

# カレントを移動する前に、このリポジトリの lib/ を読み込み対象にする
$LOAD_PATH.unshift(File.expand_path('../lib', __dir__))

script = ARGV.shift
abort "Usage: run_sjis.rb <script_path>" unless script

script_path = File.expand_path(script)
unless File.exist?(script_path)
  abort "File not found: #{script_path}"
end

# スクリプトのあるディレクトリに移動（相対パスの画像・データ読み込みのため）
Dir.chdir(File.dirname(script_path))

# Shift-JIS として読み込み、UTF-8 に変換
begin
  source = File.read(script_path, encoding: 'Shift_JIS:UTF-8')
rescue Encoding::InvalidByteSequenceError, Encoding::UndefinedConversionError
  # フォールバック: UTF-8 として読み込む
  source = File.read(script_path, encoding: 'UTF-8')
end

# シバン行を除去（#!ruby ... の行）
source = source.sub(/\A#!.*\n/, "# shebang removed\n")

eval(source, TOPLEVEL_BINDING, script_path, 1)
