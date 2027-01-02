param(
  [string]$FlutterBin = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if (-not $FlutterBin) {
  $cmd = Get-Command flutter -ErrorAction SilentlyContinue
  if ($cmd) {
    $FlutterBin = $cmd.Source
  } else {
    $candidates = @(
      'C:\tmp\drive-ledger-flutter-sdk\bin\flutter.bat',
      'C:\src\flutter\bin\flutter.bat',
      'C:\flutter\bin\flutter.bat'
    )
    $FlutterBin = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
  }
}
if (-not $FlutterBin) {
  throw 'Unable to locate flutter executable. Pass -FlutterBin <path>.'
}
$DartBin = Join-Path (Split-Path -Parent $FlutterBin) 'dart.bat'

Write-Host '==> [1/5] Static preflight guardrails'
& $DartBin run tool/lint_guardrails.dart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host '==> [2/5] Web renderer lint'
& $DartBin run tool/lint_web_renderer.dart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host '==> [3/5] Flutter static analyzer'
& $FlutterBin analyze
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host '==> [4/5] Flutter test suite'
& $FlutterBin test
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host '==> [5/5] Sync server Node test suite'
Push-Location (Join-Path $root 'server')
try {
  node --test *.test.mjs
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
  Pop-Location
}

Write-Host 'ALL CHECKS PASSED.'
