@echo off
setlocal
title Nahimic Removal Tool v0.1.0
set "NAHIMIC_TOOL_SELF=%~f0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -Command "$p=[Security.Principal.WindowsPrincipal]([Security.Principal.WindowsIdentity]::GetCurrent()); if(-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){exit 5}; $s=Get-Content -LiteralPath $env:NAHIMIC_TOOL_SELF -Raw; $m='#'+' BEGIN_POWERSHELL'; $i=$s.IndexOf($m); if($i -lt 0){exit 1}; & ([scriptblock]::Create($s.Substring($i+$m.Length)))"
set "rc=%errorlevel%"
if "%rc%"=="5" echo Please right-click this file and select Run as administrator.
echo.
pause
exit /b %rc%
# BEGIN_POWERSHELL
$ErrorActionPreference = 'Stop'
$serviceNames = @('NahimicService','NahimicSvc32','NahimicSvc64')
$appPattern = '^(A-Volute\.Nahimic|Nahimic)$'
$provisionedPattern = '^(A-Volute\.Nahimic|Nahimic)_'
$vendorPattern = '^(A[- ]?Volute|Nahimic)(?:\s|,|$)'
$infPattern = '^(A[-_]?Volute|Nahimic).*\.inf$'
$allowedClasses = @('SoftwareComponent','Extension','AudioProcessingObject')
$script:failures = 0

function Get-Inventory {
    $services = @(Get-CimInstance Win32_Service | Where-Object { $_.Name -in $serviceNames })
    $apps = @(Get-AppxPackage -AllUsers | Where-Object { $_.Name -match $appPattern } | Sort-Object PackageFullName -Unique)
    $provisioned = @(Get-AppxProvisionedPackage -Online | Where-Object {
        $_.DisplayName -match $appPattern -and $_.PackageName -match $provisionedPattern
    })
    $drivers = @(Get-WindowsDriver -Online | Where-Object {
        $_.ProviderName -match $vendorPattern -or
        [IO.Path]::GetFileName($_.OriginalFileName) -match $infPattern
    })
    $eligible = @($drivers | Where-Object {
        $_.Driver -match '^oem[0-9]+\.inf$' -and
        $_.ProviderName -match $vendorPattern -and
        $_.ProviderName -notmatch 'Realtek|Microsoft' -and
        [IO.Path]::GetFileName($_.OriginalFileName) -match $infPattern -and
        $_.ClassName -in $allowedClasses -and
        -not $_.BootCritical
    })
    $audio = @(Get-CimInstance Win32_PnPSignedDriver | Where-Object {
        $_.DeviceClass -eq 'MEDIA' -or $_.DeviceClass -eq 'AudioEndpoint'
    } | Select-Object DeviceName,DriverProviderName,DriverVersion,InfName)
    [pscustomobject]@{Services=$services; Apps=$apps; Provisioned=$provisioned; Drivers=$drivers; Eligible=$eligible; Audio=$audio}
}

function Show-Inventory($inventory) {
    Write-Host ("`nServices found: " + $inventory.Services.Count) -ForegroundColor Cyan
    $inventory.Services | Format-Table Name,State,StartMode -AutoSize | Out-Host
    Write-Host ("Installed apps: " + $inventory.Apps.Count) -ForegroundColor Cyan
    $inventory.Apps | Format-Table Name,PackageFullName -AutoSize | Out-Host
    Write-Host ("Provisioned apps: " + $inventory.Provisioned.Count) -ForegroundColor Cyan
    $inventory.Provisioned | Format-Table DisplayName,PackageName -AutoSize | Out-Host
    Write-Host ("Related driver packages: " + $inventory.Drivers.Count) -ForegroundColor Cyan
    $inventory.Drivers | Select-Object Driver,ProviderName,ClassName,@{n='Original INF';e={[IO.Path]::GetFileName($_.OriginalFileName)}} | Format-Table -AutoSize | Out-Host
    Write-Host ("Eligible for optional removal: " + $inventory.Eligible.Count) -ForegroundColor Cyan
    $inventory.Eligible | Format-Table Driver,ProviderName,ClassName -AutoSize | Out-Host
    Write-Host 'Audio driver snapshot (not removal targets):' -ForegroundColor Cyan
    $inventory.Audio | Format-Table -AutoSize | Out-Host
}

function New-RunFolder($inventory) {
    $root = Join-Path $env:ProgramData 'NahimicRemovalTool'
    $folder = Join-Path $root ('run-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
    New-Item -Path $folder -ItemType Directory -Force | Out-Null
    $inventory | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $folder 'before.json') -Encoding UTF8
    foreach ($service in $inventory.Services) {
        # Export service configuration before modifying startup settings.
        $key = 'HKLM\SYSTEM\CurrentControlSet\Services\' + $service.Name
        & reg.exe export $key (Join-Path $folder ($service.Name + '.reg')) /y | Out-Host
        if ($LASTEXITCODE -ne 0) { throw ('Could not back up service ' + $service.Name + '. No removal started.') }
    }
    return $folder
}

function Report-Failure([string]$message) {
    $script:failures++
    Write-Warning $message
}

