# Troubleshooting

The protected script stops on uncertainty. Most error messages indicate a compatibility guard, not a defect in PowerShell.

## Run the dry run first

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass `
  -File .\scripts\Reset-DWM-Protected-v2.ps1 -DryRun
```

If the dry run fails, do not bypass the corresponding check. Open an issue with sanitized diagnostic information.

## `Esegui localmente, non via RDP/Fast User Switching`

The main procedure is running in a different session from the active physical console.

Use it while physically/local-console signed in. For RDP, read [Remote sessions](REMOTE-SESSIONS.md) and use the separate remote-session utility only if appropriate.

## `rilevati ... percorsi display attivi; ne serve esattamente uno`

More than one display path is active, or Windows returned no active path.

The current version does not support multi-monitor topologies. Do not edit out this check: restoration code must identify and validate every target before broad support is safe.

## `stato HDR/Advanced Color non leggibile o non supportato`

The active display does not expose the Advanced Color state expected by this version. This commonly includes SDR-only displays or configurations where the API path differs.

The current protected script is not compatible. A future SDR-specific code path should omit HDR restoration rather than pretending the value exists.

## `rilevati ... monitor attivi con luminosita WMI; ne serve uno`

Windows did not expose exactly one internal-panel brightness device. External monitors often use DDC/CI rather than `WmiMonitorBrightness`, and desktop systems commonly expose none.

The current script is designed around one internal laptop panel and will stop.

## Display service missing, stopped, or not restartable

The preflight expects both:

- `DispBrokerDesktopSvc`;
- `DisplayEnhancementService`.

Their availability and behavior can vary by Windows build and device. Do not force-start, reconfigure, or delete services for this tool. Report the Windows build and service state.

## `Calibration Loader` missing, disabled, running, or nonzero result

The script relies on Windows Color System's existing task to reload the configured calibration.

- If it is already running, wait and retry.
- If it is disabled because of an intentional system policy, do not enable it solely to satisfy this script without understanding the policy.
- A nonzero result is recorded so that a color-management failure is not hidden.

## UAC appears but nothing seems to happen

The original non-elevated PowerShell launches a separate elevated process. Look for the elevated console window and for `DWM-Protected-Reset-*.log` on the Desktop.

Security software or organizational policy may block elevation, `Stop-Process`, service restart, or scheduled-task execution.

## The screen flickered and returned

That is expected when Windows recreates DWM. The script then waits for a stable replacement and verifies the display state.

## The display looks brighter, dimmer, washed out, or different

1. Wait for the script to finish its restoration and Calibration Loader steps.
2. Read the final warnings in the log.
3. Check Windows HDR state and the brightness slider.
4. Open Windows Color Management and verify the expected ICC profile assignment.
5. If the screen remains abnormal, sign out or reboot Windows.

Attach only sanitized before/final JSON sections to a bug report. Do not repeatedly rerun the reset while the display state is uncertain.

## DWM PID changed but the lag remains

The bottleneck may not be DWM, or another component may immediately recreate the condition. Investigate:

- graphics-driver latency or errors;
- overlays and recording/capture software;
- another user session's DWM;
- Remote Desktop transport latency;
- shell processes such as Explorer or StartMenuExperienceHost;
- memory commit/page-file pressure;
- thermal throttling;
- high DPC/interrupt load;
- the application renderer itself.

Do not keep cycling DWM as a generic performance cleaner. Use a before/after measurement and stop when it has no effect.

## ChatGPT/Codex remains slow but Windows is smooth

This is likely application-specific rather than the system-wide scenario addressed here. Restart the application, reduce oversized conversation/project state where appropriate, update the application, or gather application diagnostics. A DWM reset is unlikely to help when Explorer and Start are already smooth.

## `Win`+`Ctrl`+`Shift`+`B` does not help

That shortcut requests a graphics-stack/driver refresh. It is not equivalent to recreating the affected session's DWM process, so it may have no effect on DWM-owned runtime state. Its failure neither proves nor disproves a DWM leak.

## The new DWM does not appear

The script waits up to 20 seconds locally and 25 seconds in the remote utility. If Windows does not create a replacement:

1. use `Ctrl`+`Alt`+`Delete` if the secure screen is available;
2. sign out and sign in again;
3. reboot Windows if the session cannot recover.

Do not attempt to start `dwm.exe` manually from an ordinary command prompt.
