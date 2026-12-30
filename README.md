<div align="center">

# Nahimic Removal Tool

**Selective Nahimic cleanup for Windows audio.**

A standalone batch utility to inspect Nahimic components, disable recognized services, remove matched Store apps, and optionally uninstall eligible effect drivers — without deliberately targeting core Realtek or Microsoft audio drivers.

[![Version: 0.1.0 preview](https://img.shields.io/badge/version-0.1.0%20preview-E3A008?style=flat-square)](./CHANGELOG.md)
![Target: Windows 10 / 11](https://img.shields.io/badge/Windows-10%20%2F%2011-0078D4?style=flat-square)
[![License: MIT](https://img.shields.io/badge/license-MIT-2EA44F?style=flat-square)](./LICENSE)
![Dependencies: Windows built-in tools](https://img.shields.io/badge/dependencies-Windows%20built--in%20tools-555555?style=flat-square)

[![View and download BAT](https://img.shields.io/badge/Download-BAT%20file-238636?style=for-the-badge&logo=github&logoColor=white)](./NahimicRemoval.bat)

[Quick Start](#quick-start) · [Features](#features) · [Recovery](#backup-and-recovery) · [Report an Issue](https://github.com/grieffith/nahimic-removal-tool/issues)

</div>

---

> [!WARNING]
> **Experimental preview — not a stable release.** This tool has been statically reviewed but its Windows removal operations have not yet been runtime-tested. Audio effects, speaker tuning, headphone detection, routing or microphone processing may change after removal. Create a Windows restore point and obtain your PC manufacturer's audio installer before making changes. Test on a non-critical PC first.

## Features

| Feature | Description |
| :--- | :--- |
| **Read-only scan** | Lists recognized Nahimic services, installed and provisioned apps, related driver packages, and a snapshot of audio drivers. |
| **Service control** | Stops and disables matched services without deleting their registrations. |
| **App removal** | Removes matched Microsoft Store apps for existing users and their provisioning for new accounts. |
| **Selective driver removal** | Optional cleanup of eligible A-Volute/Nahimic software-component, extension and APO packages. |
| **Local backups** | Exports service settings and backs up targeted drivers before driver removal, with before/after inventories and logs. |
| **Standalone** | Uses Windows PowerShell and built-in Windows tools. No third-party executable installation or automatic downloads. |

### What is not targeted

- Core MEDIA-class audio driver packages and drivers whose providers identify Realtek or Microsoft.
- Unmatched or boot-critical driver packages.
- Windows Update settings, default playback devices and speaker/headphone endpoint configuration.

The tool does not force driver deletion or reboot the computer automatically. Its filters are conservative, **not a guarantee that every existing audio function will be preserved**.

---

## ▰ Requirements

- Windows 10 or Windows 11 with Windows PowerShell 5.1, PnPUtil and DISM.
- Administrator access, including for the read-only scan.
- A restore point and your original OEM audio installer before removal.

Windows 10 and 11 are intended targets, not a verified compatibility list. OEM implementations vary by laptop and motherboard.

## Quick Start

### 01 — Download the utility

1. Open [NahimicRemoval.bat](./NahimicRemoval.bat).
2. Select the **Download raw file** icon on the GitHub file page. If unavailable, return to the repository and choose **Code → Download ZIP**, then extract the archive.
3. Make sure the filename ends in `.bat`, not `.bat.txt`.

You do not need Git, Python or an external setup program to run the BAT.

### 02 — Run a read-only scan

1. Right-click the downloaded `NahimicRemoval.bat`.
2. Select **Run as administrator** and approve the Windows elevation prompt.
3. Choose option `1`.

The following is the **actual menu text**, reproduced from the script (not a screenshot of a completed run):

```text
NAHIMIC REMOVAL TOOL v0.1.0 (PREVIEW)
1. Scan only (no system changes)
2. Remove matched Store apps and disable matched services
3. Optional: remove strictly matched Nahimic driver packages
4. Exit
Choose an option:
```

| Option | Action | System changes |
| :---: | :--- | :--- |
| `1` | Scan detected components | No |
| `2` | Remove matched apps and disable matched services | Yes |
| `3` | Remove eligible driver packages | Yes — additional audio risk |
| `4` | Exit | No |

Review the results, especially the **Related driver packages**, **Eligible for optional removal**, and **Audio driver snapshot** sections. The scan is not proof that a component can be removed without affecting audio.

### 03 — Prepare recovery

Before selecting option 2 or 3:

1. Open Start and search for **Create a restore point**.
2. Open the System Protection tab. If protection is off, configure and enable it for your Windows system drive.
3. Select **Create**, name the point `Before Nahimic Removal`, and wait for confirmation.
4. Download the correct audio installer for your exact PC or motherboard model from its manufacturer's support website.

If you cannot prepare recovery, stop before making changes.

### 04 — Disable services and remove apps

1. Close audio applications, then run the BAT as administrator again.
2. Enter `2` and review the inventory.
3. If the detected targets and the warning are acceptable, type `REMOVE` exactly when prompted.

```text
To confirm you have prepared recovery and want to proceed, type REMOVE: REMOVE
```

Any other response cancels the operation. Wait for the result and note the backup folder. Restart Windows manually.

Test your **speakers, headphones and microphone** before continuing.

### 05 — Optional driver cleanup

If recognized driver packages remain and you specifically want to remove them:

1. Make sure recovery is prepared and basic audio works after step 04.
2. Reopen the BAT as administrator.
3. Select `3`, review the eligible packages and confirm with `REMOVE` only if you accept the risk.
4. Restart and run option `1` again. Test all playback and recording devices.

The utility exports a targeted driver package before deleting it and skips the package if the export fails. Driver cleanup is optional and can affect OEM audio features.

### Recommended workflow

```mermaid
flowchart TD
    A["Download BAT"] --> B["Run as administrator"]
    B --> C["Option 1: Read-only scan"]
    C --> D["Create restore point and obtain OEM installer"]
    D --> E["Option 2: Apps and services"]
    E --> F["Restart and test audio"]
    F --> G{"Optional driver removal needed?"}
    G -->|No| H["Scan again and finish"]
    G -->|Yes| I["Option 3: Review and remove eligible packages"]
    I --> J["Restart, scan and test audio"]
```

---

## ⚙ How driver filtering works

A package is eligible only when **all** of these criteria are met:

- Its published INF is an OEM package (`oem[number].inf`).
- Its provider and original INF filename both match the script's Nahimic/A-Volute patterns.
- Its provider does not identify Realtek or Microsoft.
- Its class is `SoftwareComponent`, `Extension` or `AudioProcessingObject`.
- It is not marked boot-critical.

Before deleting a candidate, the script checks its identity again and exports it using PnPUtil. No `/force` flag is used.

Unknown components, traditional desktop/MSI installations, unmatched services and combined OEM packages may remain. Windows Update or an OEM update can reinstall components. The utility does not block reinstallation.

## Backup and Recovery

Each confirmed operation creates a new folder under:

```text
%ProgramData%\NahimicRemovalTool\
```

Example output structure (contents depend on the selected operation and its outcome):

```text
run-YYYYMMDD-HHMMSS-XXXXXXXX/
├── before.json
├── after.json
├── run.log
├── NahimicService.reg
└── drivers/
    └── oemXX.inf/
        └── exported driver files
```

### If audio stops working

1. Restart Windows and inspect **Settings → System → Sound**. Check speakers, headphones and microphone.
2. Reinstall the official OEM audio package for your device.
3. If necessary, use the System Restore point created before the operation.

<details>
<summary><b>Advanced: reinstall an exported driver</b></summary>

Open Command Prompt as administrator. Replace the example folder name with the real run folder which contains the driver backups.

```bat
pnputil /add-driver "%ProgramData%\NahimicRemovalTool\run-EXAMPLE\drivers\*.inf" /subdirs /install
```

Windows may select a different driver depending on its driver ranking and device compatibility. This command is not a complete rollback.

Service registry exports and `before.json` retain original configuration details for knowledgeable administrators. Prefer the OEM installer or System Restore rather than blindly importing registry files.

App packages and licensing are not backed up. Reinstall the official app from the Microsoft Store or your OEM installer if needed. The utility has no automatic full rollback.

</details>

## ? Troubleshooting

| Problem | What to do |
| :--- | :--- |
| Administrator access required | Right-click the BAT and choose **Run as administrator**. |
| No matched services or apps found | Run option 1. Your system may not use recognized Nahimic identifiers. |
| No eligible driver packages | Do not force removal. Unmatched OEM packages are intentionally left in place. |
| Driver backup failed | The target is skipped. Review the log and verify recovery before retrying. |
| Some components remain | Restart, run option 1, and check the log. OEM or Windows updates may reinstall components. |
| Speakers, headphones or mic no longer work | Follow [Backup & Recovery](#backup-and-recovery). |

Report reproducible issues in the [GitHub Issues tab](https://github.com/grieffith/nahimic-removal-tool/issues/new) with your Windows build, device model, audio driver provider, selected menu option and relevant error text. Redact personal information, device IDs and usernames before sharing logs. Do not post full driver backups.

---

## Development status

**v0.1.0 — initial source preview.** The launcher and package contents have received static checks. The PowerShell payload and Windows-specific operations still require runtime validation. Test in a disposable Windows VM first, then on suitable hardware before relying on this project as stable.

See the [changelog](./CHANGELOG.md) for changes.

## References

- [Microsoft — Create a restore point and System Protection](https://support.microsoft.com/en-us/windows/experience/backup-recovery/system-protection)
- [Microsoft Learn — PnPUtil command syntax](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax)
- [Microsoft Learn — Uninstalling devices and driver packages](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/using-device-manager-to-uninstall-devices-and-driver-packages)
- [Microsoft Learn — Remove-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/remove-appxpackage)
- [Microsoft Learn — Remove-AppxProvisionedPackage](https://learn.microsoft.com/en-us/powershell/module/dism/remove-appxprovisionedpackage)

## License

Open-source software released under the [MIT License](./LICENSE).

This is an independent community project. It is not affiliated with or endorsed by Nahimic, A-Volute, Realtek, Microsoft or any PC manufacturer. Names are used only to identify the software and driver targets. Use at your own risk.

<div align="center">

Maintained by [grieffith](https://github.com/grieffith)

[![GitHub repository](https://img.shields.io/badge/GitHub-grieffith%2Fnahimic--removal--tool-24292F?style=flat-square&logo=github&logoColor=white)](https://github.com/grieffith/nahimic-removal-tool)

</div>
