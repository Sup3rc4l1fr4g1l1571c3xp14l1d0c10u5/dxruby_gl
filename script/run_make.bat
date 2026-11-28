@echo off
rem run_make.bat - CMake build for dxruby_gl (Windows, repository root)
rem The DLL is written to ext\dxruby_gl\ (see ext\dxruby_gl\CMakeLists.txt).
rem Toolchain: MinGW-gcc first, MSVC (NMake) fallback.

setlocal

rem --- cmake: prefer PATH; fall back to the official installer location.
where cmake >nul 2>nul
if errorlevel 1 if exist "%ProgramFiles%\CMake\bin\cmake.exe" set "PATH=%ProgramFiles%\CMake\bin;%PATH%"
where cmake >nul 2>nul
if errorlevel 1 (
  echo [run_make] ERROR: cmake not found. Install CMake 3.16+ and put it on PATH.
  exit /b 1
)

rem --- MinGW: RubyInstaller ships MSYS2 (gcc + mingw32-make) next to ruby,
rem --- but its bin dirs are usually not on the Windows PATH. Prepend them so
rem --- the Ruby-paired toolchain wins over any other gcc on PATH (gem
rem --- install gets the same pairing from RubyGems' MSYS/MINGW enhancement).
set "RUBY_EXE="
for /f "delims=" %%R in ('where ruby 2^>nul') do if not defined RUBY_EXE set "RUBY_EXE=%%R"
set "RUBY_BINDIR="
if defined RUBY_EXE for %%D in ("%RUBY_EXE%") do set "RUBY_BINDIR=%%~dpD"
if defined RUBY_BINDIR (
  if exist "%RUBY_BINDIR%..\msys64\ucrt64\bin\gcc.exe" set "PATH=%RUBY_BINDIR%..\msys64\ucrt64\bin;%RUBY_BINDIR%..\msys64\usr\bin;%PATH%"
)

set SRC_DIR=%~dp0..\ext\dxruby_gl
set BUILD_DIR=%~dp0..\ext\dxruby_gl\build

rem --- Toolchain selection: MinGW first.
where gcc >nul 2>nul
if errorlevel 1 goto :msvc
where mingw32-make >nul 2>nul
if not errorlevel 1 goto :mingw
where make >nul 2>nul
if not errorlevel 1 goto :mingw
goto :msvc

:mingw
echo [run_make] toolchain: MinGW-gcc
cmake -S "%SRC_DIR%" -B "%BUILD_DIR%" -G "MinGW Makefiles" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5
if errorlevel 1 exit /b 1
cmake --build "%BUILD_DIR%"
if errorlevel 1 exit /b 1
goto :end

:msvc
rem --- MSVC fallback: run from a "x64 Native Tools Command Prompt" so that
rem --- cl / nmake are on PATH.

:nmake
where cl >nul 2>nul
if errorlevel 1 (
  echo [run_make] ERROR: no compiler found. Need MinGW gcc + make (ridk install^) or MSVC (Native Tools prompt^).
  exit /b 1
)
echo [run_make] toolchain: MSVC (NMake)
cmake -S "%SRC_DIR%" -B "%BUILD_DIR%" -G "NMake Makefiles" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5
if errorlevel 1 exit /b 1
cmake --build "%BUILD_DIR%"
if errorlevel 1 exit /b 1

:end
endlocal
