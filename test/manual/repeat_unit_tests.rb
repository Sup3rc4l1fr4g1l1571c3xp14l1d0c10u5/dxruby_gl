# test/manual/repeat_unit_tests.rb - 単体テストを繰り返し実行し、異常終了を記録する
#
# `rake test:all` で稀に起きる強制終了・ハングを調べるための道具。
# test/unit/test_*.rb を1ファイル1プロセスで N 周実行し、各プロセスの出力を
# ファイルに保存して、正常終了しなかったものを一覧にする。
# ウィンドウが何度か開閉する（test_lazy_unit.rb）。先に `rake compile` しておくこと。
#
# 実行方法（リポジトリのルートで）:
#   bundle exec ruby test/manual/repeat_unit_tests.rb        # 5 周
#   bundle exec ruby test/manual/repeat_unit_tests.rb 10     # 10 周
#   bundle exec ruby test/manual/repeat_unit_tests.rb 10 test_lazy_unit test_sound_unit
#                                                            # 指定ファイルだけ
# 合格: 最後に "ALL OK"。異常があれば "NG" と該当ログのパスを表示し、終了コード 1。
# ログの保存先は最初に表示する（一時フォルダの下）。
require 'rbconfig'
require 'tmpdir'
require 'fileutils'

ROOT = File.expand_path(File.join(__dir__, '..', '..'))
TIMEOUT = 300 # 秒。超えたらハングとみなして強制終了する

rounds = (ARGV[0] || 5).to_i
rounds = 5 if rounds <= 0
only = ARGV[1..] || []
files = Dir.glob(File.join(ROOT, 'test', 'unit', 'test_*.rb')).sort
files.select! { |f| only.include?(File.basename(f, '.rb')) } unless only.empty?
abort 'no test files' if files.empty?

log_dir = File.join(Dir.tmpdir, "dxruby_gl_test_runs_#{Time.now.strftime('%Y%m%d_%H%M%S')}")
FileUtils.mkdir_p(log_dir)
summary_path = File.join(log_dir, 'summary.txt')
puts "logs: #{log_dir}"

# 終了状態を人が読める形にする。Windows の異常終了は NTSTATUS
# （0xC0000005 = アクセス違反 など）が終了コードになる。
def describe(status)
  return 'TIMEOUT (hang; killed)' if status.nil?
  return "signal #{status.termsig}" if status.signaled?
  code = status.exitstatus
  return 'no exit status' if code.nil?
  code > 255 ? format('exit 0x%08X', code) : "exit #{code}"
end

bad = []
File.open(summary_path, 'w') do |summary|
  summary.puts "ruby #{RUBY_DESCRIPTION}"
  summary.puts "commit #{`git -C "#{ROOT}" rev-parse --short HEAD 2>#{File::NULL}`.strip}"
  rounds.times do |i|
    files.each do |f|
      name = File.basename(f, '.rb')
      log = File.join(log_dir, "#{name}.#{i + 1}.log")
      pid = Process.spawn(RbConfig.ruby, '-Ilib', f, chdir: ROOT, out: log, err: [:child, :out])
      status = nil
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + TIMEOUT
      while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
        _, status = Process.waitpid2(pid, Process::WNOHANG)
        break if status
        sleep 0.1
      end
      unless status
        begin
          Process.kill(:KILL, pid)
          Process.wait(pid)
        rescue StandardError
        end
      end
      next if status&.success?
      line = "round #{i + 1} #{name}: #{describe(status)}  -> #{log}"
      bad << line
      summary.puts line
      puts "NG #{line}"
    end
    summary.puts "round #{i + 1} done"
    summary.flush
    puts "round #{i + 1}/#{rounds} done (#{bad.size} abnormal so far)"
  end
  summary.puts(bad.empty? ? 'ALL OK' : "NG #{bad.size}")
end

if bad.empty?
  puts "ALL OK (#{rounds} rounds x #{files.size} files)"
else
  puts "NG: #{bad.size} abnormal exit(s). See #{summary_path}"
  exit 1
end
