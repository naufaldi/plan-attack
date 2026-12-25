# Runs build\break-orbit-debug.apk on this PC's Android emulator. -Stop closes it.
# The emulator belongs to another project, so it starts read-only and discards
# everything. Every step first checks that port 5580 is the copy started here.
# -Panel installs only. Open the game and close the device in T3's Device panel.
param([switch]$Stop, [switch]$Panel)
$ErrorActionPreference = 'Stop'

$sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
$emulatorArgs = '-avd FlutterPayment_API37_2 -read-only -no-snapshot-save -no-snapshot-load -no-audio -port 5580'

function Test-Running {
    $owners = @(Get-NetTCPConnection -LocalPort 5580, 5581 -State Listen -ErrorAction SilentlyContinue).OwningProcess |
        Select-Object -Unique
    if (-not $owners) { return $false }
    foreach ($id in $owners) {
        $command = (Get-CimInstance Win32_Process -Filter "ProcessId=$id").CommandLine
        if (-not $command -or -not $command.Contains($emulatorArgs)) { throw "Port 5580 or 5581 is used by something else (process $id). Nothing was touched." }
    }
    return $true
}
function Test-Booted {
    # adb writes to stderr until the emulator answers, which would stop the script.
    $ErrorActionPreference = 'SilentlyContinue'
    (& "$sdk\platform-tools\adb.exe" -s emulator-5580 shell getprop sys.boot_completed 2>$null) -eq '1'
}
function Invoke-Adb {
    if (-not (Test-Running)) { throw 'The emulator is not running.' }
    & "$sdk\platform-tools\adb.exe" -s emulator-5580 @args
    if ($LASTEXITCODE -ne 0) { throw "adb $args failed." }
}

if ($Stop) {
    if (Test-Running) { Invoke-Adb emu kill }
    exit 0
}

$apk = Join-Path (Split-Path $PSScriptRoot) 'build\break-orbit-debug.apk'
if (-not (Test-Path $apk)) { throw "Export the APK first: $apk" }
if (-not (Test-Running)) {
    if ($Panel) {
        Start-Process "$sdk\emulator\emulator.exe" -ArgumentList "$emulatorArgs -no-window" -WindowStyle Hidden
    }
    else {
        Start-Process "$sdk\emulator\emulator.exe" -ArgumentList $emulatorArgs
    }
}

$deadline = (Get-Date).AddMinutes(4)
while (-not (Test-Running) -or -not (Test-Booted)) {
    if ((Get-Date) -gt $deadline) { throw 'The emulator did not start within 4 minutes.' }
    Start-Sleep 3
}
Invoke-Adb install -r $apk
if ($Panel) { exit 0 }
Invoke-Adb shell am start -n com.naufaldi.breakorbit/com.godot.game.GodotAppLauncher
exit 0
