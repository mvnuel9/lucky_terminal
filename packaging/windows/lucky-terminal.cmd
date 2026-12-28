@echo off
rem Commande lucky-terminal : utilise PowerShell 7 (pwsh) si present.
setlocal
set "PS=powershell"
where pwsh >nul 2>nul && set "PS=pwsh"
%PS% -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\lucky-terminal.ps1" %*
exit /b %ERRORLEVEL%
