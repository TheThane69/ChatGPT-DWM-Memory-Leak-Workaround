# Fix ChatGPT Desktop / Codex Lag on Windows 11 Without Rebooting

After ChatGPT Desktop or Codex has been running for several days, Windows 11
may develop severe system-wide UI stuttering:

- dragging Explorer windows becomes choppy;
- text selection and typing lag;
- the Start menu stutters;
- closing ChatGPT does not restore performance;
- resetting the graphics driver with Win+Ctrl+Shift+B does not help;
- rebooting Windows temporarily fixes the problem.

In affected sessions, Desktop Window Manager (`dwm.exe`) may retain unusually
high private memory and handle usage. This project safely recreates DWM and
restores the relevant display configuration, avoiding a complete reboot.
