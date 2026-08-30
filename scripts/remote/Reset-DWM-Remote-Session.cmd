@echo off
setlocal
title DWM Remote Session Reset
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Reset-DWM-Remote-Session.ps1"
set "rc=%ERRORLEVEL%"
endlocal & exit /b %rc%
