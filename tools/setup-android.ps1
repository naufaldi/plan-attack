# Installs the Google Android packages that Godot 4.8 needs into .tools\android.
# A person has to run this, because it asks them to accept Google's SDK license.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$site = 'https://dl.google.com/android/repository'
$curl = "$env:SystemRoot\System32\curl.exe"
# SHA-1 is the checksum Google publishes in repository2-3.xml.
$packages = @(
    @{ File = 'platform-tools_r37.0.3-win.zip'; Sha1 = '7fea85bc18d0480bc81d3603952d666f49496e5a'; Target = 'platform-tools' },
    @{ File = 'build-tools_r36.1_windows.zip'; Sha1 = '95f048ae758dad90617975fe3f787f038b03338c'; Target = 'build-tools\36.1.0' },
    @{ File = 'platform-36_r02.zip'; Sha1 = '2c1a80dd4d9f7d0e6dd336ec603d9b5c55a6f576'; Target = 'platforms\android-36' },
    @{ File = 'commandlinetools-win-17093898_latest.zip'; Sha1 = '967ec3b35648fec8bb5720e2745b04073767a1ce'; Target = 'cmdline-tools\latest' }
)

$gitDir = git -C $PSScriptRoot rev-parse --path-format=absolute --git-common-dir
if ($LASTEXITCODE -ne 0) { throw 'Run this from a plan-attack checkout.' }
$tools = Join-Path (Split-Path $gitDir) '.tools'
$android = Join-Path $tools 'android'
if (Test-Path $android) { Write-Host 'android: already installed'; exit 0 }
if ([Console]::IsInputRedirected) { throw 'Run this yourself in a terminal. It asks you to accept a license.' }

$work = Join-Path $tools 'downloads\android'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Force "$work\sdk" | Out-Null

& $curl -fsSL --retry 3 -o "$work\repository.xml" "$site/repository2-3.xml"
if ($LASTEXITCODE -ne 0) { throw 'Could not download the license.' }
$manifest = New-Object Xml.XmlDocument
$manifest.Load("$work\repository.xml")
$license = $manifest.SelectSingleNode("//license[@id='android-sdk-license']").InnerText
if (-not $license) { throw 'Could not find the license.' }
Write-Host $license
Write-Host "`nThis installs about 280 MB of Google packages into $android."
if ((Read-Host 'Type "accept" to accept the license above, or anything else to stop') -ne 'accept') {
    Remove-Item $work -Recurse -Force
    Write-Host 'Not accepted. Nothing was installed.'
    exit 1
}

foreach ($package in $packages) {
    $archive = Join-Path $work $package.File
    Write-Host "Downloading $($package.File)"
    & $curl -fsSL --retry 3 -o $archive "$site/$($package.File)"
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $($package.File)" }
    $actual = (Get-FileHash $archive -Algorithm SHA1).Hash
    if ($actual -ne $package.Sha1) { throw "$($package.File): checksum mismatch, nothing installed. Got $actual." }

    $unpacked = Join-Path $work 'unpacked'
    New-Item -ItemType Directory $unpacked | Out-Null
    & "$env:SystemRoot\System32\tar.exe" -xf $archive -C $unpacked
    if ($LASTEXITCODE -ne 0) { throw "Could not unpack $archive" }
    $target = Join-Path "$work\sdk" $package.Target
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    Move-Item (Get-ChildItem $unpacked -Directory).FullName $target
    Remove-Item $unpacked -Recurse -Force
}

Move-Item "$work\sdk" $android
Remove-Item $work -Recurse -Force
Write-Host "android: installed in $android"
exit 0
