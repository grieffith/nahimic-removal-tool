# Nahimic Removal Tool

A standalone Windows batch utility for removing recognized Nahimic audio software and optionally uninstalling its associated effect driver packages, without deliberately targeting the main Realtek or Microsoft audio drivers.

**Version:** 0.1.0 (preview) · **License:** MIT · **Target:** Windows 10 / 11

> [!WARNING]
> Experimental system utility. The Windows removal workflow has not yet been validated on physical hardware. Removing audio effects or extensions can affect speaker tuning, headphone detection, microphone processing, or endpoint routing. Create a restore point and obtain your manufacturer's audio installer before making changes.

## Features

- Read-only scan of recognized Nahimic services, Store apps, provisioned apps and driver packages.
- Disable recognized Nahimic services without deleting their service registrations.
- Remove matched Microsoft Store apps and their provisioning for new accounts.
- Optional, separately confirmed removal of narrowly matched A-Volute/Nahimic driver packages.
- Export targeted driver packages before removal; skip a package if export fails.
- Save service configuration, before/after inventories and operation logs locally.
- No downloads, third-party executables, forced driver deletion, automatic reboot or Windows Update blocking.

## Requirements

- Windows 10 or Windows 11 with Windows PowerShell 5.1 and built-in PnPUtil/DISM tools.
- Administrator access.
- A system restore point and the correct OEM audio driver installer for recovery.

Windows 10/11 are the intended targets, not a tested compatibility list. OEM audio implementations vary.

## Download

Download [NahimicRemoval.bat](./NahimicRemoval.bat) from this repository using the raw download button on its file page. Alternatively, choose **Code > Download ZIP** and extract the archive.

## Usage

1. Right-click `NahimicRemoval.bat` and select **Run as administrator**.
2. Choose **1** to inspect the system without changes.
3. Review the scan and create a Windows restore point.
4. Choose **2** for app removal and service disabling. Type `REMOVE` only if you want to proceed.
5. Restart Windows and test playback and recording.
6. If Nahimic driver packages remain and you specifically want to remove them, run the tool again and choose **3**. This is optional and carries additional audio compatibility risk.
7. Restart, scan again, and test speakers, headphones and microphone.

| Option | Action |
| --- | --- |
| 1 | Scan only |
| 2 | Remove recognized Store apps and disable recognized services |
| 3 | Optionally remove eligible effect/extension packages |
| 4 | Exit |

## What is protected?

Driver removal requires all of the following: an OEM INF, a recognized provider, a matching original INF filename, a permitted software-component/extension/APO class, and a non-boot-critical package. Packages whose provider identifies Realtek or Microsoft are excluded. Core MEDIA-class driver packages are not removal targets.

This is a conservative filter, not a guarantee that every audio feature will remain functional. It does not lock audio endpoints, replace Realtek drivers, or change default playback devices.

Unknown components, traditional desktop/MSI installations, unmatched services and combined OEM packages may remain. If a driver or app returns after an OEM update or Windows Update, scan again; this project does not prevent reinstallation.

## Backup and recovery

Each confirmed operation creates a separate directory inside:

`%ProgramData%\NahimicRemovalTool\`

It contains a pre-operation inventory, service registry exports, and, where applicable, an operation log, post-operation inventory and exported drivers.

If audio stops working:

1. Restart the computer and check **Settings > System > Sound**.
2. Reinstall the official audio package from your PC manufacturer's support site.
3. If needed, use the System Restore point made before removal.
4. An exported driver can be offered back to Windows with the following command from an elevated Command Prompt. Replace the example path with your actual run folder:

   ```bat
   pnputil /add-driver "C:\ProgramData\NahimicRemovalTool\run-EXAMPLE\drivers\*.inf" /subdirs /install
   ```

   Windows may choose a different driver depending on driver ranking and device compatibility.

The registry exports and `before.json` record original service settings; a knowledgeable administrator can use them to restore the affected service configuration. Prefer the OEM installer or System Restore. App packages and licensing are not backed up; reinstall the official app via the Microsoft Store or OEM installer. There is no automatic full rollback.

## Troubleshooting and bug reports

Open an issue with your Windows version, laptop/motherboard model, audio driver provider, selected option and relevant error messages. Include a redacted log if useful; review it for device IDs, usernames or other private details before sharing. Do not post your full driver backup.

## Development status

This is an initial source preview. The batch launcher and package contents have been statically reviewed, but the PowerShell payload and Windows-specific operations require runtime testing. Test on a disposable Windows VM first, then on supported hardware before recommending this tool as stable.

## References

- [Microsoft: PnPUtil command syntax](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax)
- [Microsoft: Uninstalling devices and driver packages](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/using-device-manager-to-uninstall-devices-and-driver-packages)
- [Microsoft: Remove-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/remove-appxpackage)
- [Microsoft: Remove-AppxProvisionedPackage](https://learn.microsoft.com/en-us/powershell/module/dism/remove-appxprovisionedpackage)

## License and disclaimer

Released under the [MIT License](./LICENSE). This is an independent community project, not endorsed by Nahimic, A-Volute, Realtek, Microsoft or any PC manufacturer. Product names are used only to identify compatibility and removal targets. Use at your own risk.
