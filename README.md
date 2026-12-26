# crash-explainer

Find out why your Windows PC crashes, in plain words, and what to do about it.

- **One scan reads every place Windows records a crash:** blue screens, sudden shutdowns, apps that crash, graphics driver resets, drive errors and errors the hardware itself reports. It does the reading that forum helpers ask you to do by hand.
- **It points at the cause, not the symptom.** For example: "nvwgf2umx.dll (NVIDIA graphics driver) crashed 3 different apps: your game, Chrome, Discord". When one outside file crashes many apps, that file is the problem, not the apps.
- **It names the exact driver** behind each blue screen when Microsoft's debugger is installed (`deep`), and remembers the answer.
- **It says what to do, in order.** A failing drive comes first ("back up now"), before anything else.
- **`report` makes a file to paste into a forum post or help ticket,** without your PC name or user name.
- **A few safe fixes, undoable:** turn off a forgotten Driver Verifier, turn crash dumps back on, and run Windows' own file repair (DISM and SFC).

Windows 10 and 11. Runs on the Windows PowerShell that is already on every Windows PC, so there is nothing to install.

> Status: version 0.1. The logic is covered by automated tests on a simulated Windows. It has not had many runs on real PCs yet. Please [report what you see](../../issues/new?template=bug_report.md).

## Quick start

1. Download the ZIP (green **Code** button > **Download ZIP**) and extract it.
2. Double-click **Start.bat**. Click **Yes** when Windows asks for administrator rights.
3. Choose **1. Explain**. It changes nothing.

From a PowerShell window:

```powershell
powershell -ExecutionPolicy Bypass -File .\crashex.ps1 scan              # explain the last 30 days
powershell -ExecutionPolicy Bypass -File .\crashex.ps1 scan -Days 90     # look further back
powershell -ExecutionPolicy Bypass -File .\crashex.ps1 deep              # name the driver from crash dumps
powershell -ExecutionPolicy Bypass -File .\crashex.ps1 report            # save a report to share
powershell -ExecutionPolicy Bypass -File .\crashex.ps1 fix               # choose fixes
powershell -ExecutionPolicy Bypass -File .\crashex.ps1 undo -All         # put settings back
```

## What it looks at

| Check | Where Windows keeps it | What it tells you |
|---|---|---|
| `blue-screens` | Event 1001, Kernel-Power 41 and `C:\Windows\Minidump` (merged, so one crash counts once) | Each stop code in plain words, how often, and what to do for that kind of problem |
| `hard-shutdowns` | Kernel-Power 41 without a stop code | Power cut or hard freeze, versus you holding the power button |
| `app-crashes` | Application Error 1000 | Which apps crash and in which file; a file that crashes several apps is named as the likely cause |
| `graphics-resets` | Display 4101 ("display driver stopped responding") | Which graphics driver keeps resetting |
| `disk-trouble` | disk, Ntfs and NVMe/SATA driver events, plus the drive's own health and wear | Bad blocks, resets, a drive predicting its own failure: back up now |
| `hardware-errors` | WHEA-Logger | Processor, memory and PCI Express errors: overclock, heat, BIOS |
| `driver-names` | Crash dumps + Microsoft's debugger | The exact driver file behind each blue screen |
| `driver-verifier` | Registry | Driver Verifier left on (it causes blue screens on purpose) |
| `crash-dumps` | Registry | Crash dumps turned off, so blue screens leave no evidence |
| `system-files` | Stop codes and crashing Windows parts | Whether Windows files may be damaged |

### Fixes

| Fix | What it does | Undo |
|---|---|---|
| `driver-verifier` | Runs `verifier /reset` (restart needed) | Puts the exact Verifier settings back |
| `crash-dumps` | Sets crash dumps to "Automatic memory dump", the Windows default | Puts the old setting back |
| `system-files` | Runs `DISM /RestoreHealth` then `sfc /scannow`. Only replaces damaged Windows files | Nothing to undo. `fix -Yes` runs it only with `-IncludeOneWay` |

It never deletes anything, changes drivers, or touches the BIOS. Driver and hardware advice is advice; you stay in control.

## Naming the driver (`deep`)

A stop code says what kind of problem it was. To name the driver file, the crash dump must be read by Microsoft's debugger.

1. Install **Debugging Tools for Windows**: run the Windows SDK installer from Microsoft and tick only that one feature.
2. Run `crashex.ps1 deep`. It reads up to 5 dumps it has not read yet (about a minute each; it downloads Microsoft's symbol files, so it needs internet).
3. The scan now shows lines like "The debugger named nvlddmkm.sys (NVIDIA graphics driver) in 2 crashes".

## Where things are kept

- Undo journal: `%LOCALAPPDATA%\CrashExplainer\journal.json`
- Debugger results and symbol cache: `%LOCALAPPDATA%\CrashExplainer`
- Reports and logs: `%LOCALAPPDATA%\CrashExplainer` and its `logs` folder

Nothing is sent anywhere, except symbol downloads from Microsoft when you run `deep`.

## Contributing

The most useful thing to add is knowledge: what a stop code or a crashing file usually means. That lives in one file, [src/Knowledge.ps1](src/Knowledge.ps1). See [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/GOOD_FIRST_ISSUES.md](docs/GOOD_FIRST_ISSUES.md).

## License

MIT
