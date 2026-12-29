#Requires -Version 7.0
<#
.SYNOPSIS
Plants mistakes in a temporary test folder and checks that run_tests.ps1 turns red for each.
Start it with: pwsh tools/run_tests.ps1 -SelfTest
#>
param([Parameter(Mandatory)][string]$Godot)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$Root = Split-Path -Parent $PSScriptRoot
$Runner = Join-Path $PSScriptRoot 'run_tests.ps1'
$Folder = 'tests/selftest_tmp'
$FullFolder = Join-Path $Root $Folder
$Pwsh = (Get-Process -Id $PID).Path

$good = "extends GutTest`n`n`nfunc test_good() -> void:`n`tassert_true(true)`n"
$cases = @(
    @{ Name = 'passing test'; Expect = 0; Files = @{ 'test_a.gd' = $good } }
    @{ Name = 'failing test'; Expect = 1; Says = 'failed tests'
        Files = @{ 'test_a.gd' = $good; 'test_b.gd' = $good.Replace('assert_true(true)', 'assert_true(false)') } }
    @{ Name = 'parse error'; Expect = 1; Says = 'missing: tests/selftest_tmp/test_b.gd'
        Files = @{ 'test_a.gd' = $good; 'test_b.gd' = $good.Replace('assert_true(true)', 'this is no code') } }
    @{ Name = 'pending test'; Expect = 1; Says = 'pending'
        Files = @{ 'test_a.gd' = $good; 'test_b.gd' = $good.Replace('assert_true(true)', 'pending("later")') } }
    @{ Name = 'pending allowed'; Expect = 0; Extra = @('-AllowPending')
        Files = @{ 'test_a.gd' = $good; 'test_b.gd' = $good.Replace('assert_true(true)', 'pending("later")') } }
    @{ Name = 'script error'; Expect = 1; Says = 'script errors'
        Files = @{ 'test_a.gd' = $good.Replace('assert_true(true)', "assert_true(true)`n`tvar n: Node = null`n`tn.get_name()") } }
    @{ Name = 'no tests'; Expect = 1; Says = 'no tests ran'; Files = @{} }
    @{ Name = 'endless loop'; Expect = 1; Says = 'stopped after'; Extra = @('-TimeoutSeconds', '8')
        Files = @{ 'test_a.gd' = $good.Replace('assert_true(true)', "while true:`n`t`tpass") } }
)

$wrong = 0
try {
    foreach ($case in $cases) {
        Remove-Item -LiteralPath $FullFolder -Recurse -Force -ErrorAction Ignore
        New-Item -ItemType Directory -Force -Path $FullFolder | Out-Null
        foreach ($file in $case.Files.Keys) {
            Set-Content -LiteralPath (Join-Path $FullFolder $file) -Value $case.Files[$file] -NoNewline -Encoding utf8NoBOM
        }
        $extra = @(if ($case.ContainsKey('Extra')) { $case.Extra })
        $output = (& $Pwsh -NoProfile -File $Runner -Godot $Godot -Suites $Folder -SkipImport @extra | Out-String)
        $code = $LASTEXITCODE
        $correct = $code -eq $case.Expect -and (-not $case.ContainsKey('Says') -or $output.Contains($case.Says))
        if (-not $correct) { $wrong++ }
        Write-Host ('=== {0} {1}: runner exit {2}, expected {3}' -f $(if ($correct) { 'OK   ' } else { 'WRONG' }), $case.Name, $code, $case.Expect)
        Write-Host $output.TrimEnd()
    }
}
finally {
    Remove-Item -LiteralPath $FullFolder -Recurse -Force -ErrorAction Ignore
}
Write-Host ('SELF TEST: {0} of {1} cases correct' -f ($cases.Count - $wrong), $cases.Count)
exit $(if ($wrong -eq 0) { 0 } else { 1 })
