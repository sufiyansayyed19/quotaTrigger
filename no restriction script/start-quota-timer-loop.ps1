# ==============================================================================
# Script: start-quota-timer-loop.ps1 (Unrestricted / Persistent Mode)
# Location: no restriction script/
# Description: Recurring loop that dispatches Antigravity quota emails on a
#              rolling window.
# Behavior: Fully persistent. Does not exit or kill the schedule on transient
#           errors or failed network cycles; it logs and keeps running.
# ==============================================================================

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [double]$Hours = 5.0,

    [Parameter()]
    [int]$Days = 0,

    [Parameter()]
    [switch]$Weekly,

    [Parameter()]
    [switch]$SendOnStart,

    [Parameter()]
    [int]$RetryOnFailDelayMinutes = 5
)

if ($Weekly) {
    $Hours = 168.0  # 7 days * 24 hours
}
elseif ($Days -gt 0) {
    $Hours = [double]($Days * 24.0)
}

# Resolve parent project directory for notifier.py and config.ini
$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location -Path $ProjectRoot

$intervalLabel = if ($Weekly) { "Weekly (every 7 days / 168 hours)" } elseif ($Days -gt 0) { "$Days day(s) ($Hours hours)" } else { "$Hours hour(s)" }

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   Antigravity Quota Timer Loop (Continuous / Persistent)" -ForegroundColor Cyan
Write-Host "   Interval: $intervalLabel" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

function Invoke-DispatchWithRetry {
    param([int]$MaxAttempts = 3)

    for ($i = 1; $i -le $MaxAttempts; $i++) {
        Write-Host "[$(Get-Date -Format 'yyyy-MM-dd hh:mm:ss tt')] Dispatch attempt $i/$MaxAttempts..." -ForegroundColor Yellow
        try {
            $process = Start-Process -FilePath "python" -ArgumentList "notifier.py" -WorkingDirectory $ProjectRoot -NoNewWindow -Wait -PassThru
            if ($process.ExitCode -eq 0) {
                Write-Host "[$(Get-Date -Format 'yyyy-MM-dd hh:mm:ss tt')] Email dispatched successfully." -ForegroundColor Green
                return $true
            }
        }
        catch {
            Write-Host "[WARNING] Dispatch exception: $($_.Exception.Message)" -ForegroundColor Yellow
        }

        if ($i -lt $MaxAttempts) {
            Start-Sleep -Seconds 10
        }
    }
    return $false
}

if ($SendOnStart) {
    Write-Host "[INFO] -SendOnStart enabled. Running initial dispatch..." -ForegroundColor Cyan
    [void](Invoke-DispatchWithRetry)
}

$waitSeconds = [int]($Hours * 3600)
$iteration = 1

Write-Host ""
Write-Host "[INFO] Persistent loop active. Press Ctrl+C at any time to exit." -ForegroundColor White

while ($true) {
    $now = Get-Date
    $nextRun = $now.AddSeconds($waitSeconds)

    Write-Host ""
    Write-Host "----------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host " Cycle #$iteration" -ForegroundColor Cyan
    Write-Host " Current Time : $($now.ToString('yyyy-MM-dd hh:mm:ss tt'))"
    Write-Host " Next Trigger : $($nextRun.ToString('yyyy-MM-dd hh:mm:ss tt')) (in $Hours hours)"
    Write-Host "----------------------------------------------------------" -ForegroundColor DarkGray

    Start-Sleep -Seconds $waitSeconds

    Write-Host ""
    $success = Invoke-DispatchWithRetry

    if (-not $success) {
        Write-Host "[WARNING] Cycle #$iteration could not send email (temporary failure). Loop continues." -ForegroundColor Yellow
    }

    $iteration++
}
