# Changelog

All notable changes to this project are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and releases use semantic versioning where practical.

## [1.0.0] - 2026-08-31

### Added

- Initial public packaging of the protected physical-console DWM reset.
- Strict active-session, display-topology, brightness, service, scheduled-task, and DWM-identity preflight.
- Before/after capture of DWM metrics and protected display state.
- Guarded DWM respawn with stable replacement validation.
- Display Policy and Display Enhancement service restart sequence.
- Windows Color System Calibration Loader execution and result verification.
- Guarded restoration of HDR and internal-panel brightness.
- JSON report and PowerShell transcript output.
- Non-mutating `-DryRun` mode.
- Separate remote-session-only DWM reset utility.
- Read-only DWM and application diagnostic utility.
- English and Italian documentation, troubleshooting, privacy, safety, and contribution guides.
- GitHub issue templates and PowerShell parser workflow.

### Known limitations

- Main protected path currently supports only one active display path.
- Requires one WMI-controlled internal brightness device.
- Requires queryable Advanced Color/HDR and SDR white level.
- Main path refuses RDP and Fast User Switching mismatches.
- Remote-session utility has narrower real-world validation than the physical-console path.
