# dxruby_gl - cross-platform build (Windows / macOS / Linux)
#
# Usage (Windows, repository root):
#   script\run_make.bat
# Usage (manual):
#   cmake -S ext/dxruby_gl -B ext/dxruby_gl/build -DCMAKE_BUILD_TYPE=Release \
#     -DCMAKE_POLICY_VERSION_MINIMUM=3.5
#   cmake --build ext/dxruby_gl/build --config Release
#
# The shared library is written next to this file (ext/dxruby_gl/),
# where lib/dxruby_gl.rb expects it. See "Binary output location" below.
# The file name is dxruby_gl.{dll,dylib,so} on every platform / toolchain
# (no "lib" prefix, even with MinGW-gcc).
#
# Build-tested (2026-10):
# * Windows + MSVC/NMake and Windows + MinGW-gcc (RubyInstaller MSYS2)
# * macOS Apple Silicon (dev-loop build + source gem package)

cmake_minimum_required(VERSION 3.16)

project(dxruby_gl LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# ----------------------------------------------------------------------------
# Vendored dependencies (see vendor/; all single-TU or CMake-based)
# ----------------------------------------------------------------------------

# GLFW: build from vendored source so every platform uses the same version.
# (Replaces the old Windows-only glfw-3.5.1.bin.WIN64 prebuilt binaries,
# which are kept under vendor/ for reference only.)
set(GLFW_BUILD_DOCS OFF CACHE BOOL "" FORCE)
set(GLFW_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(GLFW_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(GLFW_INSTALL OFF CACHE BOOL "" FORCE)
add_subdirectory(vendor/glfw-3.5.1)

# ----------------------------------------------------------------------------
# Our sources (glad2/stb/stb_truetype/miniaudio/stb_vorbis are header-only
# implementations enabled inside exactly one TU each - see SOURCES below)
# ----------------------------------------------------------------------------

set(DXRUBY_GL_SOURCES
  renderer.cpp
  window.cpp
  texture.cpp
  image.cpp
  render_target.cpp
  input.cpp
  sound.cpp
  font.cpp
  system_font.cpp
  utf8_path.cpp
  sprite.cpp
  shader.cpp
  dxruby_gl.cpp
  stb_vorbis_impl.c
)

set(DXRUBY_GL_INCLUDE_DIRS
  vendor/glad/include
  vendor/linmath
  vendor/miniaudio-0.11.25
  vendor/stb-master
  vendor/tinysoundfont
  vendor/nativefiledialog-extended-1.3.0/src/include
)

# Native file dialogs (nativefiledialog-extended, one TU per platform)
if(WIN32)
  list(APPEND DXRUBY_GL_SOURCES
    vendor/nativefiledialog-extended-1.3.0/src/nfd_win.cpp)
elseif(APPLE)
  enable_language(OBJC)
  enable_language(OBJCXX)
  list(APPEND DXRUBY_GL_SOURCES
    vendor/nativefiledialog-extended-1.3.0/src/nfd_cocoa.m
    system_font_mac.mm)
elseif(UNIX)
  # NFD default backend on Linux is GTK3 (xdg-desktop-portal optional,
  # see NFD_PORTAL in the vendored NFD CMakeLists - not wired here).
  find_package(PkgConfig REQUIRED)
  pkg_check_modules(GTK3 REQUIRED gtk+-3.0)
  list(APPEND DXRUBY_GL_SOURCES
    vendor/nativefiledialog-extended-1.3.0/src/nfd_gtk.cpp)
endif()

add_library(dxruby_gl SHARED ${DXRUBY_GL_SOURCES})

target_include_directories(dxruby_gl PRIVATE ${DXRUBY_GL_INCLUDE_DIRS})

# Unix shared libraries default to a "lib" prefix (libdxruby_gl.dylib/.so),
# and so does MinGW-gcc on Windows (libdxruby_gl.dll), but the Ruby loader
# expects dxruby_gl.{dll,dylib,so} (see lib/dxruby_gl.rb). Clear the prefix
# unconditionally so the file name matches on every platform and toolchain,
# in both dev-loop and gem-install builds.
set_target_properties(dxruby_gl PROPERTIES PREFIX "")

target_link_libraries(dxruby_gl PRIVATE glfw)

# We include <glad/gl.h> before <GLFW/glfw3.h>, so GLFW must not pull
# any GL headers itself.
target_compile_definitions(dxruby_gl PRIVATE GLFW_INCLUDE_NONE)

if(MSVC)
  # Sources contain UTF-8 (comments); MSVC assumes the system codepage
  # unless told otherwise.
  target_compile_options(dxruby_gl PRIVATE /utf-8)
endif()

# ----------------------------------------------------------------------------
# Platform system libraries
# ----------------------------------------------------------------------------

if(WIN32)
  # Same set the old hand-written Makefile linked, plus advapi32 for the
  # Fonts-registry lookup in system_font.cpp.
  target_link_libraries(dxruby_gl PRIVATE opengl32 user32 gdi32 shell32 ole32 advapi32)
elseif(APPLE)
  # AppKit for NFD/Cocoa; CoreAudio family for miniaudio.
  # NFD_MACOS_ALLOWEDCONTENTTYPES=0 keeps the pre-11 file-type API so no
  # UniformTypeIdentifiers framework is required.
  target_compile_definitions(dxruby_gl PRIVATE NFD_MACOS_ALLOWEDCONTENTTYPES=0)
  target_link_libraries(dxruby_gl PRIVATE
    "-framework AppKit"
    "-framework CoreAudio"
    "-framework CoreFoundation"
    "-framework AudioToolbox"
    "-framework CoreText"
    "-framework Foundation")
elseif(UNIX)
  target_include_directories(dxruby_gl PRIVATE ${GTK3_INCLUDE_DIRS})
  target_link_libraries(dxruby_gl PRIVATE
    ${GTK3_LINK_LIBRARIES} ${CMAKE_DL_LIBS} pthread m)
endif()

# ----------------------------------------------------------------------------
# Binary output location
#
# Dev loop (script/run_make.bat, script/run_make.sh, or manual cmake):
# the Ruby loader (lib/dxruby_gl.rb) looks for the library next to the
# extension sources, so write it there for every configuration. This keeps
# the edit-build-run loop free of any install step.
#
# Gem install (RubyGems CmakeBuilder via `extensions` in dxruby_gl.gemspec):
# RubyGems passes -DCMAKE_LIBRARY/RUNTIME_OUTPUT_DIRECTORY pointing into
# the gem's extension dir - respect those and do NOT override them here.
# ----------------------------------------------------------------------------

if(CMAKE_LIBRARY_OUTPUT_DIRECTORY OR CMAKE_RUNTIME_OUTPUT_DIRECTORY)
  # Called by RubyGems - output dirs are already set via -D flags.
else()
  set_target_properties(dxruby_gl PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}")
  foreach(cfg DEBUG RELEASE RELWITHDEBINFO MINSIZEREL)
    set_target_properties(dxruby_gl PROPERTIES
      RUNTIME_OUTPUT_DIRECTORY_${cfg} "${CMAKE_CURRENT_SOURCE_DIR}"
      LIBRARY_OUTPUT_DIRECTORY_${cfg} "${CMAKE_CURRENT_SOURCE_DIR}"
      ARCHIVE_OUTPUT_DIRECTORY_${cfg} "${CMAKE_CURRENT_SOURCE_DIR}")
  endforeach()
endif()

# ----------------------------------------------------------------------------
# Install rules
#
# Used by `cmake --install` / `make install` style flows. The gem install
# flow (ext/dxruby_gl/extconf.rb) locates the built library itself, so these
# rules are a fallback, not the primary path.
# ----------------------------------------------------------------------------

include(GNUInstallDirs)
install(TARGETS dxruby_gl
  RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}"
  LIBRARY DESTINATION "${CMAKE_INSTALL_LIBDIR}"
  ARCHIVE DESTINATION "${CMAKE_INSTALL_LIBDIR}")
