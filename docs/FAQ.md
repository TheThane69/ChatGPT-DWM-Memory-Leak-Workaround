# Frequently asked questions

## Does this close ChatGPT, Codex, or my other applications?

The script does not intentionally terminate user applications. It terminates only the validated `dwm.exe` for the current session. The display can flicker while Windows recreates the compositor. Save work first because any system-level interruption carries risk.

## Why does closing ChatGPT not always fix the lag?

In the observed case, the degraded runtime state remained associated with DWM after the application had exited. Recreating DWM released that state. This does not identify the exact owner or prove that every retained resource was an unused application handle.

## Why not use `Win`+`Ctrl`+`Shift`+`B`?

That shortcut requests a graphics-stack/driver refresh. It does not guarantee that the affected session's DWM process will be replaced, so it addresses a different recovery path.

## Why not restart Explorer?

Explorer is the shell and file manager, not the desktop compositor. Restarting it can help taskbar/shell faults but did not address the system-wide composition stutter that motivated this project.

## Why not restart the DWM service?

DWM is a protected per-session process managed by Windows. The project identifies and recreates only the affected process rather than treating it as a conventional service.

## Is high DWM memory always a leak?

No. DWM memory naturally changes with display topology and workloads. A repeated baseline/growth/recovery pattern on the same system is more meaningful than any universal number.

## Can I run it every day as preventive maintenance?

That is not recommended. Run it only when the documented symptoms are present and after collecting a before measurement. Regularly masking a recurring issue makes root-cause diagnosis harder.

## Does it support multiple monitors?

Not currently. The main script deliberately stops unless exactly one active display path is present.

## Does it support an SDR desktop monitor?

The protected v2 path requires queryable Advanced Color/HDR and WMI internal-panel brightness, so most external SDR desktop configurations are not supported.

## Does it work through RDP?

The main script refuses RDP. A separate, narrower remote-session utility is provided. Read [Remote sessions](REMOTE-SESSIONS.md).

## Does it permanently change Windows settings?

It does not edit the registry, install software, replace system files, or change ICC profile associations. It does restart selected runtime components and may restore captured HDR and brightness values if they changed.

## Will antivirus software flag it?

Security products may scrutinize scripts that request elevation, stop a protected Windows process, restart services, or launch a scheduled task. Review the source before running it. Do not disable endpoint protection merely to execute this project.
