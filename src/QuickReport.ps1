# DevEnvChecker Pro v4.0 - Instant Standalone HTML Report
$ErrorActionPreference = "SilentlyContinue"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $ScriptDir "Core.ps1")
Initialize-DevChecker

Write-Host "  Scanning 200+ developer tools & generating Persian HTML Report..." -ForegroundColor Cyan
$tools = Run-FullScan
$diag  = Get-SystemDiagnostics
$path  = Export-StandaloneHtmlReport -ScanResults $tools -Diagnostics $diag
Write-Host "  Report ready: $path" -ForegroundColor Green
Start-Process $path
