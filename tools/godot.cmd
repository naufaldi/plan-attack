@echo off
setlocal
call "%~dp0env.cmd" godot || exit /b 1
for %%i in ("%PA_TOOLS%\godot\Godot_v*_console.exe") do set "PA_GODOT=%%i"
"%PA_GODOT%" %*
exit /b %ERRORLEVEL%
