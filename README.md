# ChatGPT Desktop / Codex DWM Memory Leak Workaround

**Restore a stuttering Windows 11 desktop without rebooting the PC.**

[Italiano](README.it.md) · [Diagnosis](docs/DIAGNOSIS.md) · [How it works](docs/HOW-IT-WORKS.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

Long-running ChatGPT Desktop or Codex sessions may be followed by severe, system-wide Windows 11 UI stutter. Explorer windows become choppy when dragged, text selection lags, typing feels delayed, and the Start menu may animate poorly. Closing ChatGPT does not always restore responsiveness, while rebooting Windows does.

This project provides a guarded workaround: it recreates the affected Desktop Window Manager (`dwm.exe`) process, reapplies selected Windows display components, and verifies the display state. It does **not** patch ChatGPT, Codex, Windows, or the graphics driver, and it does not claim to fix the underlying defect.

> [!IMPORTANT]
> This is an independent, unofficial community project. It is not affiliated with or supported by OpenAI or Microsoft. Read the [compatibility limits](#compatibility-and-current-limitations) before running it.

## The observed problem

Typical symptoms reported after ChatGPT Desktop or Codex has remained active for a long time:

- dragging File Explorer or other windows is visibly jerky;
- selecting text or typing produces delayed visual updates;
- the Start menu and ordinary Windows animations stutter;
- Task Manager may show no sustained CPU, RAM, disk, or GPU load;
- exiting ChatGPT/Codex does not immediately fix the desktop;
- `Win`+`Ctrl`+`Shift`+`B` does not help;
- restarting Windows restores normal performance.

In the development system, the DWM process in the affected session had accumulated unusually high private memory and handle usage:

| Measurement | Before reset | After reset |
|---|---:|---:|
| DWM private memory | 962.8 MB | 106.8 MB |
| DWM handles | 3,561 | 2,345 |
| DWM PID | 2,852 | 33,832 |

The desktop became responsive again without rebooting. This is one measured case, not a universal threshold or proof that ChatGPT is the sole root cause. See [Diagnosis and evidence](docs/DIAGNOSIS.md).

## What the protected reset does

The main script:

1. verifies that it is running in the active physical-console session;
2. requires exactly one active display and one active internal brightness device;
3. captures DWM metrics, resolution, refresh rate, HDR/Advanced Color state, color depth, color encoding, SDR white level, ICC profile associations, and brightness;
4. validates the exact DWM executable, session, PID, and start time immediately before termination;
5. terminates only that session's genuine `C:\Windows\System32\dwm.exe`;
6. waits for Windows to create a new, stable DWM process;
7. restarts Display Policy and Display Enhancement services;
8. runs Windows Color System's existing **Calibration Loader** task;
9. restores HDR and internal-panel brightness if they changed;
10. verifies the final state and writes a log plus a JSON report to the Desktop.

The script does not edit the registry, install software, replace Windows files, change ICC profile associations, or call `SetDeviceGammaRamp`.

## Quick start

### 1. Diagnose first

Open PowerShell in the extracted project folder and run:

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\tools\Get-DwmDiagnostics.ps1
```

Record the DWM private memory and handle count. These values alone do not prove a leak, but they provide a useful before/after comparison.

### 2. Run the non-mutating preflight

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass `
  -File .\scripts\Reset-DWM-Protected-v2.ps1 -DryRun
```

`-DryRun` captures and displays the protected state but does not stop DWM or restart services.

### 3. Save work and run the reset locally

Double-click the root launcher:

```text
Run-Protected-DWM-Reset.cmd
```

Accept the User Account Control prompt. The screen may go black or flicker briefly while Windows recreates DWM. Applications should remain open, but saving work first is strongly recommended.

For a no-change compatibility check, double-click `Check-Compatibility-Only.cmd`. For a read-only metric snapshot, double-click `Run-Diagnostics.cmd`.

### 4. Verify the result

Repeat the diagnostic command and test:

- dragging an Explorer window;
- opening and scrolling the Start menu;
- selecting text;
- typing in the previously affected application.

Review the `DWM-Protected-Reset-*.log` and `.json` files created on the Desktop. Do not publish raw logs without reading the [privacy guidance](docs/PRIVACY.md).

## Compatibility and current limitations

The protected v2 script intentionally fails closed. The current tested path expects:

- Windows 11;
- Windows PowerShell 5.1;
- an administrator account for the actual reset;
- execution in the active physical-console session, not RDP;
- exactly one active display path;
- exactly one active internal display exposing WMI brightness control;
- a display for which HDR/Advanced Color and SDR white level can be queried;
- the Windows services `DispBrokerDesktopSvc` and `DisplayEnhancementService` to exist, be running, and be restartable;
- the Windows Color System `Calibration Loader` scheduled task to be available and enabled.

It will normally refuse to run on multi-monitor systems, SDR-only configurations, many desktop PCs with external monitors, remote sessions, or systems where the required Windows display components differ. This strictness is deliberate: an unsupported configuration should stop before DWM is touched.

The script was developed around a single internal HDR laptop panel on a hybrid AMD/NVIDIA Windows 11 system. Additional hardware reports are welcome.

## Remote Desktop

The physical-console script refuses RDP by design. An RDP session owns a separate DWM process, and restarting physical display services from that session is inappropriate.

An isolated remote-session utility is included at:

```text
scripts\remote\Reset-DWM-Remote-Session.ps1
```

It targets only the DWM process in the current non-console session and does not restart physical display services or alter physical HDR/brightness state. Treat it as a separate, more narrowly tested tool. Read [Remote sessions](docs/REMOTE-SESSIONS.md) before using it.

## Safety design

- exact session and active-console checks;
- exactly-one-DWM requirement;
- executable-path verification;
- PID, session, path, and start-time revalidation to reduce PID-reuse/TOCTOU risk;
- single-run mutex;
- display and brightness preflight before mutation;
- before/after snapshots;
- guarded HDR and brightness restoration;
- explicit nonzero exit codes for warnings or failures.

No system-level reset script is risk-free. A failed DWM respawn can require sign-out or reboot. See [Security and safety](SECURITY.md).

## Is this really a ChatGPT memory leak?

The repository name describes the reproducible user-facing scenario, not a proven internal ownership chain. The evidence shows that:

- prolonged ChatGPT Desktop/Codex use preceded the stutter in the observed system;
- the lag affected Windows globally, including Explorer and Start;
- closing the application did not clear the condition;
- the affected session's DWM had grown significantly;
- recreating that DWM restored responsiveness without rebooting.

That does not by itself identify which component retained the resources. Possibilities include the application, Chromium/Electron rendering, Windows composition, graphics-driver interaction, overlays, or a combination. The tool is therefore described as a **workaround**, not a root-cause fix.

## Reporting results

Before opening an issue:

1. run `tools\Get-DwmDiagnostics.ps1` before and after;
2. state whether the lag affected Explorer and Start, not just ChatGPT;
3. state whether closing ChatGPT helped;
4. provide Windows build, GPU models, driver versions, display count, HDR state, and connection type;
5. redact usernames, computer names, profile paths, and other personal information from logs.

Use the provided [bug-report template](.github/ISSUE_TEMPLATE/bug_report.yml).

## Project status

Version **1.0.0** documents and packages the workaround that was validated on the original development system. Broad hardware compatibility has not yet been established.

See [CHANGELOG.md](CHANGELOG.md) for release notes and [CONTRIBUTING.md](CONTRIBUTING.md) before submitting changes.

Maintainers preparing the first GitHub publication can follow [Publishing](docs/PUBLISHING.md).

## License and trademarks

Code and documentation are available under the [MIT License](LICENSE).

ChatGPT, Codex, Windows, PowerShell, AMD, and NVIDIA are trademarks of their respective owners. Their names are used only to describe compatibility and the observed problem. This project is not endorsed by any of those companies.
