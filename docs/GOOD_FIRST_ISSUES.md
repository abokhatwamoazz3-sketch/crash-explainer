# Good first issues

Open an issue saying you are taking one.

## Knowledge (one-line changes)

1. **More stop codes** in `src/Knowledge.ps1`, each with a link to Microsoft's page for it.
2. **More driver file names**: Realtek card readers, Logitech and Razer drivers, VirtualBox and VMware, Corsair iCUE, ASUS Armoury Crate.
3. **Game anti-cheat files** you have seen in real crashes.

## Checks

4. **App hangs.** Read Application Hang 1002 events (already collected in `Events.AppHangs`) and show which apps freeze most.
5. **Recent driver installs.** List drivers installed in the two days before the first crash (Setup or Kernel-PnP events), since a new driver is a common trigger.
6. **Windows Update just before crashes.** Show updates installed just before crashes started, with how to uninstall one.
7. **Temperature hint.** Read `Temperature` from the drive health data and warn above the drive's limit.
8. **LiveKernelEvent reports.** Count `LiveKernelEvent` folders in `C:\ProgramData\Microsoft\Windows\WER\ReportArchive` (graphics hangs that did not blue-screen).

## Improvements

9. **HTML report** with a timeline of crashes.
10. **Localized output** (Spanish, Arabic or another language).
11. **Real dump samples.** Anonymized 96-byte headers from real dumps for `tests/Analysis.Tests.ps1`.
