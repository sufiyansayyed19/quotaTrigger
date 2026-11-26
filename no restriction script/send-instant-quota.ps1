# ==============================================================================
# Script: send-instant-quota.ps1 (Unrestricted / Persistent Mode)
# Location: no restriction script/
# Description: Fetches live Antigravity quota metrics and dispatches email report.
# Behavior: Includes automatic retry logic with backoff for transient network
#           drops or SMTP timeouts.
# ==============================================================================

[CmdletBinding()]
param(
    [Parameter()]
    [int]$MaxRetries = 3,

    [Parameter()]
    [int]$RetryDelaySeconds = 10
)

# Resolve parent project directory for notifier.py and config.ini
$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location -Path $ProjectRoot

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   Antigravity Instant Quota Dispatcher (Resilient)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

$attempt = 1
$dispatched = $false

while ($attempt -le $MaxRetries -and -not $dispatched) {
    Write-Host "[Attempt $attempt of $MaxRetries] Dispatching quota report email..." -ForegroundColor Yellow

    try {
        $process = Start-Process -FilePath "python" -ArgumentList "notifier.py" -WorkingDirectory $ProjectRoot -NoNewWindow -Wait -PassThru

        if ($process.ExitCode -eq 0) {
            Write-Host "[SUCCESS] Quota report email dispatched successfully!" -ForegroundColor Green
            $dispatched = $true
            exit 0
        }
        else {
            Write-Host "[WARNING] Dispatch failed with exit code $($process.ExitCode)." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "[WARNING] Execution error: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    if (-not $dispatched -and $attempt -lt $MaxRetries) {
        Write-Host "Retrying in $RetryDelaySeconds second(s)..." -ForegroundColor DarkGray
        Start-Sleep -Seconds $RetryDelaySeconds
    }

    $attempt++
}

if (-not $dispatched) {
    Write-Host ""
    Write-Host "[FAILED] Unable to dispatch email after $MaxRetries attempt(s)." -ForegroundColor Red
    exit 1
}
