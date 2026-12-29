#Requires -Version 7
# Exports a release build and proves that the shaders were baked.
# A headless export skips the shader baker without any warning, so this one opens a window for a moment.
param(
    [ValidateSet('Windows Desktop', 'Benchmark')][string]$Preset = 'Windows Desktop',
    [string]$Godot = $(if ($env:GODOT_BIN) { $env:GODOT_BIN } else { 'D:\Tools\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe' })
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$target = if ($Preset -eq 'Benchmark') { "$root\build\bench\bench.exe" } else { "$root\build\windows\godsever.exe" }
if (-not (Test-Path $Godot)) { Write-Host "Godot not found: $Godot"; exit 1 }
New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
$started = Get-Date
$log = & $Godot --path $root --export-release $Preset $target 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { Write-Host $log; Write-Host "FAIL export exit code $LASTEXITCODE"; exit 1 }
$pack = [IO.Path]::ChangeExtension($target, '.pck')
if (-not (Test-Path $pack) -or (Get-Item $pack).LastWriteTime -lt $started) { Write-Host 'FAIL no new .pck was written'; exit 1 }
$content = [Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes($pack))
if (-not $content.Contains('.godot/shader_cache/')) { Write-Host 'FAIL no baked shaders in the .pck'; exit 1 }
Write-Host ("PASS {0}: {1:N1} MB pack, shaders baked" -f $target, ((Get-Item $pack).Length / 1MB))
