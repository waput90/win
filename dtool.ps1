# Auto-elevate to Administrator if not already running as Admin
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "Please run PowerShell as Administrator first!"
    break
}

Clear-Host
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "      WINDOWS DRIVER BACKUP & RESTORE     " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "[1] Backup all drivers to a folder/USB"
Write-Host "[2] Restore all drivers from a folder/USB"
Write-Host "[Q] Quit"
Write-Host ""

$choice = Read-Host "Select an option (1, 2, or Q)"

switch ($choice) {
    "1" {
        $dest = Read-Host "Enter destination path (e.g., E:\DriverBackup)"
        if (-not (Test-Path -Path $dest)) {
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
        }
        Write-Host "`nExporting drivers to '$dest'... Please wait." -ForegroundColor Yellow
        Export-WindowsDriver -Online -Destination $dest
        Write-Host "`n[DONE] All third-party drivers backed up!" -ForegroundColor Green
    }
    "2" {
        $src = Read-Host "Enter folder path containing backed-up drivers (e.g., E:\DriverBackup)"
        if (Test-Path -Path $src) {
            Write-Host "`nInstalling drivers from '$src'... Please wait." -ForegroundColor Yellow
            pnputil.exe /add-driver "$src\*.inf" /subdirs /install
            Write-Host "`n[DONE] Driver installation complete!" -ForegroundColor Green
        } else {
            Write-Host "`n[ERROR] Folder '$src' not found!" -ForegroundColor Red
        }
    }
    default {
        Write-Host "Exiting..."
    }
}
