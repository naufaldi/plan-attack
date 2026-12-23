# Installs the pinned Godot and Flutter SDKs into .tools in the main checkout.
# Git worktrees of this repository share that one install.
# Changes nothing outside .tools: no PATH, registry, profile or global SDK edits.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$sdks = @(
    @{
        Name   = 'godot'
        Url    = 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip'
        Sha256 = 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
        Inner  = '.'
    },
    @{
        Name   = 'flutter'
        Url    = 'https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.4-stable.zip'
        Sha256 = 'e0a7cffff696d6ecb906d4d67b1366a2b35889927f833c47aa994266693bece2'
        Inner  = 'flutter'
    }
)

$gitDir = git -C $PSScriptRoot rev-parse --path-format=absolute --git-common-dir
if ($LASTEXITCODE -ne 0) { throw 'Run this from a plan-attack checkout.' }
$tools = Join-Path (Split-Path $gitDir) '.tools'

foreach ($dir in 'downloads', 'tmp', 'pub-cache', 'home\AppData\Local', 'home\AppData\Roaming\.dart-tool') {
    New-Item -ItemType Directory -Force (Join-Path $tools $dir) | Out-Null
}
# Keeps .tools out of git status even on branches without the root .gitignore.
Set-Content (Join-Path $tools '.gitignore') '*' -Encoding Ascii

$telemetry = Join-Path $tools 'home\AppData\Roaming\.dart-tool\dart-flutter-telemetry.config'
if (-not (Test-Path $telemetry)) { Set-Content $telemetry 'reporting=0' -Encoding Ascii }

foreach ($sdk in $sdks) {
    $target = Join-Path $tools $sdk.Name
    $stamp = Join-Path $target '.plan-attack-sha256'
    if (Test-Path $target) {
        if ((Test-Path $stamp) -and (Get-Content $stamp) -eq $sdk.Sha256) {
            Write-Host "$($sdk.Name): already installed"
            continue
        }
        throw "$target is not the pinned version. Move or delete that folder, then run setup again."
    }

    $archive = Join-Path $tools "downloads\$($sdk.Name).zip"
    Write-Host "$($sdk.Name): downloading $($sdk.Url)"
    & "$env:SystemRoot\System32\curl.exe" -fsSL --retry 3 -o $archive $sdk.Url
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $($sdk.Url)" }

    $actual = (Get-FileHash $archive -Algorithm SHA256).Hash
    if ($actual -ne $sdk.Sha256) {
        Remove-Item $archive
        throw "$($sdk.Name): checksum mismatch, nothing installed. Expected $($sdk.Sha256), got $actual."
    }

    $unpacked = Join-Path $tools "downloads\$($sdk.Name)"
    if (Test-Path $unpacked) { Remove-Item $unpacked -Recurse -Force }
    New-Item -ItemType Directory $unpacked | Out-Null
    & "$env:SystemRoot\System32\tar.exe" -xf $archive -C $unpacked
    if ($LASTEXITCODE -ne 0) { throw "Could not unpack $archive" }

    $source = (Resolve-Path (Join-Path $unpacked $sdk.Inner)).Path
    # Self-contained mode: Godot keeps editor settings and templates beside the program.
    if ($sdk.Name -eq 'godot') { New-Item -ItemType File (Join-Path $source '_sc_') | Out-Null }
    Set-Content (Join-Path $source '.plan-attack-sha256') $sdk.Sha256 -Encoding Ascii
    Move-Item $source $target
    Remove-Item $archive
    if (Test-Path $unpacked) { Remove-Item $unpacked -Recurse -Force }
    Write-Host "$($sdk.Name): installed in $target"
}
