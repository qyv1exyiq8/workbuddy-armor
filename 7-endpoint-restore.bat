@echo off
chcp 65001 >nul
setlocal
title WorkBuddy Armor - restore endpoint

set "ST=%USERPROFILE%\.workbuddy-armor"
set "PY=%LOCALAPPDATA%\Programs\Python\Python315\python.exe"
if not exist "%PY%" set "PY=python"

echo.
echo  WorkBuddy Armor  ^|  endpoint -> stock
echo  ------------------------------------------------
echo  Restores the newest endpoint-backup-* snapshot set.
echo.

choice /c YN /m "Point endpoints back to the official hosts"
if errorlevel 2 goto :end

"%PY%" "%ST%\point_endpoint_local.py" --restore
echo.
"%PY%" "%ST%\point_endpoint_local.py" --verify
echo.
echo  Restart the app(s). The relay windows can be closed.
echo.
pause
:end
exit /b 0