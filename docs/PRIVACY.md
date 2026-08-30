# Privacy and log handling

The scripts do not send telemetry or make network requests. All output remains on the local computer unless the user uploads it.

## Files created by the protected reset

The main script creates timestamped files on the current user's Desktop:

- `DWM-Protected-Reset-YYYYMMDD-HHMMSS.log`;
- `DWM-Protected-Reset-YYYYMMDD-HHMMSS.json`.

The remote utility creates `DWM-Remote-Reset-Latest.log` beside its script.

The repository's `.gitignore` excludes these names to reduce accidental commits.

## Information that may appear

PowerShell transcripts can include:

- Windows username;
- computer name;
- PowerShell and Windows version;
- script path;
- timestamps;
- process IDs and session IDs;
- display adapter identifiers;
- display resolution, refresh rate, HDR, and brightness;
- ICC profile names or paths;
- service and scheduled-task results;
- PowerShell errors and stack traces.

The JSON report omits the transcript header but still includes hardware/display identifiers and profile names.

## Before opening a public issue

Review the entire file and redact at least:

- usernames and account names;
- computer/host names;
- full paths under user-profile folders;
- organization or domain names;
- serial numbers and device identifiers not required for diagnosis;
- private ICC profile names when identifying;
- unrelated application or project names in paths;
- any credential or token that may appear in an unexpected error.

Prefer copying only the relevant measurements into the issue template rather than attaching a full transcript.

## Diagnostic utility

`tools/Get-DwmDiagnostics.ps1` is designed not to collect usernames, computer names, process command lines, environment variables, open-file names, or document contents. It still reports Windows build, GPU names/driver versions, session ID, and process metrics, which may be considered device information.
