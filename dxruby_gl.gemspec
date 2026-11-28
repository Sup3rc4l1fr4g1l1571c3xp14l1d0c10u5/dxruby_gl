# frozen_string_literal: true

# dxruby_gl.gemspec - FFI-based gem with a CMake-built native library.
#
# Two package flavors (nokogiri-style platform gems):
#
# * Source gem (default, platform=ruby):
#     gem build dxruby_gl.gemspec
#   The native library is built at `gem install` time by
#   ext/dxruby_gl/extconf.rb (see `extensions` below), which drives the
#   CMake build with an auto-detected generator (MinGW-gcc first, MSVC
#   fallback on Windows; default generator on macOS/Linux) and installs
#   the built dxruby_gl.{dll,dylib,so} into the gem's extension dir,
#   where lib/dxruby_gl.rb finds it.
#   Vendored sources (ext/dxruby_gl/vendor/*) are included in the package
#   so the install-time build is self-contained. Requires CMake 3.16+
#   and a C/C++ compiler at install time.
#
# * Binary platform gem (e.g. macOS Apple Silicon, Windows x64):
#     DXRUBY_GL_PLATFORM=arm64-darwin rake package:arm64-darwin
#     DXRUBY_GL_PLATFORM=x64-mingw-ucrt rake package:x64-mingw-ucrt
#   Contains the prebuilt native library under lib/ (found via the
#   first loader candidate) and needs no compiler at install time.
# `gem install dxruby_gl` prefers the platform gem over the source gem.

binary_platform = ENV["DXRUBY_GL_PLATFORM"]

Gem::Specification.new do |spec|
  spec.name          = "dxruby_gl"
  spec.version       = "0.1.0"
  spec.authors       = ["Sup3rc4l1fr4g1l1571c3xp14l1d0c10u5"]
  spec.license       = "MIT"
  spec.summary       = "DXRuby-compatible cross-platform game library (GLFW/OpenGL)"
  spec.description   = "API-compatible replacement for DXRuby using GLFW/OpenGL/miniaudio, loaded via FFI."
  spec.homepage      = "https://github.com/Sup3rc4l1fr4g1l1571c3xp14l1d0c10u5/dxruby_gl"

  spec.required_ruby_version = ">= 3.0"

  spec.require_paths = ["lib"]

  spec.platform = binary_platform || Gem::Platform::RUBY

  if binary_platform
    # Prebuilt native library shipped under lib/ - no extensions build.
    # The bundled SoundFont (MIDI) ships the same way in both flavors.
    spec.files = Dir[
      "lib/**/*.rb",
      "lib/*.{dll,dylib,so}",
      "lib/dxruby_gl/GeneralUser-GS.sf2",
      "lib/dxruby_gl/GeneralUser-GS-LICENSE.txt",
      "README.md",
      "LICENSE",
      "LICENSE-DXRuby.txt",
    ].reject { |f| File.directory?(f) }
    spec.extensions = []
  else
    vendor_dirs = %w[
      glad
      glfw-3.5.1
      linmath
      miniaudio-0.11.25
      stb-master
      nativefiledialog-extended-1.3.0
      tinysoundfont
    ]

    # The fetched vendor trees are .gitignored; packaging without them
    # would produce a gem that silently fails to build at install time.
    missing = vendor_dirs.reject { |d| File.directory?(File.join(__dir__, "ext/dxruby_gl/vendor", d)) }
    unless missing.empty?
      raise "dxruby_gl.gemspec: vendored sources missing (#{missing.join(", ")}). " \
            "Run script/fetch_vendor.sh (or script\\fetch_vendor.bat) first."
    end

    # Only what CMakeLists.txt builds/includes, plus each license text
    # (upstream tests, examples and docs are left out).
    vendor_files = %w[
      glad/include/**/*
      glfw-3.5.1/CMakeLists.txt
      glfw-3.5.1/LICENSE.md
      glfw-3.5.1/CMake/**/*
      glfw-3.5.1/include/**/*
      glfw-3.5.1/src/**/*
      glfw-3.5.1/deps/wayland/**/*
      linmath/linmath.h
      linmath/LICENCE
      miniaudio-0.11.25/miniaudio.h
      miniaudio-0.11.25/LICENSE
      stb-master/stb_image.h
      stb-master/stb_image_write.h
      stb-master/stb_truetype.h
      stb-master/stb_vorbis.c
      stb-master/LICENSE
      nativefiledialog-extended-1.3.0/src/**/*
      nativefiledialog-extended-1.3.0/LICENSE
      tinysoundfont/tsf.h
      tinysoundfont/tml.h
      tinysoundfont/LICENSE
    ].map { |p| "ext/dxruby_gl/vendor/#{p}" }

    spec.files = Dir[
      "lib/**/*.rb",
      "lib/dxruby_gl/GeneralUser-GS.sf2",
      "lib/dxruby_gl/GeneralUser-GS-LICENSE.txt",
      "ext/dxruby_gl/*.{cpp,h,c,mm,m,txt,rb}",
      "ext/dxruby_gl/CMakeLists.txt",
      *vendor_files,
      "README.md",
      "LICENSE",
      "LICENSE-DXRuby.txt",
    ].reject do |f|
      File.directory?(f) ||
        f.include?("/.git/") ||
        f.include?("/build/") ||
        f.include?("/build_gem/") ||
        f.end_with?(".o", ".obj", ".dll", ".dylib", ".so", ".bundle", ".lib", ".exe")
    end

    spec.extensions = ["ext/dxruby_gl/extconf.rb"]
  end

  spec.add_dependency "ffi"
end
