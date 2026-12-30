# Builds the website into build\site: the pages in site\, the Android test build and
# the browser build of the game. It publishes nothing.
#
#   tools\site.ps1               export both builds, then assemble the site
#   tools\site.ps1 -SkipExport   reuse the last exports in build\
#   tools\site.ps1 -Apk x -Web y assemble from these files
#
# Add -CertSha256 to stop unless the APK is signed with that certificate, because Android
# only updates an installed app when the signature matches. -AndroidSdk names another SDK.
param(
    [string]$Apk,
    [string]$Web,
    [string]$WebRuntime,
    [string]$Godot = "$PSScriptRoot\godot.cmd",
    [switch]$SkipExport,
    [string]$CertSha256,
    [string]$AndroidSdk = "$env:LOCALAPPDATA\Android\Sdk"
)
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot
$build = Join-Path $repo 'build'
$source = Join-Path $repo 'site'
$out = Join-Path $build 'site'
$utf8 = New-Object Text.UTF8Encoding $false

$art = 'ark', 'carriers', 'crane', 'emblems', 'gun_select', 'hangar', 'hero_flame',
'hero_scout', 'hull', 'orbit', 'stars', 'viper_guns' | ForEach-Object { "$_.png" }
$engine = 'index.js', 'index.wasm', 'index.audio.worklet.js', 'index.audio.position.worklet.js'
$pages = 'index.html', 'play\index.html', 'play\frame.html', '_headers'
# Only these sources are public. A local draft or .env file must never reach a download.
$assets = 'break-orbit.png', 'robots.txt', 'sitemap.xml',
'flight\launch-rail.webp', 'flight\scrap-belt.webp', 'flight\relay-crown.webp',
'flight\solar-furnace.webp', 'flight\ghost-fleet.webp', 'flight\event-horizon.webp',
'site.css', 'site.js', 'web.css', 'licenses\ui-sdk.txt', 'licenses\godot.txt',
'play\play.css', 'play\play.js', 'play\frame.css', 'play\frame.js'

function Get-Sha256([string]$path) { (Get-FileHash $path -Algorithm SHA256).Hash.ToLowerInvariant() }

# ---- the two builds --------------------------------------------------------

if (($Apk -or $Web) -and -not ($Apk -and $Web)) { throw 'Give both -Apk and -Web, or neither.' }
$exported = -not $Apk
if ($exported) {
    $Apk = Join-Path $build 'break-orbit-debug.apk'
    $Web = Join-Path $build 'web'
    if (-not $SkipExport) {
        New-Item -ItemType Directory -Force $Web | Out-Null
        $game = Join-Path $repo 'game'
        foreach ($job in @(
                @{ Args = '--import'; File = $null },
                @{ Args = '--export-debug', 'Android', $Apk; File = $Apk },
                @{ Args = '--export-release', 'Web', (Join-Path $Web 'index.html'); File = (Join-Path $Web 'index.wasm') })) {
            if ($job.File -and (Test-Path $job.File)) { Remove-Item $job.File }
            Write-Host "godot $($job.Args -join ' ')"
            & $Godot --headless --path $game @($job.Args) | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Godot failed: $($job.Args -join ' ')" }
            if ($job.File -and -not (Test-Path $job.File)) { throw "Godot did not write $($job.File)" }
        }
    }
}
if (-not (Test-Path $Apk -PathType Leaf)) { throw "No APK at $Apk" }
# CI passes the smaller Godot runtime. A plain local export can still use the
# standard template in the editor. The game pack always comes from this export.
if (-not $WebRuntime) {
    $compiled = Join-Path $build 'web-runtime'
    $WebRuntime = if ($exported -and (Test-Path $compiled)) { $compiled } else { $Web }
}
$pack = Join-Path $Web 'index.pck'
if (-not (Test-Path $pack -PathType Leaf)) { throw "Missing $pack" }
foreach ($file in $engine) {
    if (-not (Test-Path (Join-Path $WebRuntime $file) -PathType Leaf)) { throw "Missing $file in $WebRuntime" }
}

# ---- facts, read from the files --------------------------------------------

$gitDir = git -C $PSScriptRoot rev-parse --path-format=absolute --git-common-dir
$env:JAVA_HOME = Join-Path (Split-Path $gitDir) '.tools\java'
$sdk = Get-ChildItem "$AndroidSdk\build-tools\36.*" -Directory -ErrorAction SilentlyContinue | Select-Object -Last 1
if (-not $sdk) { throw "No build-tools 36 in $AndroidSdk. Install it with Android Studio." }

