# Proves the project's Godot, Flutter, Java and agent skills work and stay inside .tools.
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot
$gitDir = git -C $PSScriptRoot rev-parse --path-format=absolute --git-common-dir
$tools = [IO.Path]::GetFullPath((Join-Path (Split-Path $gitDir) '.tools'))
$script:failed = 0

foreach ($sdk in 'godot', 'flutter', 'java') {
    if (-not (Test-Path (Join-Path $tools $sdk))) {
        Write-Host "$sdk is not installed. Run tools\setup.ps1 first."
        exit 1
    }
}

function Check([bool]$ok, [string]$label) {
    if ($ok) { Write-Host "ok    $label" }
    else { Write-Host "FAIL  $label"; $script:failed++ }
}
function Test-Inside([string]$path) {
    $path -and [IO.Path]::GetFullPath($path).StartsWith("$tools\", [StringComparison]::OrdinalIgnoreCase)
}

$work = Join-Path $tools "tmp\check-$PID"
New-Item -ItemType Directory -Force "$work\godot" | Out-Null
$utf8 = New-Object Text.UTF8Encoding $false
try {
    $version = & "$PSScriptRoot\godot.cmd" --version
    Check ("$version" -like '4.8.stable.official*') "Godot is 4.8 stable ($version)"

    [IO.File]::WriteAllText("$work\godot\project.godot", "config_version=5`n[application]`nconfig/name=`"check`"`n", $utf8)
    [IO.File]::WriteAllText("$work\godot\probe.gd", @'
extends SceneTree

func _initialize() -> void:
	for dir: String in [OS.get_user_data_dir(), OS.get_data_dir(), OS.get_config_dir(), OS.get_cache_dir()]:
		print("DIR=", dir)
	quit(7)
'@, $utf8)
    $output = & "$PSScriptRoot\godot.cmd" --headless --path "$work\godot" --script res://probe.gd
    Check ($LASTEXITCODE -eq 7) "Godot runs a script and returns its exit code"
    $dirs = @($output | Where-Object { $_ -like 'DIR=*' } | ForEach-Object { $_.Substring(4) })
    Check ($dirs.Count -eq 4 -and -not ($dirs | Where-Object { -not (Test-Inside $_) })) "Godot data, config and cache stay in .tools"

    $templates = Join-Path $tools 'godot\editor_data\export_templates\4.8.stable'
    Check ((Get-Content "$templates\version.txt" -ErrorAction SilentlyContinue) -eq '4.8.stable' -and (Test-Path "$templates\android_debug.apk")) "Godot's Android templates are 4.8 stable"
    Check (Test-Path "$templates\web_nothreads_release.zip") "Godot's web template is installed"
    Check ((Get-Content (Join-Path $tools 'java\release')) -contains 'JAVA_VERSION="17.0.21.1"') "Java is 17.0.21.1"
    if (Test-Path (Join-Path $tools 'android')) {
        $env:JAVA_HOME = Join-Path $tools 'java'
        $signer = & (Join-Path $tools 'android\build-tools\36.1.0\apksigner.bat') --version
        Check ($LASTEXITCODE -eq 0) "APKs can be signed (apksigner $signer)"
    }
    else { Write-Host 'skip  Android builds are not set up. Run tools\setup-android.ps1' }

    $flutter = (& "$PSScriptRoot\flutter.cmd" --version --machine) -join "`n" | ConvertFrom-Json
    Check ($flutter.frameworkVersion -eq '3.50.4') "Flutter is 3.50.4 ($($flutter.frameworkVersion))"
    Check (Test-Inside $flutter.flutterRoot) "Flutter runs from .tools"

    & "$PSScriptRoot\flutter.cmd" create --empty --platforms=windows --project-name check "$work\flutter" | Out-Null
    New-Item -ItemType Directory -Force "$work\flutter\test" | Out-Null
    [IO.File]::WriteAllText("$work\flutter\test\smoke_test.dart", @'
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a tap changes the text', (tester) async {
    var label = 'before';
    await tester.pumpWidget(StatefulBuilder(
      builder: (context, setState) => GestureDetector(
        onTap: () => setState(() => label = 'after'),
        child: Text(label, textDirection: TextDirection.ltr),
      ),
    ));
    await tester.tap(find.text('before'));
    await tester.pump();
    expect(find.text('after'), findsOneWidget);
  });
}
'@, $utf8)
    Push-Location "$work\flutter"
    try { & "$PSScriptRoot\flutter.cmd" test | Out-Host } finally { Pop-Location }
    Check ($LASTEXITCODE -eq 0) "A Flutter widget test passes"

    $packages = (Get-Content "$work\flutter\.dart_tool\package_config.json" -Raw | ConvertFrom-Json).packages |
        Where-Object { $_.rootUri -like 'file:*' }
    $outside = @($packages | Where-Object { -not (Test-Inside ([Uri]$_.rootUri).LocalPath) })
    Check ($packages -and $outside.Count -eq 0) "Dart packages come from .tools"
}
finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}

$skills = @(Get-ChildItem (Join-Path $repo '.agents\skills') -Directory)
$broken = @($skills | Where-Object {
    $file = Join-Path $_.FullName 'SKILL.md'
    -not (Test-Path $file) -or
    (Get-Content $file -Raw) -notmatch "(?s)\A---\r?\nname: $([regex]::Escape($_.Name))\r?\ndescription: .+?\r?\n---"
})
Check ($skills.Count -gt 0 -and $broken.Count -eq 0) "$($skills.Count) agent skills have a matching name and a description $($broken.Name)"

git -C $repo check-ignore -q .tools/godot
Check ($LASTEXITCODE -eq 0) ".tools is ignored by git"

if ($script:failed) { Write-Host "$($script:failed) failed"; exit 1 }
Write-Host 'All checks passed'
exit 0
