@echo off
:: Font Changer for Ableton - by Catch22 / 1134

title Font Changer for Ableton

color 0A

echo.
echo ========================================================
echo   Font Changer for Ableton
echo   by Catch22 / 1134
echo ========================================================
echo.
echo Starting...
echo.

powershell.exe -ExecutionPolicy Bypass -NoProfile -WindowStyle Hidden -File "%~dp0font-changer.ps1"

exit