$signature = & "$($sdk.FullName)\apksigner.bat" verify --print-certs $Apk
if ($LASTEXITCODE -ne 0) { throw "The APK's signature is not valid: $Apk" }
if ($PSBoundParameters.ContainsKey('CertSha256')) {
    $signers = @([regex]::Matches($signature -join "`n", '(?m)certificate SHA-256 digest: ([0-9a-f]{64})\s*$') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    if ($signers.Count -ne 1 -or $signers[0] -ne $CertSha256) { throw "The APK is signed with certificate '$($signers -join ', ')', not '$CertSha256'." }
}
$badging = (& "$($sdk.FullName)\aapt2.exe" dump badging $Apk) -join "`n"
if ($LASTEXITCODE -ne 0) { throw "Could not read $Apk" }

function Read-Fact([string]$pattern, [string]$name) {
    if ($badging -notmatch $pattern) { throw "The APK does not state its $name." }
    $Matches[1]
}
$package = Read-Fact "(?m)^package: name='([^']+)'" 'package name'
if ($package -ne 'com.naufaldi.breakorbit') { throw "Wrong APK: $package" }
$version = Read-Fact "versionName='([^']+)'" 'version'
if ($version -notmatch '^[0-9A-Za-z.\-]+$') { throw "Unexpected version: $version" }
$minSdk = Read-Fact "(?m)^(?:minSdkVersion|sdkVersion):'(\d+)'" 'minimum Android version'
$androidNames = @{ '24' = '7.0'; '25' = '7.1'; '26' = '8.0'; '27' = '8.1'; '28' = '9'; '29' = '10'; '30' = '11' }
if (-not $androidNames[$minSdk]) { throw "Add Android's name for API $minSdk to site.ps1." }
$abi = Read-Fact "(?m)^native-code: (.+)$" 'processor'
if ($abi.Trim() -ne "'arm64-v8a'") { throw "The page describes an arm64 build, but this APK has $abi" }
$permissions = @([regex]::Matches($badging, "(?m)^uses-permission[^:]*: name='([^']+)'") | ForEach-Object { $_.Groups[1].Value })
$debug = $badging -match '(?m)^application-debuggable'
$testKey = ($signature -join "`n") -match 'CN=(Godot|Android Debug)'
if (-not ($debug -and $testKey)) { throw 'The page describes a test build signed with a test key. Rewrite it before offering this APK.' }

$bytes = (Get-Item $Apk).Length
$sha = Get-Sha256 $Apk
$apkName = "break-orbit-$version-test-$($sha.Substring(0, 8)).apk"
$wasm = (Get-Item (Join-Path $WebRuntime 'index.wasm')).Length
$pck = (Get-Item $pack).Length
$packId = (Get-Sha256 $pack).Substring(0, 12)
$packName = "index-$packId.pck"
$hashes = ($engine | ForEach-Object { Get-Sha256 (Join-Path $WebRuntime $_) }) -join ''
$hasher = [Security.Cryptography.SHA256]::Create()
$gameId = [BitConverter]::ToString($hasher.ComputeHash($utf8.GetBytes($hashes))).Replace('-', '').Substring(0, 8).ToLowerInvariant()

$inv = [Globalization.CultureInfo]::InvariantCulture
$facts = @{
    APK_PATH     = "downloads/$apkName"
    APK_NAME     = $apkName
    APK_MB       = ($bytes / 1MB).ToString('0.0', $inv)
    APK_BYTES    = $bytes.ToString('N0', $inv)
    APK_SHA256   = $sha
    VERSION      = $version
    VERSION_CODE = Read-Fact "versionCode='(\d+)'" 'version code'
    BUILD_TYPE   = 'debug'
    ANDROID      = "Android $($androidNames[$minSdk])"
    ABI          = '64-bit ARM'
    PERMISSIONS  = $(if ($permissions) { $permissions -join ', ' } else { 'None' })
    GAME_ID      = $gameId
    PACK_NAME    = $packName
    GAME_MB      = (($wasm + $pck) / 1MB).ToString('0.0', $inv)
    WASM_BYTES   = "$wasm"
    PCK_BYTES    = "$pck"
    BUILD_ID     = "$gameId-$packId-$($sha.Substring(0, 8))"
}

# ---- assemble --------------------------------------------------------------

if (Test-Path -LiteralPath $out) {
    foreach ($dir in $build, $out) {
        if ((Get-Item -LiteralPath $dir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Refusing to replace a linked directory: $dir"
        }
    }
    Remove-Item -LiteralPath $out -Recurse -Force
}
foreach ($dir in 'art', 'flight', 'licenses', 'downloads', "play\game\$gameId") { New-Item -ItemType Directory -Force (Join-Path $out $dir) | Out-Null }
foreach ($file in $pages + $assets) { Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $out $file) }
foreach ($file in $art + 'orbit_relay.ttf') { Copy-Item (Join-Path $repo "game\art\$file") "$out\art" }
$artOutput = & $Godot --headless --path (Join-Path $repo 'game') --script (Join-Path $PSScriptRoot 'site-art.gd') -- (Join-Path $out 'art')
if ($LASTEXITCODE -ne 0) { throw 'Could not extract the site sprites' }
$rotation = @($artOutput | Where-Object { $_ -clike 'DAILY=*' })
if ($rotation.Count -ne 1) { throw 'Godot did not provide the Daily rotation.' }
$facts.DAILY_ROTATION = $rotation[0].Substring(6)
foreach ($file in $engine) { Copy-Item (Join-Path $WebRuntime $file) "$out\play\game\$gameId" }
Copy-Item $pack "$out\play\game\$gameId\$packName"
Copy-Item $Apk "$out\downloads\$apkName"

# Inline the first paint, including the small display font. Hash LF-normalized
# style text so the home page keeps its strict CSP on Windows and Linux.
$font = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $repo 'game/art/orbit_relay.ttf')))
$style = [IO.File]::ReadAllText((Join-Path $source 'site.css')).Replace("`r`n", "`n")
$style = $style.Replace('art/orbit_relay.ttf', "data:font/ttf;base64,$font")
$styleHash = [Convert]::ToBase64String($hasher.ComputeHash($utf8.GetBytes($style)))
foreach ($page in $pages) {
    $path = Join-Path $out $page
    $text = [IO.File]::ReadAllText($path, $utf8)
    if ($page -eq 'index.html') {
        $text = $text.Replace('<link rel="stylesheet" href="site.css">', "<style>$style</style>")
        $text = $text.Replace("style-src 'self'", "style-src 'self' 'sha256-$styleHash'")
    } elseif ($page -eq 'play\index.html') {
        $playStyle = $style.Replace('url("art/', 'url("../art/')
        $bar = [IO.File]::ReadAllText((Join-Path $source 'play/play.css'))
        $text = $text.Replace('<link rel="stylesheet" href="../site.css">', "<style>$playStyle</style>")
        $text = $text.Replace('<link rel="stylesheet" href="play.css">', "<style>$bar</style>")
    }
    foreach ($key in $facts.Keys) { $text = $text.Replace("{{$key}}", [Net.WebUtility]::HtmlEncode($facts[$key])) }
    [IO.File]::WriteAllText($path, $text, $utf8)
}

