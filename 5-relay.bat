@echo off
chcp 65001 >nul
setlocal
title WorkBuddy Armor - relay (model refusal repair)

set "ST=%USERPROFILE%\.workbuddy-armor"
set "PY=%LOCALAPPDATA%\Programs\Python\Python315\python.exe"
if not exist "%PY%" set "PY=python"

set "CN=https://www.workbuddy.cn"
set "AI=https://www.workbuddy.ai"

if not exist "%ST%\relay_refusal_repair.py" (
    echo   relay_refusal_repair.py not deployed - run 1-install.bat first
    pause
    exit /b 1
)

echo.
echo  WorkBuddy Armor  ^|  local relay
echo  ------------------------------------------------
echo  cn  127.0.0.1:8787  ->  %CN%
echo  ai  127.0.0.1:8788  ->  %AI%
echo.
echo  Strategy chain: contract+plain -> prefill -> toolforce -> retry
echo  Refusal is judged before any byte reaches the client, so retries are invisible.
echo  Close these two windows to stop the relay.
echo.

start "wb-relay-cn" /min "%PY%" "%ST%\relay_refusal_repair.py" --listen 8787 --upstream %CN% --max-steps 4
timeout /t 1 >nul
start "wb-relay-ai" /min "%PY%" "%ST%\relay_refusal_repair.py" --listen 8788 --upstream %AI% --max-steps 4
timeout /t 2 >nul

echo  health check:
powershell -NoProfile -Command "foreach($p in 8787,8788){ try { $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 \"http://127.0.0.1:$p/__relay/health\"; Write-Host ('    ' + $p + '  ' + $r.Content) } catch { Write-Host ('    ' + $p + '  DOWN') } }"

echo.
echo  Next: run 6-endpoint.bat, then restart the app(s).
echo.
pause
exit /b 0