@echo off
setlocal
title DWM and ChatGPT-Codex Diagnostics - Read Only
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Get-DwmDiagnostics.ps1"
set "rc=%ERRORLEVEL%"
echo.
echo Diagnostic exit code: %rc%
pause
endlocal & exit /b %rc%
