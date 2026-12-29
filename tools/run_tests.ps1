#Requires -Version 7.0
<#
.SYNOPSIS
Runs the linters and all automated tests. Exit code 0 only if everything really ran and passed.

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
    # lint, framedata, unit, integration, acceptance, scenarios, or a folder such as tests/unit/input
    [string[]]$Suites = @('lint', 'framedata', 'unit', 'integration', 'acceptance', 'scenarios'),
    [switch]$AllowPending,
    [switch]$SkipImport,
    [int]$TimeoutSeconds = 120,
    # The 100 replays of the scenarios are split over this many processes.
    [ValidateRange(1, 8)][int]$ScenarioProcesses = 4,
    # At most this many processes at once, 0 = no limit. For long searches next to other work.
    [ValidateRange(0, 64)][int]$MaxProcesses = 0,
    # Only the self test uses other values for these two.
    [string]$FrameDataScript = 'tools/lint_frame_data.gd',
    [string]$ScenarioFolder = 'tests/scenarios',
    # Proves with planted mistakes that this runner turns red.
    [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$Root = Split-Path -Parent $PSScriptRoot
$Reports = Join-Path $Root 'reports'
$ScenarioRuns = 100
# Suites whose folders run in processes of their own.
$SplitSuites = 'acceptance', 'integration'
# Folders of tests/acceptance whose cases are split over several processes. Each process prints a COVERAGE line,
# and together they must have checked everything.
$Shards = @{ cancels = 3; juggles = 4; juggle_loops = 3 }
if ($env:GODSEVER_JUGGLES -eq 'deep') { $Shards.juggles = 8 }

function Assert-Godot {
    if ($Godot.Contains(' ')) {
        throw "The Godot path contains a space: '$Godot'. The console executable then fails with error 193. Use a path without spaces."
    }
    if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
        throw "Godot not found: '$Godot'. Pass -Godot <path> or set GODOT_BIN."
    }
}

