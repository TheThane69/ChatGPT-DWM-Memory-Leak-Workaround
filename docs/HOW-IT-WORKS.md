# How the protected DWM reset works

This document describes the behavior of `scripts/Reset-DWM-Protected-v2.ps1`. It is intended for reviewers and contributors who want to understand exactly what changes and what does not.

## Why recreate DWM?

Desktop Window Manager (`dwm.exe`) is the per-session Windows compositor. It combines application surfaces into the final desktop image and participates in effects, scaling, presentation, HDR, and other display paths.

In the scenario that motivated this project, the desktop remained visibly slow after ChatGPT Desktop/Codex had been closed. A graphics-driver hotkey reset did not help, but a Windows reboot did. The affected session's DWM also showed substantial private-memory and handle growth. Recreating only that DWM process produced the same practical recovery as rebooting, while leaving user applications running.

This observation does not establish which component originally retained the resources. DWM can be the location where a symptom accumulates even when the initiating defect is elsewhere.

## Execution phases

### 1. Elevation

The mutating path requires an administrator token because Windows protects DWM and the display services. If the script is not elevated, it relaunches Windows PowerShell through User Account Control.

`-DryRun` remains non-mutating and does not require elevation.

### 2. Session fail-safe

The script compares its current process session ID with `WTSGetActiveConsoleSessionId()`.

It stops unless both IDs identify the same active physical-console session. This prevents the physical-display procedure from being launched through:

- Remote Desktop;
- a disconnected user session;
- Fast User Switching when another session owns the console.

### 3. Single-run lock

A per-session named mutex prevents two copies of the reset from executing simultaneously.

### 4. Display preflight and snapshot

The script queries the active display path through the Windows Display Configuration API. It currently requires exactly one active path and records:

- adapter LUID, source ID, and target ID;
- active resolution;
- refresh rate;
- Advanced Color/HDR support and enabled state;
- bits per color channel;
- color encoding;
- SDR white level;
- system-wide and current-user standard/extended ICC defaults;
- active internal-panel WMI brightness.

It also records DWM PID, start time, thread count, handle count, and private memory.

The public portion of this snapshot is written as JSON before mutation begins.

### 5. Component preflight

Before stopping DWM, the script verifies:

- exactly one DWM exists in the current session;
- its executable is exactly `%SystemRoot%\System32\dwm.exe`;
- its PID, session, path, and start time are readable;
- `DispBrokerDesktopSvc` and `DisplayEnhancementService` are running and restartable;
- the Windows Color System `Calibration Loader` task exists, is enabled, and is not already running;
- the matching WMI brightness setter exists.

Any failed preflight stops the script before DWM is terminated.

### 6. Final DWM identity validation

Immediately before termination, the script reads DWM again and compares PID, session, executable path, and start-time ticks with the validated object. This reduces the chance of acting on a replaced or recycled PID.

### 7. DWM respawn

The script terminates only the validated DWM PID with `Stop-Process -Force`. Windows is responsible for creating the replacement process.

The script waits up to 20 seconds for exactly one new DWM in the same session, then verifies that its identity remains stable across two reads.

The screen can briefly go black or flicker during this phase. Applications are not intentionally closed.

### 8. Display policy and calibration sequence

After the new DWM is stable, the script:

1. restarts `DispBrokerDesktopSvc`;
2. restarts `DisplayEnhancementService`;
3. starts the existing `\Microsoft\Windows\WindowsColorSystem\Calibration Loader` task;
4. requires that the task finish and report result code `0`.

This approximates the relevant Windows display initialization sequence and reloads the calibration that is already configured. The script does not create or assign an ICC profile.

### 9. Protected restoration

The script takes another snapshot and compares it with the original.

If HDR/Advanced Color changed, it is restored only after confirming that the adapter/source/target identity still matches. If internal-panel brightness changed, it is restored only when the WMI monitor identity still matches.

Calibration Loader is run again when needed. Failures during restoration are recorded as warnings rather than silently ignored.

### 10. Final verification and report

The final state is checked for:

- a changed DWM PID;
- unchanged resolution and refresh rate;
- unchanged HDR state, color depth, and encoding;
- unchanged SDR white level;
- unchanged ICC profile associations;
- unchanged internal-panel brightness.

The script writes the complete before/preflight/steps/after/final report to JSON and records a PowerShell transcript in the accompanying log.

## What the script may change

- the DWM process instance for the current session;
- runtime state of two Windows display services by restarting them;
- execution time/state of the existing Calibration Loader scheduled task;
- HDR state or brightness only when restoring the captured value after a detected change;
- log and JSON files on the current user's Desktop.

## What the script does not change

- registry values;
- Windows system files;
- installed applications or drivers;
- ICC profile associations;
- display resolution or refresh rate by command;
- GPU selection or Windows graphics preferences;
- ChatGPT/Codex files or processes;
- gamma ramps through `SetDeviceGammaRamp`.

## Exit codes

| Code | Meaning |
|---:|---|
| `0` | Reset completed and all protected comparisons passed. |
| `1` | A preflight, reset, restoration, or final-state check failed. |
| `2` | The operation completed but one or more warnings were recorded. |

The launcher may return before the elevated child process finishes because User Account Control starts a separate PowerShell process. For authoritative results, read the generated log and JSON report.

## Why the compatibility checks are strict

Display APIs vary across laptops, desktops, docking stations, HDR/SDR panels, multi-GPU systems, remote sessions, and Windows builds. The current code has direct recovery behavior only for the configuration on which it was developed. Refusing an unknown topology is safer than applying assumptions to the wrong display target.

Future compatibility work should keep this fail-closed design and introduce new paths only with recorded before/after evidence from the relevant hardware class.
