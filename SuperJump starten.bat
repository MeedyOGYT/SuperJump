@echo off
title SuperJump
if not exist "%~dp0index.html" goto :unzip
if not exist "%~dp0desktop\run.ps1" goto :unzip
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0desktop\run.ps1" -Mode run
if errorlevel 1 pause
exit /b 0

:unzip
echo ==================================================
echo   Bitte die ZIP-Datei erst ENTPACKEN!
echo ==================================================
echo.
echo Rechtsklick auf die .zip-Datei -^> "Alle extrahieren..."
echo Danach im entpackten Ordner "SuperJump starten.bat" starten.
echo.
pause
exit /b 1
