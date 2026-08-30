@echo off
setlocal
title DWM Protected Reset - Compatibility Check Only
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Reset-DWM-Protected-v2.ps1" -DryRun
set "rc=%ERRORLEVEL%"
echo.
echo Compatibility check exit code: %rc%
pause
endlocal & exit /b %rc%
