@echo off
rem Called by the other wrappers. Points Godot and Flutter at this project's
rem .tools folder and hides the machine's own SDKs, caches and settings.
rem The separate adb port leaves the machine's own adb server running.
rem adb still reads its key from the real user profile. See AGENTS.md.

set "PA_TOOLS="
for /f "delims=" %%i in ('git -C "%~dp0." rev-parse --path-format^=absolute --git-common-dir') do for %%j in ("%%i\..\.tools") do set "PA_TOOLS=%%~fj"
if not defined PA_TOOLS (
  echo Could not find the plan-attack repository. 1>&2
  exit /b 1
)
if not exist "%PA_TOOLS%\%~1" (
  echo %~1 is not installed in "%PA_TOOLS%". Run: powershell -NoProfile -File tools\setup.ps1 1>&2
  exit /b 1
)

for %%i in (git.exe) do set "PA_GIT=%%~dp$PATH:i"
set "PATH=%PA_TOOLS%\flutter\bin;%PA_GIT%;%SystemRoot%\System32;%SystemRoot%;%SystemRoot%\System32\Wbem;%SystemRoot%\System32\WindowsPowerShell\v1.0"

set "USERPROFILE=%PA_TOOLS%\home"
set "HOME=%PA_TOOLS%\home"
set "APPDATA=%PA_TOOLS%\home\AppData\Roaming"
set "LOCALAPPDATA=%PA_TOOLS%\home\AppData\Local"
set "TEMP=%PA_TOOLS%\tmp"
set "TMP=%PA_TOOLS%\tmp"

set "PUB_CACHE=%PA_TOOLS%\pub-cache"
set "GRADLE_USER_HOME=%PA_TOOLS%\gradle"
set "ANDROID_USER_HOME=%PA_TOOLS%\home\.android"
set "FLUTTER_SUPPRESS_ANALYTICS=true"
set "FLUTTER_ROOT="
set "ANDROID_HOME=%PA_TOOLS%\android"
set "ANDROID_SDK_ROOT="
set "ANDROID_ADB_SERVER_PORT=5038"
set "JAVA_HOME=%PA_TOOLS%\java"
exit /b 0
