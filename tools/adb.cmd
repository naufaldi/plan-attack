@echo off
setlocal
call "%~dp0env.cmd" android || exit /b 1
"%PA_TOOLS%\android\platform-tools\adb.exe" %*
exit /b %ERRORLEVEL%
