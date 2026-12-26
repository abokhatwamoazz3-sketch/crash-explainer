# Contributing to crash-explainer

Thanks for helping. The goal: **turn Windows' crash records into a plain answer and a next step**, without guessing beyond what the records show.

You can help without writing code:

- **Add knowledge.** Most of the value is in [src/Knowledge.ps1](src/Knowledge.ps1): what each stop code means and which files belong to which driver or program. Adding a stop code or a driver file name is a one-line pull request. Please link a source (Microsoft's "Bug check code reference", or the vendor's own documentation).
- **Share a real case.** Run `report`, check it for anything private, and open an issue with the "Real-world case" template, plus what finally fixed it. Cases teach the tool which advice works.

## How the code is laid out

```
crashex.ps1          entry point: menu and commands (scan, deep, report, fix, undo)
Start.bat            double-click launcher
src/Platform.ps1     the ONLY place that touches Windows (event log, dump files, registry, debugger, DISM/SFC)
src/Knowledge.ps1    stop codes, driver and file names, advice per kind of problem
src/Analysis.ps1     pure functions: parse events and dump headers, merge crashes, find a shared culprit
src/Core.ps1         check registry, facts, undo journal, apply/undo engine
src/Ui.ps1           text output, deep, report
checks/*.ps1         one file per check
tests/               test runner, a fake Windows, made-up PCs, and the tests
```

Checks never call Windows directly. The tests swap `src/Platform.ps1` for an in-memory fake, so everything runs on any computer in seconds.

## Adding a check

1. Create `checks/<your-id>.ps1` with `Register-CeCheck @{ ... }`. `Kind` is `Advice` (explain only), `Change` (needs `Apply` and `Undo`) or `OneWay` (needs `Apply`, and runs only when the user confirms).
2. Use `Problem` when the records show something is causing crashes, `Recommended` / `Optional` for a fix, `Advice` for a hint, `Ok` when all is well.
3. Every "To do" line must be something a normal person can do, in plain words.
4. Add a made-up PC to `tests/Profiles.ps1` if none has your problem (no real serial numbers, names or paths), and add tests to `tests/Checks.Tests.ps1`.

### Reading event data

Event text is translated into the Windows language. Read the event's data fields (`Named` or `Values`), never the message text, except as a last fallback.

## Running the tests

```powershell
powershell -ExecutionPolicy Bypass -File tests\Run-Tests.ps1      # Windows PowerShell 5.1
```

```bash
pwsh -File tests/Run-Tests.ps1                    # PowerShell 7 on Windows, macOS or Linux
pwsh -File tests/Run-Tests.ps1 -Filter graphics   # only matching tests
```

## Style

- Windows PowerShell 5.1 compatible (no `??`, `?.`, ternaries, `&&`). The lint tests catch these.
- Plain ASCII in `.ps1` and `.bat` files.
- Never name a variable `$IsWindows`, `$Host`, `$Input` or another automatic variable.
- Short, plain sentences for anything the user reads.
