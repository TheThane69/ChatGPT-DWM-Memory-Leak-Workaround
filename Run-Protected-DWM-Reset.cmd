@echo off
setlocal
call "%~dp0scripts\Reset-DWM-Protected-v2.cmd"
set "rc=%ERRORLEVEL%"
endlocal & exit /b %rc%
