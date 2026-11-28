@echo off
rem run_sample.bat - DXRuby サンプル実行スクリプト
rem 使い方: run_sample.bat <script_path>（リポジトリルートから実行）

setlocal

set SCRIPT=%~f1
set WORK_DIR=%~dp1
set LIB_DIR=%~dp0..\lib

rem 実行
pushd %WORK_DIR%
ruby -I "%LIB_DIR%" %SCRIPT%
popd

endlocal
