# run_sample.ps1 - DXRuby サンプル実行スクリプト（PowerShell版）
# 使い方: .\script\run_sample.ps1 <sample_path>（リポジトリルートから実行）
#
# Shift-JIS ファイルも UTF-8 に変換して実行します。

param([Parameter(Mandatory=$true)][string]$SamplePath)

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$LibDir  = Join-Path $ScriptDir "..\lib"
$Script  = (Resolve-Path $SamplePath).Path
$workdir = Split-Path -Parent (Resolve-Path $SamplePath).Path
$Loader  = Join-Path $ScriptDir "run_sjis.rb"

Start-Job -ScriptBlock {
    Set-Location $using:workdir
    ruby -I $using:LibDir $using:Loader $using:Script
} | Receive-Job -Wait -AutoRemoveJob
