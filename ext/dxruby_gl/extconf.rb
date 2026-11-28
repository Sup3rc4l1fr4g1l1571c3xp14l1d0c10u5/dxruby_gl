# frozen_string_literal: true

# extconf.rb - build driver for the dxruby_gl native library.
#
# This runs at `gem install` time (see `extensions` in dxruby_gl.gemspec).
# It configures and builds ext/dxruby_gl/CMakeLists.txt with CMake, then
# writes a portable Makefile whose `install` target copies the built
# shared library (dxruby_gl.{dll,dylib,so}) into RubyGems' staging dir
# (`make install sitearchdir=...`), from where RubyGems moves it into the
# gem's extension dir (found by lib/dxruby_gl.rb).
#
# Toolchain selection on Windows (MinGW first, MSVC fallback):
#   1. MinGW-gcc ("MinGW Makefiles" generator) when gcc and
#      mingw32-make/make are available (e.g. RubyInstaller MSYS2, which
#      RubyGems puts on PATH during gem install).
#   2. MSVC ("NMake Makefiles" generator) when cl and nmake are available
#      (run from a Native Tools prompt, or build via script\run_make.bat
#      which sets the environment up).
#   3. Otherwise extconf aborts with a setup hint (no silent fallback).
# On macOS/Linux the default generator is used (same as script/run_make.sh).

require "rbconfig"

SRC_DIR = File.expand_path(__dir__)
BUILD_DIR = File.join(SRC_DIR, "build_gem")

def lib_filename
  case RbConfig::CONFIG["host_os"]
  when /darwin/ then "dxruby_gl.dylib"
  when /linux/ then "dxruby_gl.so"
  else "dxruby_gl.dll"
  end
end

def windows?
  RbConfig::CONFIG["host_os"] =~ /mswin|mingw/ ? true : false
end

def find_exe(name)
  exts = windows? ? (ENV["PATHEXT"] || ".EXE;.BAT;.CMD").split(";") : [""]
  ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).each do |dir|
    next if dir.empty?
    exts.each do |ext|
      path = File.join(dir, "#{name}#{ext.downcase}")
      return path if File.file?(path) && File.executable?(path)
      # PATHEXT entries are uppercase (".EXE"); the file on disk may be
      # lowercase - also try the extension verbatim.
      path = File.join(dir, "#{name}#{ext}")
      return path if File.file?(path) && File.executable?(path)
    end
  end
  nil
end

def find_cmake
  found = find_exe("cmake")
  return found if found

  # Well-known Windows install locations (cmake is NOT on PATH by default
  # in the official installer unless the user opts in).
  candidates = []
  %w[ProgramFiles ProgramFiles(x86)].each do |env|
    root = ENV[env]
    candidates << File.join(root, "CMake/bin/cmake.exe") if root
  end
  candidates.each do |path|
    return path.tr("\\", "/") if File.file?(path)
  end
  nil
end

def run_or_abort(argv)
  puts((["+"] + argv).join(" "))
  success = system(*argv)
  abort "dxruby_gl: command failed (exit #{$?.exitstatus}): #{argv.join(" ")}" unless success
end

cmake = find_cmake
if cmake.nil?
  abort <<~MSG
    dxruby_gl: `cmake` was not found on PATH.
    Install CMake 3.16+ (https://cmake.org/download/) and make sure
    `cmake` is on PATH, then run `gem install` again.
    On Windows the installer offers "Add CMake to the system PATH".
  MSG
end
cmake = cmake.tr("\\", "/")
puts "dxruby_gl: using cmake at #{cmake}"

generator = nil
if windows?
  if find_exe("gcc") && (find_exe("mingw32-make") || find_exe("make"))
    generator = "MinGW Makefiles"
  elsif find_exe("cl") && find_exe("nmake")
    generator = "NMake Makefiles"
  else
    abort <<~MSG
      dxruby_gl: no supported compiler found (need MinGW gcc + make, or MSVC cl + nmake).
      MinGW users: install the MSYS2 toolchain (`ridk install`).
      MSVC users: run from a Native Tools prompt.
    MSG
  end
  puts "dxruby_gl: generator: #{generator}"
end
# macOS/Linux: default generator (same as script/run_make.sh).

src_dir = SRC_DIR.tr("\\", "/")
build_dir = BUILD_DIR.tr("\\", "/")
configure = [
  cmake,
  "-S", src_dir,
  "-B", build_dir,
  "-DCMAKE_BUILD_TYPE=Release",
  "-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
  # Keep the built library inside the out-of-source build tree (the
  # CMakeLists honors these and skips writing next to the sources).
  "-DCMAKE_RUNTIME_OUTPUT_DIRECTORY=#{build_dir}",
  "-DCMAKE_LIBRARY_OUTPUT_DIRECTORY=#{build_dir}",
  "-DCMAKE_ARCHIVE_OUTPUT_DIRECTORY=#{build_dir}",
]
configure.insert(1, "-G", generator) if generator

run_or_abort(configure)
run_or_abort([cmake, "--build", build_dir, "--config", "Release"])

dll = lib_filename
candidates = [
  File.join(BUILD_DIR, dll),
  # Multi-config generators (e.g. Visual Studio) add a per-config subdir.
  File.join(BUILD_DIR, "Release", dll),
]
built = candidates.find { |path| File.file?(path) }
abort "dxruby_gl: build succeeded but #{dll} was not found in #{BUILD_DIR}" if built.nil?
built = built.tr("\\", "/")
puts "dxruby_gl: built #{built}"

# Portable Makefile: every recipe goes through `cmake` (absolute path,
# double-quoted), so it works with GNU make, mingw32-make and nmake alike,
# regardless of the surrounding shell (sh or cmd.exe). RubyGems invokes:
#   make clean / make (all) / make install sitearchdir=<staging>
# `clean` wipes the build tree, so `all` re-runs configure (fast when the
# cache exists, from scratch after a wipe) and then builds.
configure_line = configure.map { |arg| %("#{arg}") }.join(" ")
makefile = <<~MAKE
  all:
  \t#{configure_line}
  \t"#{cmake}" --build "#{build_dir}" --config Release

  install:
  \t"#{cmake}" -E make_directory "$(sitearchdir)"
  \t"#{cmake}" -E copy "#{built}" "$(sitearchdir)/#{dll}"

  clean:
  \t"#{cmake}" -E rm -rf "#{build_dir}"
MAKE
File.write(File.join(SRC_DIR, "Makefile"), makefile)
puts "dxruby_gl: wrote #{File.join(SRC_DIR, "Makefile")}"
