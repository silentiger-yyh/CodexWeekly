@echo off
setlocal
if not "%OS%"=="Windows_NT" exit /b 2
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0build.ps1" -Run %*
if errorlevel 1 (
    echo Build failed. See the message above.
    pause
    exit /b 1
)
