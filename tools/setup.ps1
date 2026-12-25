# Installs the pinned Godot, Flutter and Java into .tools in the main checkout.
# Git worktrees of this repository share that one install.
# Changes nothing outside .tools: no PATH, registry, profile or global SDK edits.
#
#   tools\setup.ps1                install everything
#   tools\setup.ps1 -SkipFlutter   leave out Flutter, which the game and site never use
param([switch]$SkipFlutter)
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
    },
    @{
        Name   = 'java'
        Url    = 'https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.21.1%2B2/OpenJDK17U-jdk_x64_windows_hotspot_17.0.21.1_2.zip'
        Sha256 = 'eafba0944f777abdc74d5aad16049c9b5a1275b6ce99e2939ba9f7f3e6f08c87'
        Inner  = 'jdk-17.0.21.1+2'
    },
    @{
        Name   = 'godot-templates'
        Target = 'godot\editor_data\export_templates\4.8.stable'
        Url    = 'https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz'
        Sha256 = 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'
        Inner  = 'templates'
        Only   = 'templates/android_debug.apk', 'templates/android_release.apk', 'templates/web_nothreads_release.zip', 'templates/version.txt'
    }
)

if ($SkipFlutter) { $sdks = @($sdks | Where-Object { $_.Name -ne 'flutter' }) }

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
    $target = Join-Path $tools $(if ($sdk.Target) { $sdk.Target } else { $sdk.Name })
    $stamp = Join-Path $target '.plan-attack-sha256'
    $wanted = $sdk.Only
    $adding = $false
    if (Test-Path $target) {
        if ((Test-Path $stamp) -and (Get-Content $stamp) -eq $sdk.Sha256) {
            # An older setup may have unpacked fewer files from the same archive.
            $wanted = @($sdk.Only | Where-Object { $_ -and -not (Test-Path (Join-Path $target (Split-Path $_ -Leaf))) })
            if (-not $wanted) {
                Write-Host "$($sdk.Name): already installed"
                continue
            }
            $adding = $true
        }
        else {
            throw "$target is not the pinned version. Move or delete that folder, then run setup again."
        }
    }

    $archive = Join-Path $tools "downloads\$($sdk.Name).zip"
    Write-Host "$($sdk.Name): downloading $($sdk.Url)"
    & "$env:SystemRoot\System32\curl.exe" -fsSL --retry 3 -C - -o $archive $sdk.Url
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $($sdk.Url)" }

    $actual = (Get-FileHash $archive -Algorithm SHA256).Hash
    if ($actual -ne $sdk.Sha256) {
        Remove-Item $archive
        throw "$($sdk.Name): checksum mismatch, nothing installed. Expected $($sdk.Sha256), got $actual."
    }

    $unpacked = Join-Path $tools "downloads\$($sdk.Name)"
    if (Test-Path $unpacked) { Remove-Item $unpacked -Recurse -Force }
    New-Item -ItemType Directory $unpacked | Out-Null
    & "$env:SystemRoot\System32\tar.exe" -xf $archive -C $unpacked $wanted
    if ($LASTEXITCODE -ne 0) { throw "Could not unpack $archive" }

    $source = (Resolve-Path (Join-Path $unpacked $sdk.Inner)).Path
    if ($adding) {
        Get-ChildItem $source -File | Move-Item -Destination $target
        Remove-Item $archive
        Remove-Item $unpacked -Recurse -Force
        Write-Host "$($sdk.Name): added $($wanted -join ', ')"
        continue
    }
    # Self-contained mode: Godot keeps editor settings and templates beside the program.
    if ($sdk.Name -eq 'godot') { New-Item -ItemType File (Join-Path $source '_sc_') | Out-Null }
    Set-Content (Join-Path $source '.plan-attack-sha256') $sdk.Sha256 -Encoding Ascii
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    Move-Item $source $target
    Remove-Item $archive
    if (Test-Path $unpacked) { Remove-Item $unpacked -Recurse -Force }
    Write-Host "$($sdk.Name): installed in $target"
}
