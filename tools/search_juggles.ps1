#Requires -Version 7.0
<#
.SYNOPSIS
Looks much further for endless juggles than the normal test run: every enemy, with and without a wall, in 7 processes.
Takes long; run it alone. Prints one JUGGLES line per case. Exit code 0 only if every case ended without a finding.

.EXAMPLE
pwsh tools/search_juggles.ps1
#>
param([int]$TimeoutMinutes = 90)

$ErrorActionPreference = 'Stop'
$before = $env:GODSEVER_JUGGLES
try {
    $env:GODSEVER_JUGGLES = 'deep'
    & (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $PSScriptRoot 'run_tests.ps1') -Suites tests/acceptance/juggles -TimeoutSeconds ($TimeoutMinutes * 60)
    $code = $LASTEXITCODE
}
finally { $env:GODSEVER_JUGGLES = $before }
$reports = Join-Path (Split-Path -Parent $PSScriptRoot) 'reports'
Get-ChildItem -LiteralPath $reports -Filter 'tests_acceptance_juggles_*.log' |
    Select-String -Pattern '^JUGGLES' | ForEach-Object { $_.Line }
exit $code
