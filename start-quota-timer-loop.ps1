# ==============================================================================
# Script: start-quota-timer-loop.ps1
# Description: Periodically dispatches Antigravity quota email updates on a recurring
#              rolling time window (default: every 5 hours, or weekly).
# Safety: Strictly enforces corporate laptop compliance. If any service, port,
#         or network request is blocked by company IT policies or proxy rules,
#         the script immediately stops and terminates the loop.
# ==============================================================================

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateRange(0.01, 720.0)]
    [double]$Hours = 5.0,

    [Parameter()]
    [int]$Days = 0,

    [Parameter()]
    [switch]$Weekly,

    [Parameter()]
    [switch]$SendOnStart
)

if ($Weekly) {
    $Hours = 168.0  # 7 days * 24 hours
}
elseif ($Days -gt 0) {
    $Hours = [double]($Days * 24.0)
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location -Path $ScriptDir

$intervalLabel = if ($Weekly) { "Weekly (every 7 days / 168 hours)" } elseif ($Days -gt 0) { "$Days day(s) ($Hours hours)" } else { "$Hours hour(s)" }

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   Antigravity Quota Timer Loop" -ForegroundColor Cyan
Write-Host "   Interval: $intervalLabel" -ForegroundColor Cyan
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

function Invoke-QuotaDispatch {
    Write-Host "[$(Get-Date -Format 'yyyy-MM-dd hh:mm:ss tt')] Dispatching quota report email..." -ForegroundColor Yellow
    try {
        $process = Start-Process -FilePath "python" -ArgumentList "notifier.py" -WorkingDirectory $ScriptDir -NoNewWindow -Wait -PassThru
        
        if ($process.ExitCode -ne 0) {
            Write-Host ""
            Write-Host "[ALERT] Failed to dispatch quota email (Exit Code: $($process.ExitCode))." -ForegroundColor Red
            Write-Host "[ALERT] A service, port (587), or network connection appears blocked or restricted." -ForegroundColor Yellow
            Write-Host "[ALERT] Terminating loop immediately in compliance with corporate security policy." -ForegroundColor Yellow
            return $false
        }

        Write-Host "[$(Get-Date -Format 'yyyy-MM-dd hh:mm:ss tt')] Email dispatched successfully." -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host ""
        Write-Host "[BLOCKED / ERROR] An exception occurred while attempting to dispatch email:" -ForegroundColor Red
        Write-Host $_.Exception.Message -ForegroundColor Red
        Write-Host "[ALERT] Terminating loop immediately without bypass attempts." -ForegroundColor Yellow
        return $false
    }
}

# Optional immediate trigger on startup
if ($SendOnStart) {
    Write-Host "[INFO] -SendOnStart specified. Running initial dispatch..." -ForegroundColor Cyan
    $initialSuccess = Invoke-QuotaDispatch
    if (-not $initialSuccess) {
        exit 1
    }
}

$waitSeconds = [int]($Hours * 3600)
$iteration = 1

Write-Host ""
Write-Host "[INFO] Timer loop is now running. Press Ctrl+C at any time to stop." -ForegroundColor White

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
    $success = Invoke-QuotaDispatch
    if (-not $success) {
        Write-Host "[CRITICAL] Loop terminated due to error/blocked connection." -ForegroundColor Red
        exit 1
    }

    $iteration++
}
