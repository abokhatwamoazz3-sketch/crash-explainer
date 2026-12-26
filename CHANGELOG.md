# Changelog

## 0.1.0 (first release)

- 10 checks: blue screens, sudden shutdowns, app crashes (with a shared-culprit finder), graphics driver resets, drive errors and health, hardware (WHEA) errors, driver names, Driver Verifier, crash dump setting, Windows file repair.
- Merges the same blue screen from event 1001, Kernel-Power 41 and the dump file.
- Reads the stop code straight from kernel dump headers, even when the event log was cleared.
- `deep`: runs Microsoft's debugger on crash dumps to name the driver, and caches the answers.
- `report`: Markdown report for forums, without the PC or user name.
- Undoable fixes: Driver Verifier off, crash dumps on. One-way: DISM + SFC, only when confirmed.
- 39 stop codes and 30 driver/program file patterns explained in plain words.
