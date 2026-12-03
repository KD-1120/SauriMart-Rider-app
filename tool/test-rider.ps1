param([string[]] $TestPath)
$ErrorActionPreference = 'Stop'
$flutterLauncher = (Get-Command flutter -CommandType Application | Select-Object -First 1).Source
$env:FLUTTER_ROOT = Split-Path (Split-Path $flutterLauncher)
$dart = Join-Path $env:FLUTTER_ROOT 'bin/cache/dart-sdk/bin/dart.exe'
$tool = Join-Path $env:FLUTTER_ROOT 'bin/cache/flutter_tools.snapshot'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    & $dart $tool --suppress-analytics pub get --offline
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & $dart $tool --suppress-analytics test --no-pub @TestPath
    exit $LASTEXITCODE
} finally {
    Pop-Location
}

