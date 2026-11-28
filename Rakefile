# frozen_string_literal: true

# Rakefile - dev tasks (macOS / Linux / Windows)
#
#   rake compile  - CMake build of the native library into ext/dxruby_gl/
#                   (same output layout as script/run_make.{bat,sh})
#   rake test     - window-less unit tests (needs `rake compile` first,
#                   except for the pure-Ruby test_unit.rb)
#   rake build    - `gem build` the dxruby_gl source gem package
#   rake package:arm64-darwin
#               - build the macOS Apple Silicon binary platform gem
#                 (dxruby_gl-0.1.0-arm64-darwin.gem with prebuilt dylib)
#   rake package:x64-mingw-ucrt
#               - build the Windows x64 binary platform gem
#                 (dxruby_gl-0.1.0-x64-mingw-ucrt.gem with prebuilt DLL)
#   rake rdoc     - generate the API reference into rdoc/ (see .document,
#                   .rdoc_options, script/gen_rdoc.rb)
#   rake clean    - remove CMake build trees and built libraries

SRC_DIR = File.expand_path("ext/dxruby_gl", __dir__)
BUILD_DIR = File.join(SRC_DIR, "build")

desc "Build the native library via CMake (dev loop)"
task :compile do
  if Gem.win_platform?
    # Single source of truth for the Windows build flags/toolchain lives
    # in script\run_make.bat (cmake fallback, MinGW-first toolchain).
    sh File.join(__dir__, "script", "run_make.bat")
  else
    sh "cmake", "-S", SRC_DIR, "-B", BUILD_DIR,
      "-DCMAKE_BUILD_TYPE=Release",
      "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    sh "cmake", "--build", BUILD_DIR, "--config", "Release"
  end
end

desc "Run window-less unit tests"
task test: [:compile] do
  ruby = Gem.ruby
  # All window-less suites (each file skips itself when the native
  # library is not built). test_lazy_unit.rb needs a display + GL
  # context (it creates a window), so it runs only in test:all.
  windowful = %w[test_lazy_unit.rb]
  Dir.glob(File.join(__dir__, "test", "unit", "test_*.rb")).sort.each do |f|
    next if windowful.include?(File.basename(f))
    sh ruby, "-Ilib", f
  end
end

namespace :test do
  desc "Run all unit tests including window-requiring ones (needs a display)"
  task all: [:compile] do
    ruby = Gem.ruby
    Dir.glob(File.join(__dir__, "test", "unit", "test_*.rb")).sort.each do |f|
      sh ruby, "-Ilib", f
    end
  end
end

desc "Build the source gem package"
task :build do
  sh "gem", "build", "dxruby_gl.gemspec"
end

namespace :package do
  desc "Build a binary platform gem (DXRUBY_GL_PLATFORM must be set)"
  task binary: [:compile] do
    require "fileutils"
    platform = ENV["DXRUBY_GL_PLATFORM"]
    abort "DXRUBY_GL_PLATFORM is not set (e.g. arm64-darwin)" if platform.nil? || platform.empty?

    built = Dir.glob(File.join(SRC_DIR, "*.{dll,dylib,so}")).first
    abort "no built native library found in #{SRC_DIR} (compile failed?)" if built.nil?

    # Stage the prebuilt library under lib/ so the loader's first
    # candidate (alongside lib/dxruby_gl.rb) hits in the installed gem.
    staged = File.join(__dir__, "lib", File.basename(built))
    FileUtils.cp(built, staged)
    begin
      sh "gem", "build", "dxruby_gl.gemspec"
    ensure
      FileUtils.rm_f(staged)
    end
  end

  desc "Build the macOS Apple Silicon binary platform gem"
  task "arm64-darwin" do
    ENV["DXRUBY_GL_PLATFORM"] = "arm64-darwin"
    Rake::Task["package:binary"].invoke
  end

  desc "Build the Windows x64 (RubyInstaller UCRT) binary platform gem"
  task "x64-mingw-ucrt" do
    ENV["DXRUBY_GL_PLATFORM"] = "x64-mingw-ucrt"
    Rake::Task["package:binary"].invoke
  end
end

desc "Generate the API reference (RDoc) into rdoc/"
task :rdoc do
  # rdoc is not part of the bundle: run it in a clean environment.
  gen = [Gem.ruby, File.join(__dir__, "script", "gen_rdoc.rb")]
  if defined?(Bundler)
    Bundler.with_unbundled_env { sh(*gen) }
  else
    sh(*gen)
  end
end

desc "Remove CMake build trees and built libraries"
task :clean do
  require "fileutils"
  FileUtils.rm_rf(BUILD_DIR)
  FileUtils.rm_rf(File.join(SRC_DIR, "build"))
  # Out-of-source gem-install build tree (see ext/dxruby_gl/extconf.rb).
  FileUtils.rm_rf(File.join(SRC_DIR, "build_gem"))
  # extconf.rb-generated Makefile and mkmf logs.
  FileUtils.rm_f(File.join(SRC_DIR, "Makefile"))
  FileUtils.rm_f(File.join(SRC_DIR, "mkmf.log"))
  Dir.glob(File.join(SRC_DIR, "*.{dll,dylib,so}")).each do |f|
    FileUtils.rm_f(f)
  end
  # MSVC/MinGW import libraries and exports files written next to the
  # sources (see ARCHIVE_OUTPUT_DIRECTORY in CMakeLists.txt).
  Dir.glob(File.join(SRC_DIR, "*.{lib,exp,a}")).each do |f|
    FileUtils.rm_f(f)
  end
  # Staged prebuilt libraries for binary platform gems (see package:binary).
  Dir.glob(File.join(__dir__, "lib", "*.{dll,dylib,so}")).each do |f|
    FileUtils.rm_f(f)
  end
end

task default: [:compile]
