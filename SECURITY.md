# Security and safety policy

## Read the source before running it

This project contains PowerShell code that requests administrator privileges, terminates a protected Windows compositor process, restarts Windows display services, and starts an existing Windows scheduled task. These actions are visible in the source and are necessary for the documented recovery procedure.

Do not run modified copies from untrusted download sites. Prefer the GitHub source or a release whose contents you have reviewed.

## Safety boundaries

The main script is designed to stop before mutation unless all expected conditions pass. Do not publish or recommend modifications that simply remove:

- active-console validation;
- single-display validation;
- exact DWM path/session/PID/start-time checks;
- display and brightness identity checks;
- component preflight;
- final state verification.

Broader compatibility should add an explicit, tested state model for the new topology.

## Expected risks

Even when the code behaves as designed:

- the screen will normally flicker or go black briefly;
- HDR, calibration, or brightness may require restoration;
- security policy may block the operation;
- a failed compositor respawn may require sign-out or reboot;
- a remote session may disconnect;
- unsaved work is exposed to ordinary system-interruption risk.

Save work and ensure that recovery access is available before running it.

## Antivirus and endpoint protection

Do not disable antivirus, EDR, or organizational security controls to run this project. An administrator or security product may reasonably block process termination or service control. Use the project only on systems you own or are authorized to administer.

## Reporting a vulnerability

Do not open a public issue for a vulnerability that could place users at immediate risk. Use GitHub's private vulnerability-reporting feature when enabled, or contact the repository owner privately through the contact method published in the GitHub profile.

Include:

- affected version/commit;
- Windows version and configuration;
- exact reproduction steps;
- security impact;
- suggested mitigation, if known.

Do not include credentials, private logs, or personal data.

## Supported versions

Until the project has multiple maintained release lines, only the latest tagged release is intended to receive safety updates.
