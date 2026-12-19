@echo off
chcp 65001 >nul
setlocal
title WorkBuddy Armor - restore

set "ST=%USERPROFILE%\.workbuddy-armor"
set "PY=%LOCALAPPDATA%\Programs\Python\Python315\python.exe"
if not exist "%PY%" set "PY=python"

echo.
echo  WorkBuddy Armor  ^|  restore to stock
echo  ------------------------------------------------
echo  templates  - strip the appended contract block
echo  policy     - restore the earliest product config backup
echo  soul       - strip the appended SOUL block
echo.
choice /c YN /m "Revert all three layers"
if errorlevel 2 goto :cancelled

echo.
for %%S in (wb_armor wb_policy wb_soul) do (
    if exist "%ST%\%%S.py" ("%PY%" "%ST%\%%S.py" --strip) else (echo   [%%S] not deployed)
    echo.
)
echo  Reverted. Restart the app, and open a NEW chat.
goto :end

:cancelled
echo  Cancelled, nothing changed.

:end
echo.
pause
exit /b 0