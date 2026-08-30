# Publishing this repository on GitHub

This file is a maintainer checklist for the first public release.

## Recommended repository metadata

Repository name:

```text
chatgpt-dwm-memory-leak-workaround
```

Description:

```text
Windows 11 workaround for system-wide UI stutter and DWM memory growth after long ChatGPT Desktop or Codex sessions. Restores responsiveness without rebooting.
```

Website: leave empty initially, or add a future project page.

Recommended GitHub topics:

```text
chatgpt
codex
windows-11
dwm
memory-leak
desktop-window-manager
powershell
performance
stuttering
workaround
```

Use a **public** repository if search-engine discovery is a goal.

## Create the empty GitHub repository

Create the repository in the GitHub web interface without automatically adding a README, license, or `.gitignore`; all of those already exist locally.

## Connect and push

From this project folder, replace `YOUR-USER` with the GitHub account or organization:

```powershell
git remote add origin https://github.com/YOUR-USER/chatgpt-dwm-memory-leak-workaround.git
git push -u origin main
```

Git for Windows normally invokes Git Credential Manager and opens a browser for authentication. Do not enter a GitHub account password into a Git HTTPS password prompt; use the supported browser/token flow.

## Repository settings

After the first push:

1. add the recommended topics;
2. verify that the README renders correctly;
3. enable **Issues**;
4. enable private vulnerability reporting when available;
5. keep Actions enabled so the PowerShell syntax workflow runs;
6. set `main` as the default branch;
7. optionally protect `main` once contributions begin;
8. verify that no runtime log or JSON snapshot was committed.

## First release

Create a GitHub release with tag:

```text
v1.0.0
```

Suggested title:

```text
v1.0.0 - Initial protected DWM reset workaround
```

Use the `1.0.0` section of `CHANGELOG.md` as the release notes. GitHub automatically provides source ZIP and TAR archives; no installer is required.

If publishing a separate downloadable ZIP, include only repository files and never include generated logs or `.git` credentials/configuration.

## Search discoverability

The repository name, description, README title, opening paragraphs, headings, and topics already contain the phrases users are likely to search for, including:

- ChatGPT Desktop lag Windows 11;
- Codex lag;
- DWM memory leak;
- Desktop Window Manager high memory;
- Windows windows stuttering;
- fix without rebooting.

Keep the language factual. Search visibility benefits from useful issue reports, release notes, links from relevant technical discussions, and a stable public URL more than from repeating keywords unnaturally.

Search engines may take time to index a new repository. Do not create duplicate repositories or spam forums. When linking the project, explain the observed symptoms, measured before/after result, strict compatibility limits, and that this is a workaround rather than a proven root-cause fix.

## Before announcing it

- Run the repository parser validation.
- Run the read-only diagnostic tool.
- Run `-DryRun` on the tested local-console configuration.
- Confirm that `README.md` and `README.it.md` agree on safety limits.
- Review all files for personal information.
- Confirm that the MIT copyright line is acceptable to the owner.
- Add a repository owner contact method if private security reports are expected.
