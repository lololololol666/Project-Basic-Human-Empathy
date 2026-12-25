@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup-Corporate.ps1"
if errorlevel 1 echo Setup returned an error. Please send the output to the project engineer.
pause
