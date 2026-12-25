@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Test-Link.ps1"
if errorlevel 1 echo Link test failed. Send the output, excluding the token.
pause
