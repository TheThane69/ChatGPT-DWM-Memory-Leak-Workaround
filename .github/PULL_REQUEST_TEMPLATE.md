## Summary

Describe the problem and the exact behavior change.

## Safety impact

- [ ] Session ownership checks remain intact or are strengthened.
- [ ] DWM identity is revalidated immediately before termination.
- [ ] Unknown display state still fails closed.
- [ ] Recovery behavior is documented.
- [ ] No telemetry or network dependency was added.

## Validation

- [ ] All PowerShell scripts parse with Windows PowerShell 5.1.
- [ ] `-DryRun` was tested where applicable.
- [ ] Mutating behavior was tested only on an authorized system with saved work.
- [ ] Before/after DWM and display-state evidence is included and sanitized.
- [ ] Documentation and changelog were updated.

## Tested environment

Windows build, hardware class, GPU/driver, display topology, HDR state, and local/remote session type. Do not include serial numbers, user names, or computer names.