function Remove-AppsAndDisableServices($inventory) {
    foreach ($service in $inventory.Services) {
        try {
            Set-Service -Name $service.Name -StartupType Disabled
            Stop-Service -Name $service.Name -ErrorAction Stop
            Write-Host ('Disabled service: ' + $service.Name)
        } catch { Report-Failure ('Service ' + $service.Name + ': ' + $_.Exception.Message) }
    }
    foreach ($app in $inventory.Apps) {
        try {
            Remove-AppxPackage -Package $app.PackageFullName -AllUsers -ErrorAction Stop
            Write-Host ('Removed app: ' + $app.Name)
        } catch { Report-Failure ('App ' + $app.Name + ': ' + $_.Exception.Message) }
    }
    foreach ($app in $inventory.Provisioned) {
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $app.PackageName -ErrorAction Stop | Out-Host
            Write-Host ('Removed provisioning: ' + $app.DisplayName)
        } catch { Report-Failure ('Provisioning ' + $app.DisplayName + ': ' + $_.Exception.Message) }
    }
}

function Remove-EligibleDrivers($inventory, [string]$folder) {
    foreach ($driver in $inventory.Eligible) {
        try {
            # Recheck against a fresh inventory to avoid acting on a stale OEM INF.
            $now = Get-Inventory
            $match = @($now.Eligible | Where-Object {
                $_.Driver -eq $driver.Driver -and
                $_.OriginalFileName -eq $driver.OriginalFileName -and
                $_.ProviderName -eq $driver.ProviderName -and
                $_.ClassName -eq $driver.ClassName
            })
            if ($match.Count -ne 1) { throw 'Package identity changed; skipped.' }
            $target = $match[0].Driver
            $backup = Join-Path $folder ('drivers\' + $target)
            New-Item -Path $backup -ItemType Directory -Force | Out-Null
            & pnputil.exe /export-driver $target $backup | Out-Host
            if ($LASTEXITCODE -ne 0 -or -not @(Get-ChildItem -LiteralPath $backup -Recurse -Filter '*.inf' -File).Count) {
                throw 'Driver backup failed; package was not removed.'
            }
            # Deliberately omit /force and /reboot.
            & pnputil.exe /delete-driver $target /uninstall | Out-Host
            $code = $LASTEXITCODE
            if ($code -notin @(0,3010)) { throw ('PnPUtil returned ' + $code + '. Check the output.') }
            Write-Host ('Driver removal requested: ' + $target)
        } catch { Report-Failure ('Driver ' + $driver.Driver + ': ' + $_.Exception.Message) }
    }
}

try {
    if ([Environment]::OSVersion.Version.Major -lt 10) { throw 'Windows 10 or Windows 11 is required.' }
    Write-Host 'NAHIMIC REMOVAL TOOL v0.1.0 (PREVIEW)' -ForegroundColor Cyan
    Write-Host '1. Scan only (no system changes)'
    Write-Host '2. Remove matched Store apps and disable matched services'
    Write-Host '3. Optional: remove strictly matched Nahimic driver packages'
    Write-Host '4. Exit'
    $choice = Read-Host 'Choose an option'
    if ($choice -notin @('1','2','3')) { exit 0 }
    $inventory = Get-Inventory
    Show-Inventory $inventory
    if ($choice -eq '1') { exit 0 }
    if ($choice -eq '2' -and ($inventory.Services.Count + $inventory.Apps.Count + $inventory.Provisioned.Count) -eq 0) {
        Write-Host 'No matched services or apps found.'; exit 0
    }
    if ($choice -eq '3' -and $inventory.Eligible.Count -eq 0) {
        Write-Host 'No driver packages meet the strict removal criteria.'; exit 0
    }
    Write-Warning 'Audio effects or device routing may change. Close audio applications.'
    Write-Warning 'Create a Windows restore point and have your OEM audio installer ready before continuing.'
    Write-Host 'Read README.md for recovery instructions. App removal is not automatically reversible.'
    if ((Read-Host 'To confirm you have prepared recovery and want to proceed, type REMOVE') -cne 'REMOVE') {
        Write-Host 'Cancelled. No system changes made.'; exit 0
    }
    $folder = New-RunFolder $inventory
    Start-Transcript -Path (Join-Path $folder 'run.log') | Out-Null
    try {
        if ($choice -eq '2') { Remove-AppsAndDisableServices $inventory }
        if ($choice -eq '3') { Remove-EligibleDrivers $inventory $folder }
        try {
            $after = Get-Inventory
            $after | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $folder 'after.json') -Encoding UTF8
            Show-Inventory $after
            if ($choice -eq '2' -and (@($after.Services | Where-Object { $_.State -ne 'Stopped' -or $_.StartMode -ne 'Disabled' }).Count + $after.Apps.Count + $after.Provisioned.Count) -gt 0) {
                Report-Failure 'Some matched apps or active services remain.'
            }
            if ($choice -eq '3' -and $after.Eligible.Count -gt 0) {
                Report-Failure 'Some eligible packages remain; reboot and scan again.'
            }
        } catch { Report-Failure ('Post-operation scan failed: ' + $_.Exception.Message) }
        Write-Host ('Backup and log folder: ' + $folder)
        Write-Host 'Restart Windows manually, run Scan again, and test speakers, headphones and microphone.'
        if ($script:failures -gt 0) { Write-Warning ('Finished with ' + $script:failures + ' reported issue(s).') }
        else { Write-Host 'Selected operation completed. Audio functionality has not been verified.' -ForegroundColor Green }
    } finally { Stop-Transcript | Out-Null }
    if ($script:failures -gt 0) { exit 1 }
    exit 0
} catch {
    Write-Host ('ERROR: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
}
