# Contributing

Contributions are welcome, especially reproducible hardware reports and narrowly scoped compatibility improvements.

## Before opening an issue

1. Read the main README and [Troubleshooting](docs/TROUBLESHOOTING.md).
2. Run `tools/Get-DwmDiagnostics.ps1` before and after the problem when possible.
3. Confirm whether Explorer and Start are also affected.
4. Remove personal information according to [Privacy](docs/PRIVACY.md).
5. Use the appropriate issue template.

## Development principles

- Fail closed on unknown display/session state.
- Validate identity again immediately before a destructive action.
- Touch only the DWM belonging to the intended session.
- Keep physical-console and remote-session behavior separate.
- Do not modify registry state or profile assignments without a separately reviewed design.
- Preserve a non-mutating diagnostic or dry-run path.
- Record before/after evidence and explicit warnings.
- Prefer official Windows APIs and built-in components.
- Do not add telemetry, advertising, bundled binaries, or network dependencies.

## Pull requests

A useful pull request should include:

- the problem and affected topology;
- why the current fail-safe is insufficient;
- the exact behavior change;
- parser/lint results;
- dry-run output with personal data removed;
- before/after display-state and DWM measurements;
- recovery behavior when the new path fails;
- documentation updates.

Avoid combining formatting-only rewrites with behavioral changes.

## PowerShell style

- Target Windows PowerShell 5.1 unless a major-version change is explicitly proposed.
- Use terminating errors for failed safety checks.
- Quote literal paths and avoid ambiguous process selection.
- Verify process name, path, session, PID, and start time before termination.
- Do not suppress errors that affect state verification.
- Use English for new public-facing messages and documentation; existing Italian script messages may be translated in a dedicated change.

## Validation

At minimum, parse every PowerShell file without executing it:

```powershell
$failed = $false
Get-ChildItem -Recurse -Filter *.ps1 | ForEach-Object {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile(
        $_.FullName,
        [ref]$tokens,
        [ref]$errors
    )
    if ($errors.Count) {
        $failed = $true
        $errors | ForEach-Object { Write-Error "$($_.Extent.File): $($_.Message)" }
    }
}
if ($failed) { exit 1 }
```

The repository CI performs this parser check. Hardware behavior cannot be considered validated by CI alone.

## Licensing

By submitting a contribution, you agree that it may be distributed under the repository's MIT License.
