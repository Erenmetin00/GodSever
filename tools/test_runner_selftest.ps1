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
$linter = @('-FrameDataScript', "$Folder/linter.gd")
$scenario = @('-ScenarioFolder', $Folder, '-ScenarioProcesses', '2')

function Get-Linter([string]$Result, [int]$Exit) {
    $errors = if ($Result.Contains('errors=0')) { '' } else { "`tprint(`"FRAMEDATA ERROR planted`")`n" }
    "extends SceneTree`n`n`nfunc _init() -> void:`n$errors`tprint(`"FRAMEDATA RESULT $Result`")`n`tquit($Exit)`n"
}

function Get-Scenario([string]$Runs, [string]$Hash) {
    $good.Replace('assert_true(true)', "assert_true(true)`n`tprint(`"SCENARIO EVENTS runs=$Runs events=20 hash=`" + $Hash)")
}

function Get-Coverage([string]$Numbers) {
    @{ 'test_a.gd' = $good + "`n`nfunc after_all() -> void:`n`tprint(`"COVERAGE planted $Numbers`")`n" }
}
$split = "$Folder#1/2,$Folder#2/2"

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
    @{ Name = 'frame data fine'; Expect = 0; Suite = 'framedata'; Extra = $linter
        Files = @{ 'linter.gd' = Get-Linter 'actions=10 errors=0 warnings=1' 0 } }
    @{ Name = 'frame data error'; Expect = 1; Says = 'FRAMEDATA ERROR planted'; Suite = 'framedata'; Extra = $linter
        Files = @{ 'linter.gd' = Get-Linter 'actions=10 errors=1 warnings=0' 1 } }
    @{ Name = 'frame data exit 0'; Expect = 1; Says = 'errors=1'; Suite = 'framedata'; Extra = $linter
        Files = @{ 'linter.gd' = Get-Linter 'actions=10 errors=1 warnings=0' 0 } }
    @{ Name = 'frame data empty'; Expect = 1; Says = 'no action was checked'; Suite = 'framedata'; Extra = $linter
        Files = @{ 'linter.gd' = Get-Linter 'actions=0 errors=0 warnings=0' 0 } }
    @{ Name = 'no frame data linter'; Expect = 1; Says = 'missing script'; Suite = 'framedata'; Extra = $linter; Files = @{} }
    @{ Name = 'same events'; Expect = 0; Says = '100 identical runs'; Suite = 'scenarios'; Extra = $scenario
        Files = @{ 'test_a.gd' = Get-Scenario '50' '"abc"' } }
    @{ Name = 'other events'; Expect = 1; Says = 'processes disagree'; Suite = 'scenarios'; Extra = $scenario
        Files = @{ 'test_a.gd' = Get-Scenario '50' '"abc" + OS.get_environment("GODSEVER_SHARD").left(1)' } }
    @{ Name = 'too few runs'; Expect = 1; Says = 'only 98 of 100'; Suite = 'scenarios'; Extra = $scenario
        Files = @{ 'test_a.gd' = Get-Scenario '49' '"abc"' } }
    @{ Name = 'no report of runs'; Expect = 1; Says = 'reported no runs'; Suite = 'scenarios'; Extra = $scenario
        Files = @{ 'test_a.gd' = $good } }
    @{ Name = 'all cases covered'; Expect = 0; Says = '20 of 20 cases'; Suite = $split; Files = Get-Coverage 'checked=10 waiting=0 of=20' }
    @{ Name = 'cases missing'; Expect = 1; Says = '18 of 20 cases'; Suite = $split; Files = Get-Coverage 'checked=9 waiting=0 of=20' }
    @{ Name = 'cases waiting'; Expect = 1; Says = '2 cases wait'; Suite = $split; Files = Get-Coverage 'checked=9 waiting=1 of=20' }
    @{ Name = 'no coverage told'; Expect = 1; Says = 'reported no coverage'; Suite = $split; Files = @{ 'test_a.gd' = $good } }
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
        $suite = if ($case.ContainsKey('Suite')) { $case.Suite } else { $Folder }
        $output = (& $Pwsh -NoProfile -File $Runner -Godot $Godot -Suites $suite -SkipImport @extra | Out-String)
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