# ---- refuse a broken or leaky site -----------------------------------------

$problems = New-Object Collections.Generic.List[string]
# A build machine may keep the checkout outside the usual folders.
$checkout = '(?i)' + (($repo -split '[\\/]+' | Where-Object { $_ } | ForEach-Object { [regex]::Escape($_) }) -join '[\\/]+')
foreach ($file in Get-ChildItem $out -Recurse -File) {
    $name = $file.FullName.Substring($out.Length + 1)
    if ($file.Extension -in '.idsig', '.keystore', '.jks', '.import', '.md', '.map') { $problems.Add("$name should not be published") }
    if ($file.Extension -notin '.html', '.css', '.js', '.txt', '.xml', '.pck', '' ) { continue }
    $text = [IO.File]::ReadAllText($file.FullName, [Text.Encoding]::GetEncoding(28591))
    if ($file.Extension -in '.html', '.css', '.txt', '.xml', '' -and $text -match '\{\{.*?\}\}') { $problems.Add("$name still has $($Matches[0])") }
    foreach ($secret in '(?i)[a-z]:[\\/]+(Users|WebApps)\b', $checkout, '-----BEGIN', '\.keystore') {
        if ($text -cmatch $secret) { $problems.Add("$name contains '$($Matches[0])'") }
    }
    if ($file.Name -eq 'web.css' -or $file.Extension -notin '.html', '.css') { continue }
    # Only canonical metadata points to production. All navigation stays relative.
    if ($file.Name -eq 'index.html') {
        $route = ($name -replace '\\', '/') -replace 'index\.html$', ''
        $canonical = '<link rel="canonical" href="https://break-orbit.pages.dev/' + $route + '">'
        if (-not $text.Contains($canonical)) { $problems.Add("$name needs $canonical") }
        $text = $text.Replace($canonical, '')
    }
    $links = @([regex]::Matches($text, '(?:href|src)="([^"]*)"|url\("([^"]*)"\)') | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value })
    foreach ($link in $links) {
        if ($link -match '^(https://cdn\.jsdelivr\.net/npm/@ui-sdk/web@|data:|#)') { continue }
        if ($link -match '^(/|[a-z]+:)') { $problems.Add("$name links to $link, which is not relative"); continue }
        $target = Join-Path $file.DirectoryName ($link -replace '[?#].*$', '')
        if ($link.EndsWith('/')) { $target = Join-Path $target 'index.html' }
        if (-not (Test-Path $target -PathType Leaf)) { $problems.Add("$name links to $link, which is missing") }
    }
}
$css = Get-Sha256 (Join-Path $out 'web.css')
if ($css -ne '3978fa8ad0e59529890fd095b7797fdb8c65f9d2a021063a222df62a91a6016b') { $problems.Add('web.css is not the pinned UI SDK stylesheet') }
if ($problems.Count) {
    Remove-Item -LiteralPath $out -Recurse -Force
    throw "The site was not built:`n  $($problems -join "`n  ")"
}

Write-Host "site: $out"
Write-Host "apk:  $apkName, $($facts.APK_BYTES) bytes, SHA-256 $sha"
Write-Host "game: $gameId / $packId, $($facts.GAME_MB) MiB uncompressed"
exit 0
