# Require Administrator privileges
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning "Please run PowerShell as Administrator first!"
    break
}

Clear-Host
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "      WINDOWS DRIVER BACKUP & RESTORE     " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "[1] Backup all drivers"
Write-Host "[2] Restore all drivers"
Write-Host "[Q] Quit"
Write-Host ""

$choice = Read-Host "Select an option (1, 2, or Q)"

switch ($choice) {
    "1" {
        Write-Host "`nChoose Backup Mode:" -ForegroundColor Cyan
        Write-Host "[1] Online Anonymous Cloud (24-hour auto-delete, max 1 GB)"
        Write-Host "[2] Offline Folder / USB"
        $mode = Read-Host "Select mode (1 or 2)"

        if ($mode -eq "1") {
            $tempDir = Join-Path $env:TEMP "DriverBackup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
            $zipPath = "$tempDir.zip"

            try {
                New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
                Write-Host "`nExporting drivers temporarily... Please wait." -ForegroundColor Yellow
                Export-WindowsDriver -Online -Destination $tempDir | Out-Null

                Write-Host "Compressing drivers into archive..." -ForegroundColor Yellow
                Compress-Archive -Path "$tempDir\*" -DestinationPath $zipPath -Force

                $fileSizeMB = [math]::Round((Get-Item $zipPath).Length / 1MB, 2)
                if ($fileSizeMB -gt 1000) {
                    throw "Archive size ($fileSizeMB MB) exceeds the 1 GB (1000 MB) cloud limit."
                }

                Write-Host "Uploading ($fileSizeMB MB) anonymously to 24-hour cloud storage..." -ForegroundColor Yellow
                $downloadUrl = curl.exe -s -f `
                    -F "reqtype=fileupload" `
                    -F "time=24h" `
                    -F "fileToUpload=@$zipPath" `
                    "https://catbox.moe"

                if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($downloadUrl) -or -not ($downloadUrl -match "^https?://")) {
                    throw "Cloud upload failed or no internet connection."
                }

                $downloadUrl = $downloadUrl.Trim()

                Write-Host "`n[DONE] Anonymous cloud backup complete! Auto-deletes in 24 hours." -ForegroundColor Green
                Write-Host "Save this Download URL to restore:" -ForegroundColor Cyan
                Write-Host $downloadUrl -ForegroundColor White

                # Clean up local temp files after successful upload
                Remove-Item -Path $tempDir, $zipPath -Recurse -Force -ErrorAction SilentlyContinue
            }
            catch {
                Write-Warning "`nCloud backup failed: $($_.Exception.Message)"
                Write-Host "Falling back to Offline Backup..." -ForegroundColor Yellow

                $dest = Read-Host "Enter offline destination path (e.g., E:\DriverBackup)"
                if (-not (Test-Path -Path $dest)) {
                    New-Item -ItemType Directory -Path $dest -Force | Out-Null
                }

                if (Test-Path -Path $tempDir) {
                    Copy-Item -Path "$tempDir\*" -Destination $dest -Recurse -Force
                    Remove-Item -Path $tempDir, $zipPath -Recurse -Force -ErrorAction SilentlyContinue
                } else {
                    Export-WindowsDriver -Online -Destination $dest | Out-Null
                }
                Write-Host "`n[DONE] Fallback offline backup saved to '$dest'!" -ForegroundColor Green
            }
        }
        else {
            $dest = Read-Host "Enter destination path (e.g., E:\DriverBackup)"
            if (-not (Test-Path -Path $dest)) {
                New-Item -ItemType Directory -Path $dest -Force | Out-Null
            }
            Write-Host "`nExporting drivers to '$dest'... Please wait." -ForegroundColor Yellow
            Export-WindowsDriver -Online -Destination $dest | Out-Null
            Write-Host "`n[DONE] All third-party drivers backed up!" -ForegroundColor Green
        }
    }

    "2" {
        Write-Host "`nChoose Restore Mode:" -ForegroundColor Cyan
        Write-Host "[1] Online Anonymous Cloud (from 24-hour URL)"
        Write-Host "[2] Offline Folder / USB"
        $mode = Read-Host "Select mode (1 or 2)"

        if ($mode -eq "1") {
            $downloadUrl = (Read-Host "Paste your 24-hour Download URL").Trim()

            $tempZip = Join-Path $env:TEMP "DriverRestore_$(Get-Date -Format 'yyyyMMdd_HHmmss').zip"
            $extractDir = Join-Path $env:TEMP "DriverRestore_$(Get-Date -Format 'yyyyMMdd_HHmmss')"

            try {
                if (-not ($downloadUrl -match "^https?://")) {
                    throw "Invalid URL format."
                }

                Write-Host "`nDownloading driver archive from cloud..." -ForegroundColor Yellow
                curl.exe -s -f -L "$downloadUrl" -o "$tempZip"

                if ($LASTEXITCODE -ne 0 -or -not (Test-Path $tempZip) -or (Get-Item $tempZip).Length -eq 0) {
                    throw "Download failed (link may have expired after 24h or you are offline)."
                }

                Write-Host "Extracting drivers..." -ForegroundColor Yellow
                Expand-Archive -Path $tempZip -DestinationPath $extractDir -Force

                Write-Host "Installing drivers... Please wait." -ForegroundColor Yellow
                pnputil.exe /add-driver "$extractDir\*.inf" /subdirs /install

                Remove-Item -Path $tempZip, $extractDir -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "`n[DONE] Cloud driver installation complete!" -ForegroundColor Green
            }
            catch {
                Write-Warning "`nCloud restore failed: $($_.Exception.Message)"
                Remove-Item -Path $tempZip, $extractDir -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "Falling back to Offline Restore..." -ForegroundColor Yellow

                $src = Read-Host "Enter offline folder path containing backed-up drivers (e.g., E:\DriverBackup)"
                if (Test-Path -Path $src) {
                    Write-Host "`nInstalling drivers from '$src'... Please wait." -ForegroundColor Yellow
                    pnputil.exe /add-driver "$src\*.inf" /subdirs /install
                    Write-Host "`n[DONE] Fallback driver installation complete!" -ForegroundColor Green
                } else {
                    Write-Host "`n[ERROR] Folder '$src' not found!" -ForegroundColor Red
                }
            }
        }
        else {
            $src = Read-Host "Enter folder path containing backed-up drivers (e.g., E:\DriverBackup)"
            if (Test-Path -Path $src) {
                Write-Host "`nInstalling drivers from '$src'... Please wait." -ForegroundColor Yellow
                pnputil.exe /add-driver "$src\*.inf" /subdirs /install
                Write-Host "`n[DONE] Driver installation complete!" -ForegroundColor Green
            } else {
                Write-Host "`n[ERROR] Folder '$src' not found!" -ForegroundColor Red
            }
        }
    }

    default {
        Write-Host "Exiting..."
    }
}
