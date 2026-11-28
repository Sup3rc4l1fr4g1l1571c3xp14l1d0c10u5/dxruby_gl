@echo off
rem fetch_vendor.bat - checkout pinned vendored dependencies (Windows)
rem glad is committed to the repo; everything else is fetched here.
rem Idempotent: existing directories are left untouched.
rem Equivalent of script/fetch_vendor.sh for macOS/Linux.

setlocal

set VENDOR_DIR=%~dp0..\ext\dxruby_gl\vendor

where git >nul 2>nul
if errorlevel 1 (
  echo [fetch_vendor] ERROR: git not found on PATH.
  exit /b 1
)

call :fetch "https://github.com/glfw/glfw.git" "glfw-3.5.1" "3.5.1"
if errorlevel 1 exit /b 1
call :fetch "https://github.com/datenwolf/linmath.h.git" "linmath" "3eef82841046507e16a0f6194a61cee2eadd34b3"
if errorlevel 1 exit /b 1
call :fetch "https://github.com/mackron/miniaudio.git" "miniaudio-0.11.25" "0.11.25"
if errorlevel 1 exit /b 1
call :fetch "https://github.com/nothings/stb.git" "stb-master" "2c980bb59875b0d32144a71867fbdebb2f77cd20"
if errorlevel 1 exit /b 1
call :fetch "https://github.com/btzy/nativefiledialog-extended.git" "nativefiledialog-extended-1.3.0" "5381ddbf0b33d3b7b4c5679b0e796d77848a158d"
if errorlevel 1 exit /b 1

echo [fetch_vendor] done.
exit /b 0

:fetch
if exist "%VENDOR_DIR%\%~2" (
  echo [fetch_vendor] skip: %~2 (already exists^)
  exit /b 0
)
echo [fetch_vendor] fetch: %~2 (%~3)
rem Shallow fetch of just the pinned ref, in a temp dir so an interrupted
rem fetch is not mistaken for a finished one on the next run.
set "TMP_DIR=%VENDOR_DIR%\%~2.tmp"
if exist "%TMP_DIR%" rmdir /s /q "%TMP_DIR%"
git init --quiet "%TMP_DIR%"
if errorlevel 1 exit /b 1
git -C "%TMP_DIR%" remote add origin %~1
if errorlevel 1 exit /b 1
git -C "%TMP_DIR%" fetch --quiet --depth 1 origin %~3
if errorlevel 1 exit /b 1
git -C "%TMP_DIR%" checkout --quiet FETCH_HEAD
if errorlevel 1 exit /b 1
git -C "%TMP_DIR%" rev-parse HEAD
move "%TMP_DIR%" "%VENDOR_DIR%\%~2" >nul
if errorlevel 1 exit /b 1
exit /b 0
