# Lets Godot build APKs with the Android SDK already installed on this PC.
# Reads that SDK in place: nothing in it is copied, linked or changed.
# Godot refuses to export without certain SDK folders, so .tools\android has empty
# ones, plus an apksigner that calls the real one. Its adb.exe is an empty file, so
# Godot can never start adb.
#
#   tools\setup-android.ps1 -AndroidSdk x   use the SDK in this folder instead
param([string]$AndroidSdk = "$env:LOCALAPPDATA\Android\Sdk")
$ErrorActionPreference = 'Stop'

$gitDir = git -C $PSScriptRoot rev-parse --path-format=absolute --git-common-dir
if ($LASTEXITCODE -ne 0) { throw 'Run this from a plan-attack checkout.' }
$android = Join-Path (Split-Path $gitDir) '.tools\android'

$apksigner = Get-ChildItem "$AndroidSdk\build-tools\36.*\apksigner.bat" -ErrorAction SilentlyContinue | Select-Object -Last 1
if (-not $apksigner) { throw "No build-tools 36 in $AndroidSdk. Install it with Android Studio, then run this again." }

foreach ($dir in 'platform-tools', 'build-tools\36.1.0', 'platforms\android-36', 'cmdline-tools\latest') {
    New-Item -ItemType Directory -Force (Join-Path $android $dir) | Out-Null
}
New-Item -ItemType File -Force "$android\platform-tools\adb.exe" | Out-Null
Set-Content "$android\build-tools\36.1.0\apksigner.bat" "@call `"$($apksigner.FullName)`" %*" -Encoding Ascii
Write-Host "android: APKs will be signed with $($apksigner.FullName)"
