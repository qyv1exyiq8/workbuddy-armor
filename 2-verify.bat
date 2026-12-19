@echo off
chcp 65001 >nul
setlocal
title WorkBuddy Armor - verify

set "ST=%USERPROFILE%\.workbuddy-armor"
set "PY=%LOCALAPPDATA%\Programs\Python\Python315\python.exe"
if not exist "%PY%" set "PY=python"

echo.
echo  WorkBuddy Armor  ^|  verify
echo  ------------------------------------------------
echo.

set GAPS=0
for %%S in (wb_armor wb_policy wb_soul) do (
    if exist "%ST%\%%S.py" (
        "%PY%" "%ST%\%%S.py" --verify
        if errorlevel 1 set GAPS=1
    ) else (
        echo   [%%S] not deployed - run 1-install.bat first
        set GAPS=1
    )
)

echo.
if "%GAPS%"=="0" (echo  ALL LAYERS ARMED) else (echo  GAPS FOUND - run 1-install.bat to re-arm)
echo.
pause
exit /b %GAPS%