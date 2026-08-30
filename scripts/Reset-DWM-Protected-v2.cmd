@echo off
setlocal
title DWM Protected Session Reset v2
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Reset-DWM-Protected-v2.ps1"
set "rc=%ERRORLEVEL%"
endlocal & exit /b %rc%
