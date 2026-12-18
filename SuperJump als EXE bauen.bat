@echo off
title SuperJump.exe Builder
if not exist "%~dp0index.html" goto :unzip
if not exist "%~dp0desktop\run.ps1" goto :unzip
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0desktop\run.ps1" -Mode build
if errorlevel 1 pause
exit /b 0

:unzip
echo ==================================================
echo   Bitte die ZIP-Datei erst ENTPACKEN!
echo ==================================================
echo.
echo Rechtsklick auf die .zip-Datei -^> "Alle extrahieren..."
echo Danach im entpackten Ordner "SuperJump als EXE bauen.bat" starten.
echo.
pause
exit /b 1
