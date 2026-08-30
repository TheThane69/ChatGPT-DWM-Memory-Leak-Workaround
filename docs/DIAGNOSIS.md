# Diagnosis and evidence collection

Use this guide to distinguish system-wide compositor stutter from an application-only slowdown and to collect useful before/after evidence.

## Recognizing the target scenario

The workaround is relevant when most of the following are true:

- ChatGPT Desktop or Codex has run for many hours or days;
- the problem worsens gradually rather than beginning at boot;
- Explorer windows also stutter when dragged;
- Start, taskbar animations, text selection, and typing updates are affected;
- the lag remains after ChatGPT/Codex is fully closed;
- the machine is not under sustained CPU, disk, or memory pressure;
- `Win`+`Ctrl`+`Shift`+`B` does not restore fluidity;
- signing out or rebooting does restore fluidity.

If only one web page, one project, or one application view is slow while Explorer and Start remain smooth, investigate that application first. A DWM reset is not the first diagnostic step.

## Read-only diagnostic tool

From the repository root:

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\Get-DwmDiagnostics.ps1
```

To save the report:

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\Get-DwmDiagnostics.ps1 `
  -OutputPath "$env:USERPROFILE\Desktop\DWM-Diagnostics-before.txt"
```

The tool is read-only. It reports the current session, Windows build, GPU/driver identifiers when Windows permits access, the current session's DWM metrics, and visible ChatGPT/Codex/Claude process metrics. It intentionally does not collect process command lines, environment variables, open files, or document contents. If CIM/WMI is blocked, it returns partial data and lists the unavailable collectors instead of failing the whole report.

## Task Manager method

1. Open **Task Manager**.
2. Select **Details**.
3. Right-click a column heading and choose **Select columns**.
4. Enable at least:
   - PID;
   - Session ID;
   - Handles;
   - Threads;
   - Working set (memory);
   - Commit size, if available;
   - GPU engine.
5. Find `dwm.exe` for the affected session.
6. Record the values before the reset and again after the new PID appears.

On systems with multiple signed-in or remote users, there may be multiple DWM processes. Session ID is essential; comparing the wrong DWM is misleading.

## No universal leak threshold

DWM memory varies with:

- resolution, refresh rate, HDR, and color depth;
- number and size of displays;
- application surfaces and browser tabs;
- video playback, games, capture tools, and overlays;
- remote sessions;
- GPU driver and Windows build.

Therefore, `500 MB`, `1 GB`, or any other fixed value is not proof of a leak. The strongest evidence is a repeated pattern on the same machine:

1. a known-good baseline after boot or sign-in;
2. gradual metric growth alongside worsening system-wide stutter;
3. no recovery after closing the suspected application;
4. a large drop after only the affected DWM is recreated;
5. immediate restoration of desktop responsiveness;
6. recurrence after another long session.

## Development-system observation

The original remote-session measurement was:

| State | DWM PID | Private memory | Handles |
|---|---:|---:|---:|
| Affected | 2,852 | 962.8 MB | 3,561 |
| Immediately after reset | 33,832 | 118.0 MB | 2,337 |
| Shortly after stabilization | 33,832 | 106.8 MB | 2,345 |

The console session's separate DWM remained unchanged. This demonstrated that the recovery could be isolated to the affected user session.

## Additional checks before blaming DWM

Record or rule out:

- Windows Update or Defender scans;
- sustained disk activity;
- thermal throttling;
- low available commit/page-file exhaustion;
- display-driver errors in Event Viewer;
- high interrupt/DPC activity;
- capture software and overlays;
- docking-station or external-display changes;
- Remote Desktop network latency;
- an application repeatedly rendering at high frame rate.

Task Manager's headline percentages can remain low during compositor latency. This is why direct responsiveness tests and before/after session metrics matter.

## A useful issue report

Include:

- Windows edition, version, and build;
- laptop/desktop class without serial number;
- GPU names and driver versions;
- hybrid-graphics mode, if applicable;
- display count, connection type, resolution, refresh rate, and HDR state;
- local-console or remote-session status;
- how long ChatGPT/Codex had been running;
- whether closing it changed anything;
- DWM PID/private memory/handles before and after;
- whether Explorer, Start, typing, and text selection improved;
- script exit code and sanitized warnings.

Do not attach unreviewed transcript or JSON files. See [Privacy](PRIVACY.md).
