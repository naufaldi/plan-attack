@echo off
setlocal
call "%~dp0env.cmd" flutter || exit /b 1
call "%PA_TOOLS%\flutter\bin\flutter.bat" %*
exit /b %ERRORLEVEL%
