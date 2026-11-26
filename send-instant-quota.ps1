# ==============================================================================
# Script: send-instant-quota.ps1
# Description: Fetches current Antigravity quota details and immediately dispatches
#              an email report.
# Safety: Strictly enforces corporate laptop compliance. If any service, port,
#         or credential is blocked or denied by company IT policy, the script
#         immediately terminates without attempting any bypass or workaround.
# ==============================================================================

[CmdletBinding()]
param()

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location -Path $ScriptDir

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   Antigravity Instant Quota Dispatcher" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Check Python availability
$pythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pythonCmd) {
    Write-Host "[ERROR] Python was not found in system PATH." -ForegroundColor Red
    Write-Host "Terminating immediately." -ForegroundColor Red
    exit 1
}

# 2. Check config.ini existence
$configFile = Join-Path $ScriptDir "config.ini"
if (-not (Test-Path -Path $configFile)) {
    Write-Host "[ERROR] Missing config.ini file at: $configFile" -ForegroundColor Red
    Write-Host "Terminating immediately." -ForegroundColor Red
    exit 1
}

# 3. Execute quota notification
Write-Host "[INFO] Requesting instant quota details and sending email..." -ForegroundColor Yellow

try {
    $process = Start-Process -FilePath "python" -ArgumentList "notifier.py" -WorkingDirectory $ScriptDir -NoNewWindow -Wait -PassThru

    if ($process.ExitCode -ne 0) {
        Write-Host ""
        Write-Host "[ALERT] Failed to dispatch quota email (Exit Code: $($process.ExitCode))." -ForegroundColor Red
        Write-Host "[ALERT] If SMTP port 587 or network access to smtp.gmail.com was blocked by company security/firewall," -ForegroundColor Yellow
        Write-Host "[ALERT] no attempt to bypass will be made. Terminating program immediately." -ForegroundColor Yellow
        exit $process.ExitCode
    }

    Write-Host ""
    Write-Host "[SUCCESS] Instant quota email dispatched successfully!" -ForegroundColor Green
    exit 0
}
catch {
    Write-Host ""
    Write-Host "[BLOCKED / ERROR] An exception occurred while running the dispatcher:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host "[NOTICE] Terminating script immediately as instructed." -ForegroundColor Yellow
    exit 1
}
