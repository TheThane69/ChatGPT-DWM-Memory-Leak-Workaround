# Remote Desktop sessions

Windows can run a separate `dwm.exe` for each interactive user session. A local physical console and an RDP connection can therefore have different DWM PIDs and very different memory/handle usage.

## Why the main script refuses RDP

The protected physical-console procedure snapshots and interacts with:

- the active physical display path;
- HDR/Advanced Color;
- SDR white level;
- the internal-panel brightness interface;
- Windows display-policy and enhancement services;
- Windows Color System calibration.

Those operations describe the physical console, not the virtual RDP display. Running them from an RDP session risks mixing two different state domains. The session check is therefore mandatory.

## The separate remote utility

`scripts/remote/Reset-DWM-Remote-Session.ps1` uses a narrower procedure:

1. requires an administrator token;
2. confirms that the current session is not the active physical console;
3. finds exactly one DWM in the current session;
4. verifies its exact Windows system path, session, PID, and start time;
5. terminates only that DWM;
6. waits for one stable replacement;
7. records before/after private memory and handle counts.

It does not restart the physical display services, run Calibration Loader, or modify physical HDR/brightness state.

## Running it

Open an elevated Windows PowerShell **inside the affected RDP session** and run:

```powershell
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass `
  -File .\scripts\remote\Reset-DWM-Remote-Session.ps1
```

Alternatively, double-click `Reset-DWM-Remote-Session.cmd`; the PowerShell script requests elevation through User Account Control when needed.

The RDP display may briefly go black, flicker, resize, or reconnect. Save remote work first. If the session does not recover, disconnect and reconnect; if necessary, sign out that remote session.

## Measured example

The original affected RDP session changed from:

- PID `2852`, 962.8 MB private memory, 3,561 handles;

to:

- PID `33832`, 118.0 MB private memory, 2,337 handles immediately after reset;
- 106.8 MB private memory and 2,345 handles shortly afterward.

The physical console's separate DWM PID remained unchanged. This is evidence of session isolation on that machine, not a guarantee for every Windows build or remote-access product.

## Other remote-control products

Tools that mirror the physical console rather than creating an RDP session may report the console session ID. In that case, the remote utility will refuse to run and the local procedure may technically see the physical console. Do not assume that unattended remote execution is safe: a display reset can interrupt access and leave no local operator available to recover the machine.
