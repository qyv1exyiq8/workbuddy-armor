@echo off
chcp 65001 >nul
setlocal
title WorkBuddy Armor - point endpoint at local relay

set "ST=%USERPROFILE%\.workbuddy-armor"
set "PY=%LOCALAPPDATA%\Programs\Python\Python315\python.exe"
if not exist "%PY%" set "PY=python"

if not exist "%ST%\point_endpoint_local.py" (
    echo   point_endpoint_local.py not deployed - run 1-install.bat first
    pause
    exit /b 1
)

echo.
echo  WorkBuddy Armor  ^|  endpoint -> local relay
echo  ------------------------------------------------
echo  Rewrites product-config snapshots (incl. conversation spill):
echo    cn  endpoint + officialEndpoints -> http://127.0.0.1:8787
echo    ai  endpoint + officialEndpoints -> http://127.0.0.1:8788
echo  Backup: %ST%\endpoint-backup-<stamp>\
echo.

"%PY%" "%ST%\point_endpoint_local.py" --port 8787 --port-ai 8788
echo.
"%PY%" "%ST%\point_endpoint_local.py" --verify

echo.
echo  Now restart WorkBuddy / WorkBuddy AI, wait ~70s, then:
echo    python "%ST%\wb_policy.py" --heal
echo.
pause
exit /b 0