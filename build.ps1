# Builds Eye-Shot for Windows and macOS and runs the network tests first.
# Usage:  .\build.ps1            (tests + both exports)
#         .\build.ps1 -SkipTests
param([switch]$SkipTests)
$ErrorActionPreference = 'Stop'
$root  = $PSScriptRoot
$godot = Join-Path $root '.tools\godot\Godot_v4.7.2-stable_win64_console.exe'
if (-not (Test-Path $godot)) { throw "Godot 4.7.2 not found at $godot" }

# Count the build: the number shows bottom right on the menu, so the exe can be matched to what was announced.
$stampFile = Join-Path $root 'src\core\build_stamp.gd'
$stampText = [IO.File]::ReadAllText($stampFile)
$buildNumber = [int]([regex]::Match($stampText, 'NUMBER := (\d+)').Groups[1].Value) + 1
[IO.File]::WriteAllText($stampFile, ($stampText -replace 'NUMBER := \d+', "NUMBER := $buildNumber"))
Write-Host "BUILD $buildNumber"
& $godot --headless --path $root --import | Out-Null
if (-not $SkipTests) {
    & $godot --headless --path $root --script res://tests/network_test.gd
    if ($LASTEXITCODE -ne 0) { throw 'Network tests failed; not exporting.' }
}
New-Item -ItemType Directory -Force (Join-Path $root 'build\windows'), (Join-Path $root 'build\macos') | Out-Null
& $godot --headless --path $root --export-release 'Windows' | Out-Null
& $godot --headless --path $root --export-release 'macOS'   | Out-Null
Copy-Item (Join-Path $root 'docs\HOW_TO_OPEN_ON_MAC.txt') (Join-Path $root 'build\macos\') -Force
Get-ChildItem (Join-Path $root 'build') -Recurse -File | Select-Object @{n='File';e={$_.FullName.Substring($root.Length+1)}}, @{n='MB';e={[math]::Round($_.Length/1MB,1)}}
