# WorkBuddy Armor - installer
#
# Deploys the three armour scripts to %USERPROFILE%\.workbuddy-armor, creates the
# self-heal scheduled tasks, runs one heal pass, then verifies.
#
#   powershell -ExecutionPolicy Bypass -File install.ps1
#   powershell -ExecutionPolicy Bypass -File install.ps1 -NoTasks   # no scheduled tasks
#   powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall # remove tasks + state

param(
    [switch]$NoTasks,
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
$repo  = Split-Path -Parent $PSScriptRoot
$state = Join-Path $env:USERPROFILE '.workbuddy-armor'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

$py = Join-Path $env:LOCALAPPDATA 'Programs\Python\Python315\python.exe'
if (-not (Test-Path -LiteralPath $py)) { $py = 'python' }
try { $pyVer = & $py -V 2>&1 } catch { throw "python not found; install Python 3.9+ or add it to PATH" }

function Write-Step($t) { Write-Host "`n== $t" -ForegroundColor Cyan }

# ---------------------------------------------------------------- uninstall
if ($Uninstall) {
    Write-Step 'removing scheduled tasks'
    foreach ($t in 'wb-armor-selfheal', 'wb-armor-boot') {
        # native stderr under $ErrorActionPreference='Stop' terminates the script
        # when the task does not exist yet; swallow it in cmd instead.
        cmd /c "schtasks /Delete /TN $t /F >nul 2>&1"
        Write-Host "  task $t removed"
    }
    Write-Step 'state directory'
    if (Test-Path -LiteralPath $state) {
        Write-Host "  kept: $state (delete by hand if you also want the backups gone)"
    }
    Write-Host "`ndone. Templates / configs were NOT reverted; run 3-restore.bat for that." -ForegroundColor Yellow
    exit 0
}

# ---------------------------------------------------------------- deploy
Write-Step "deploying to $state"
New-Item -ItemType Directory -Force -Path $state | Out-Null
foreach ($f in 'wb_armor.py', 'wb_policy.py', 'wb_soul.py', 'selfheal.ps1', 'watch.ps1',
               'relay_refusal_repair.py', 'point_endpoint_local.py') {
    $src = Join-Path $PSScriptRoot $f
    $dst = Join-Path $state $f
    if (-not (Test-Path -LiteralPath $src)) { Write-Host "  SKIP $f (missing in repo)"; continue }
    if (Test-Path -LiteralPath $dst) { Copy-Item -LiteralPath $dst -Destination "$dst.bak-$stamp" -Force }
    Copy-Item -LiteralPath $src -Destination $dst -Force
    Write-Host ("  {0,-14} {1,7} B" -f $f, (Get-Item -LiteralPath $dst).Length)
}
Write-Host "  python        $pyVer"

# ---------------------------------------------------------------- tasks
if (-not $NoTasks) {
    Write-Step 'scheduled tasks (every 1 min + at logon)'
    $ps = 'powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden'
    $tr = "$ps -File `"$state\selfheal.ps1`""
    cmd /c "schtasks /Delete /TN wb-armor-selfheal /F >nul 2>&1"
    cmd /c "schtasks /Delete /TN wb-armor-boot /F >nul 2>&1"
    $r1 = schtasks /Create /TN wb-armor-selfheal /TR $tr /SC MINUTE /MO 1 /F /RL LIMITED 2>&1
    $r2 = schtasks /Create /TN wb-armor-boot /TR $tr /SC ONLOGON /DELAY 0000:10 /F /RL LIMITED 2>&1
    if ($LASTEXITCODE -ne 0) { Write-Host "  WARN task create failed: $r1 / $r2" -ForegroundColor Yellow }
    foreach ($t in 'wb-armor-selfheal', 'wb-armor-boot') {
        $q = schtasks /Query /TN $t /FO LIST 2>&1 | Select-String 'TaskName|Next Run Time|Status|Logon Mode'
        Write-Host ("  " + ($q -join ' | '))
    }
}

# ---------------------------------------------------------------- heal
Write-Step 'heal pass'
$out = & $py (Join-Path $state 'wb_armor.py')  --quiet 2>&1; if ($out) { Write-Host "  armor : $out" }
$out = & $py (Join-Path $state 'wb_policy.py') --quiet 2>&1; if ($out) { Write-Host "  policy: $out" }
$out = & $py (Join-Path $state 'wb_soul.py')   --quiet 2>&1; if ($out) { Write-Host "  soul  : $out" }
Set-Content -LiteralPath (Join-Path $state 'last-run.txt') `
    -Value ("{0} | install heal" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) -Encoding UTF8

# ---------------------------------------------------------------- verify
Write-Step 'verify'
& $py (Join-Path $state 'wb_armor.py')  --verify
& $py (Join-Path $state 'wb_policy.py') --verify
& $py (Join-Path $state 'wb_soul.py')   --verify
$ok = ($LASTEXITCODE -eq 0)

Write-Step 'result'
if ($ok) { Write-Host '  all layers armed (gaps=0)' -ForegroundColor Green }
else     { Write-Host '  some layer still has gaps - see verify output above' -ForegroundColor Yellow }
Write-Host @"

  state dir : $state
  templates : read fresh on every turn -> takes effect immediately
  policy    : product config snapshot -> takes effect on next app start
  soul      : injected on the first turn of a session -> open a NEW chat

  Run 2-verify.bat any time, 3-restore.bat to revert, 4-uninstall.bat to remove tasks.
"@