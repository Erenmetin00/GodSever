#Requires -Version 7.0
<#
.SYNOPSIS
Runs the linter and all automated tests. Exit code 0 only if everything really ran and passed.

.DESCRIPTION
GUT alone is not enough: it exits with 0 when a test script does not parse, when nothing
ran, and when tests are pending. This runner reads the log and the JUnit file as well.

.EXAMPLE
pwsh tools/run_tests.ps1
pwsh tools/run_tests.ps1 -Suites unit,acceptance
pwsh tools/run_tests.ps1 -SelfTest
#>
param(
    [string]$Godot = $(if ($env:GODOT_BIN) { $env:GODOT_BIN } else { 'D:\Tools\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe' }),
    # lint, unit, integration, acceptance, or a folder such as tests/unit/input
    [string[]]$Suites = @('lint', 'unit', 'integration', 'acceptance'),
    [switch]$AllowPending,
    [switch]$SkipImport,
    [int]$TimeoutSeconds = 120,
    # Proves with planted mistakes that this runner turns red.
    [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$Root = Split-Path -Parent $PSScriptRoot
$Reports = Join-Path $Root 'reports'

function Assert-Godot {
    if ($Godot.Contains(' ')) {
        throw "The Godot path contains a space: '$Godot'. The console executable then fails with error 193. Use a path without spaces."
    }
    if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
        throw "Godot not found: '$Godot'. Pass -Godot <path> or set GODOT_BIN."
    }
}

function Start-Godot([string]$Name, [string[]]$Arguments) {
    $info = [System.Diagnostics.ProcessStartInfo]::new($Godot)
    # ArgumentList quotes every argument itself; the project path contains a space.
    foreach ($argument in @('--headless', '--path', $Root) + $Arguments) { $info.ArgumentList.Add($argument) }
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $process = [System.Diagnostics.Process]::Start($info)
    [pscustomobject]@{
        Name = $Name; Process = $process; Clock = [System.Diagnostics.Stopwatch]::StartNew(); TimedOut = $false
        Out = $process.StandardOutput.ReadToEndAsync(); Err = $process.StandardError.ReadToEndAsync()
    }
}

function Wait-Godot($Run) {
    $left = [Math]::Max(0, $TimeoutSeconds * 1000 - $Run.Clock.ElapsedMilliseconds)
    if (-not $Run.Process.WaitForExit([int]$left)) {
        $Run.TimedOut = $true
        # The console executable starts the real one as a child, so the whole tree has to go.
        $Run.Process.Kill($true)
        $Run.Process.WaitForExit(5000) | Out-Null
    }
    [void][System.Threading.Tasks.Task]::WaitAll(@($Run.Out, $Run.Err), 5000)
    $text = ''
    foreach ($stream in $Run.Out, $Run.Err) { if ($stream.IsCompletedSuccessfully) { $text += $stream.Result } }
    $log = Join-Path $Reports "$($Run.Name).log"
    Set-Content -LiteralPath $log -Value $text -Encoding utf8
    [pscustomobject]@{
        Name = $Run.Name; Text = $text; Log = $log; TimedOut = $Run.TimedOut
        Exit = $(if ($Run.TimedOut) { -1 } else { $Run.Process.ExitCode })
        Seconds = [Math]::Round(($Run.Process.ExitTime - $Run.Process.StartTime).TotalSeconds, 1)
    }
}

function Get-Total([string]$Text, [string]$Label) {
    $match = [regex]::Match($Text, "(?m)^$([regex]::Escape($Label))\s+(\d+)")
    if ($match.Success) { [int]$match.Groups[1].Value } else { 0 }
}

function Get-CommonProblems($Result) {
    if ($Result.TimedOut) { "stopped after $TimeoutSeconds s" }
    elseif ($Result.Exit -ne 0) { "exit code $($Result.Exit)" }
    $broken = [regex]::Matches($Result.Text, '(?m)^.*(?:Parse Error|SCRIPT ERROR).*$')
    if ($broken.Count -gt 0) { "$($broken.Count) script errors, first: $($broken[0].Value.Trim())" }
}

function Get-TestFolder([string]$Suite) {
    if ($Suite.Contains('/')) { $Suite } else { "tests/$Suite" }
}

function Get-JUnitPath([string]$Suite) { Join-Path $Reports "$($Suite.Replace('/', '_')).xml" }

function Get-SuiteProblems([string]$Suite, $Result) {
    $folder = Join-Path $Root (Get-TestFolder $Suite)
    $files = @()
    if (Test-Path -LiteralPath $folder) {
        $files = @(Get-ChildItem -LiteralPath $folder -Recurse -File -Filter 'test_*.gd' | ForEach-Object {
                [System.IO.Path]::GetRelativePath($Root, $_.FullName).Replace('\', '/') })
    }
    $ran = @()
    $failed = @()
    $junit = Get-JUnitPath $Suite
    if (Test-Path -LiteralPath $junit) {
        [xml]$xml = Get-Content -LiteralPath $junit -Raw -Encoding utf8
        # Inner test classes appear as "file.gd.ClassName" and count for their file.
        $ran = @($xml.SelectNodes('//testsuite') | ForEach-Object { $_.GetAttribute('name') -replace '(\.gd)\..*$', '$1' } | Sort-Object -Unique)
        $failed = @($xml.SelectNodes('//testcase[@status="fail"]') | ForEach-Object { "$($_.GetAttribute('classname')) :: $($_.GetAttribute('name'))" })
    }
    else { 'GUT did not finish: no result file' }
    $missing = @($files | Where-Object { $_ -notin $ran })
    if ($missing.Count -gt 0) { "$($ran.Count) of $($files.Count) test files ran, missing: $($missing -join ', ')" }
    if ((Get-Total $Result.Text 'Tests') -eq 0) { 'no tests ran' }
    if ($failed.Count -gt 0) { "$($failed.Count) failed tests:"; $failed | ForEach-Object { "    $_" } }
    $pending = Get-Total $Result.Text 'Risky/Pending'
    if ($pending -gt 0 -and -not $AllowPending) { "$pending pending or assertion-free tests" }
}

function Show-Result($Result, [string]$Details, [string[]]$Problems) {
    $good = $Problems.Count -eq 0
    $color = if ($good) { 'Green' } else { 'Red' }
    Write-Host ('{0,-4} {1,-14} {2,6:n1} s  {3}' -f $(if ($good) { 'PASS' } else { 'FAIL' }), $Result.Name, $Result.Seconds, $Details) -ForegroundColor $color
    foreach ($problem in $Problems) { Write-Host "       $problem" }
    if (-not $good) { Write-Host "       log: $($Result.Log)" }
}

function Get-GodotArguments([string]$Suite) {
    if ($Suite -eq 'lint') { return @('-s', 'tools/lint_project.gd') }
    # Simulated time: one frame is always 1/60 s, so tests run as fast as the CPU allows.
    @('--fixed-fps', '60', '-s', 'addons/gut/gut_cmdln.gd', "-gdir=res://$(Get-TestFolder $Suite)", '-ginclude_subdirs', '-gexit',
        '-gdisable_colors', '-gconfig=', '-gpre_run_script=res://tools/gut_pre_run.gd', "-gjunit_xml_file=$(Get-JUnitPath $Suite)")
}

function Complete-Suite([string]$Suite, $Run) {
    $result = Wait-Godot $Run
    $problems = @(Get-CommonProblems $result)
    if ($Suite -eq 'lint') {
        $details = [regex]::Match($result.Text, 'LINT RESULT (.*)').Groups[1].Value.Trim()
        if (-not $details) { $problems += 'the linter did not finish' }
        $problems += @([regex]::Matches($result.Text, '(?m)^LINT (?:ERROR|WARNING) .*$') | Where-Object {
                $_.Value.StartsWith('LINT ERROR') } | ForEach-Object { $_.Value.Trim() })
    }
    else {
        $problems += @(Get-SuiteProblems $Suite $result)
        $details = '{0} scripts, {1} tests, {2} passed, {3} pending, GUT exit {4}' -f (Get-Total $result.Text 'Scripts'),
            (Get-Total $result.Text 'Tests'), (Get-Total $result.Text 'Passing Tests'), (Get-Total $result.Text 'Risky/Pending'), $result.Exit
        $ignored = [regex]::Matches($result.Text, 'exceeded the maximum number of jobs').Count
        if ($ignored -gt 0) { $details += ', Jolt job warning ignored' }
    }
    Show-Result $result $details $problems
    $problems.Count -eq 0
}

function Invoke-Import {
    $result = Wait-Godot (Start-Godot 'import' @('--import'))
    $problems = @(Get-CommonProblems $result)
    Show-Result $result '' $problems
    $problems.Count -eq 0
}

function Invoke-Suites {
    New-Item -ItemType Directory -Force -Path $Reports | Out-Null
    $green = $true
    if (-not $SkipImport) { $green = Invoke-Import }
    foreach ($suite in $Suites) { Remove-Item -LiteralPath (Get-JUnitPath $suite) -Force -ErrorAction Ignore }
    $runs = [ordered]@{}
    try {
        foreach ($suite in $Suites) { $runs[$suite] = Start-Godot $suite.Replace('/', '_') (Get-GodotArguments $suite) }
        foreach ($suite in $Suites) { $green = (Complete-Suite $suite $runs[$suite]) -and $green }
    }
    finally {
        # Also reached with Ctrl+C. Only processes from this run are stopped.
        foreach ($run in $runs.Values) { if (-not $run.Process.HasExited) { $run.Process.Kill($true) } }
    }
    $green
}

Assert-Godot
if ($SelfTest) {
    & (Join-Path $PSScriptRoot 'test_runner_selftest.ps1') -Godot $Godot
    exit $LASTEXITCODE
}
# "pwsh -File" passes "a,b" as one string.
$Suites = @($Suites | ForEach-Object { $_.Split(',') } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ })
$total = [System.Diagnostics.Stopwatch]::StartNew()
$allGreen = Invoke-Suites
$verdict = if ($allGreen) { 'ALL GREEN' } else { 'NOT GREEN' }
Write-Host ('{0} after {1:n1} s' -f $verdict, $total.Elapsed.TotalSeconds)
exit $(if ($allGreen) { 0 } else { 1 })