function Start-Godot([string]$Name, [string[]]$Arguments, [string]$Shard = '') {
    $info = [System.Diagnostics.ProcessStartInfo]::new($Godot)
    # ArgumentList quotes every argument itself; the project path contains a space.
    foreach ($argument in @('--headless', '--path', $Root) + $Arguments) { $info.ArgumentList.Add($argument) }
    $info.Environment['GODSEVER_SHARD'] = $Shard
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

# Waits until one more process may start. A process that hangs must not block the queue for ever.
function Wait-ForRoom($Runs) {
    while ($MaxProcesses -gt 0) {
        $alive = @($Runs | Where-Object { -not $_.Process.HasExited })
        if ($alive.Count -lt $MaxProcesses) { return }
        foreach ($run in $alive | Where-Object { $_.Clock.Elapsed.TotalSeconds -gt $TimeoutSeconds }) {
            $run.TimedOut = $true
            $run.Process.Kill($true)
        }
        Start-Sleep -Milliseconds 200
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
    if ($Suite -match '^scenarios#') { return $ScenarioFolder }
    $folder = $Suite -replace '#.*$', ''
    if ($folder.Contains('/')) { $folder } else { "tests/$folder" }
}

# One job per process. Folders below tests/acceptance and tests/integration get their own, found by themselves so that
# none is forgotten.
function Get-Jobs([string]$Suite) {
    if ($Suite -eq 'scenarios') { return @(1..$ScenarioProcesses | ForEach-Object { "scenarios#$_/$ScenarioProcesses" }) }
    if ($Suite -notin $SplitSuites) { return @(Split-Suite $Suite) }
    $folder = Join-Path $Root "tests/$Suite"
    $children = @(Get-ChildItem -LiteralPath $folder -Directory | Where-Object {
            Get-ChildItem -LiteralPath $_.FullName -Recurse -File -Filter 'test_*.gd' })
    $own = @(Get-ChildItem -LiteralPath $folder -File -Filter 'test_*.gd')
    @(if ($own -or -not $children) { $Suite }) + @($children | ForEach-Object { Split-Suite "tests/$Suite/$($_.Name)" })
}

function Split-Suite([string]$Suite) {
    $count = $Shards["$($Suite -replace '^tests/acceptance/', '')"]
    if (-not $count) { return $Suite }
    1..$count | ForEach-Object { "$Suite#$_/$count" }
}

# File and display name. "scenarios#2/4" is the second of four processes.
function Get-SafeName([string]$Suite) { ($Suite -replace '#(\d+)/\d+$', '_$1').Replace('/', '_') }

function Get-JUnitPath([string]$Suite) { Join-Path $Reports "$(Get-SafeName $Suite).xml" }

function Get-SuiteProblems([string]$Suite, $Result) {
    $folder = Join-Path $Root (Get-TestFolder $Suite)
    $files = @()
    if (Test-Path -LiteralPath $folder) {
        $files = @(Get-ChildItem -LiteralPath $folder -Recurse:($Suite -notin $SplitSuites) -File -Filter 'test_*.gd' | ForEach-Object {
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

# Reasons of pending tests. They are shown even where pending tests are allowed, so that nobody takes them for passed.
function Show-Pending($Result, [int]$Limit = 4) {
    # The JUnit file keeps only the first reason of a test with many cases.
    $reasons = @([regex]::Matches($Result.Text, '(?m)^\s*\[Pending\]:\s*(.+?)\s*$') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    $reasons | Select-Object -First $Limit | ForEach-Object { Write-Host "       PENDING $_" -ForegroundColor Yellow }
    if ($reasons.Count -gt $Limit) { Write-Host "       PENDING and $($reasons.Count - $Limit) more, see $($Result.Log)" -ForegroundColor Yellow }
}

function Show-Result($Result, [string]$Details, [string[]]$Problems) {
    $good = $Problems.Count -eq 0
    $color = if ($good) { 'Green' } else { 'Red' }
    Write-Host ('{0,-4} {1,-23} {2,6:n1} s  {3}' -f $(if ($good) { 'PASS' } else { 'FAIL' }), $Result.Name, $Result.Seconds, $Details) -ForegroundColor $color
    foreach ($problem in $Problems) { Write-Host "       $problem" }
    if (-not $good) { Write-Host "       log: $($Result.Log)" }
}

function Get-GodotArguments([string]$Suite) {
    if ($Suite -eq 'lint') { return @('-s', 'tools/lint_project.gd') }
    if ($Suite -eq 'framedata') { return @('-s', $FrameDataScript) }
    # Simulated time: one frame is always 1/60 s, so tests run as fast as the CPU allows.
    $subfolders = if ($Suite -in $SplitSuites) { @() } else { @('-ginclude_subdirs') }
    @('--fixed-fps', '60', '-s', 'addons/gut/gut_cmdln.gd', "-gdir=res://$(Get-TestFolder $Suite)", '-gexit',
        '-gdisable_colors', '-gconfig=', '-gpre_run_script=res://tools/gut_pre_run.gd', "-gjunit_xml_file=$(Get-JUnitPath $Suite)") + $subfolders
}

function Get-LintDetails([string]$Suite, $Result) {
    $label = @{ lint = 'LINT'; framedata = 'FRAMEDATA' }[$Suite]
    $details = [regex]::Match($Result.Text, "(?m)^$label RESULT (.*)$").Groups[1].Value.Trim()
    if (-not $details) { "$label linter did not finish" }
    # A linter that found nothing to check has proven nothing.
    if ($Suite -eq 'framedata' -and $details -match '\bactions=0\b') { 'no action was checked' }
    # Errors must count even if the linter forgets its exit code.
    if ($details -match '\berrors=[1-9]') { $details }
    @([regex]::Matches($Result.Text, "(?m)^$label ERROR .*$") | ForEach-Object { $_.Value.Trim() })
}

function Complete-Suite([string]$Suite, $Run) {
    $result = Wait-Godot $Run
    $problems = @(Get-CommonProblems $result)
    if ($Suite -in 'lint', 'framedata') {
        $details = [regex]::Match($result.Text, 'RESULT (.*)').Groups[1].Value.Trim()
        $problems += @(Get-LintDetails $Suite $result)
    }
    else {
        $problems += @(Get-SuiteProblems $Suite $result)
        $details = '{0} scripts, {1} tests, {2} passed, {3} pending, GUT exit {4}' -f (Get-Total $result.Text 'Scripts'),
            (Get-Total $result.Text 'Tests'), (Get-Total $result.Text 'Passing Tests'), (Get-Total $result.Text 'Risky/Pending'), $result.Exit
        $ignored = [regex]::Matches($result.Text, 'exceeded the maximum number of jobs').Count
        if ($ignored -gt 0) { $details += ', Jolt job warning ignored' }
    }
    Show-Result $result $details $problems
    if ($Suite -notin 'lint', 'framedata') { Show-Pending $result }
    if ($Suite -match '^scenarios#') { $script:ScenarioTexts += $result.Text }
    elseif ($Suite.Contains('#')) { $script:ShardTexts += [pscustomobject]@{ Folder = $Suite -replace '#.*$', ''; Text = $result.Text } }
    $problems.Count -eq 0
}

# Every process made the recording for itself, so equal hashes also prove that processes agree.
function Test-Determinism {
    $processes = $script:ScenarioTexts.Count
    $lines = @($script:ScenarioTexts | ForEach-Object {
            [regex]::Matches($_, 'SCENARIO EVENTS runs=(\d+) events=(\d+) hash=(\w+)(?: fight=(\w+))?') })
    $fights = @($lines | Group-Object { $_.Groups[4].Value })
    if ($fights.Count -eq 0) { return Show-Determinism '' @() $processes }
    $green = $true
    foreach ($fight in $fights) { $green = (Show-Determinism $fight.Name $fight.Group $processes) -and $green }
    $green
}

function Show-Determinism([string]$Fight, $Lines, [int]$Processes) {
    $runs = [int]($Lines | ForEach-Object { [int]$_.Groups[1].Value } | Measure-Object -Sum).Sum
    $hashes = @($Lines | ForEach-Object { $_.Groups[3].Value } | Sort-Object -Unique)
    $problems = @()
    if ($Lines.Count -lt $Processes) { $problems += "$($Processes - $Lines.Count) of $Processes processes reported no runs" }
    if ($runs -lt $ScenarioRuns) { $problems += "only $runs of $ScenarioRuns runs" }
    if ($hashes.Count -gt 1) { $problems += "processes disagree about the events: $($hashes -join ', ')" }
    $events = if ($Lines.Count) { $Lines[0].Groups[2].Value } else { 0 }
    $color = if ($problems.Count) { 'Red' } else { 'Green' }
    Write-Host ('{0,-4} {1,-23}           {2} identical runs in {3} processes, {4} events each' -f $(
            if ($problems.Count) { 'FAIL' } else { 'PASS' }), "determinism $Fight".Trim(), $runs, $Processes, $events) -ForegroundColor $color
    foreach ($problem in $problems) { Write-Host "       $problem" }
    $problems.Count -eq 0
}

# The processes of one folder must together have checked every case, whatever GUT thinks of the tests.
function Test-Coverage {
    $green = $true
    foreach ($group in @($script:ShardTexts | Group-Object Folder)) {
        $found = @($group.Group | ForEach-Object { [regex]::Match($_.Text, 'COVERAGE (\w+) checked=(\d+) waiting=(\d+) of=(\d+)') })
        $good = @($found | Where-Object Success)
        $checked = [int]($good | ForEach-Object { [int]$_.Groups[2].Value } | Measure-Object -Sum).Sum
        $waiting = [int]($good | ForEach-Object { [int]$_.Groups[3].Value } | Measure-Object -Sum).Sum
        $wanted = @($good | ForEach-Object { [int]$_.Groups[4].Value } | Sort-Object -Unique)
        $problems = @()
        if ($good.Count -lt $found.Count) { $problems += "$($found.Count - $good.Count) of $($found.Count) processes reported no coverage" }
        if ($wanted.Count -ne 1) { $problems += "processes disagree about the number of cases: $($wanted -join ', ')" }
        elseif ($checked + $waiting -ne $wanted[0]) { $problems += "$($checked + $waiting) of $($wanted[0]) cases were handled" }
        if ($waiting -gt 0 -and -not $AllowPending) { $problems += "$waiting cases wait for something that does not exist yet" }
        $color = if ($problems.Count) { 'Red' } else { 'Green' }
        Write-Host ('{0,-4} {1,-23}           {2} of {3} cases checked in {4} processes, {5} pending' -f $(
                if ($problems.Count) { 'FAIL' } else { 'PASS' }), "coverage $(Split-Path -Leaf $group.Name)", $checked,
            ($wanted -join '/'), $found.Count, $waiting) -ForegroundColor $color
        foreach ($problem in $problems) { Write-Host "       $problem" }
        $green = $green -and $problems.Count -eq 0
    }
    $green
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
    $jobs = @($Suites | ForEach-Object { Get-Jobs $_ })
    if ('framedata' -in $jobs -and -not (Test-Path -LiteralPath (Join-Path $Root $FrameDataScript))) {
        Write-Host "FAIL framedata               missing script: $FrameDataScript" -ForegroundColor Red
        $jobs = @($jobs | Where-Object { $_ -ne 'framedata' })
        $green = $false
    }
    foreach ($job in $jobs) { Remove-Item -LiteralPath (Get-JUnitPath $job) -Force -ErrorAction Ignore }
    $script:ScenarioTexts = @()
    $script:ShardTexts = @()
    $runs = [ordered]@{}
    try {
        foreach ($job in $jobs) {
            Wait-ForRoom @($runs.Values)
            $shard = if ($job.Contains('#')) { $job.Split('#')[1] } else { '' }
            $runs[$job] = Start-Godot (Get-SafeName $job) (Get-GodotArguments $job) $shard
        }
        foreach ($job in $jobs) { $green = (Complete-Suite $job $runs[$job]) -and $green }
        if ('scenarios' -in $Suites) { $green = (Test-Determinism) -and $green }
        $green = (Test-Coverage) -and $green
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
