# How to get the exact driver name for each blue screen.
Register-CeCheck @{
    Id     = 'driver-names'
    Name   = 'Name the exact driver behind each blue screen'
    Impact = 'Small'
    Kind   = 'Advice'
    Why    = 'The stop code says what kind of problem it was. To name the exact driver, the crash dump has to be read by Microsoft''s debugger, which this tool can run for you.'
    Test   = {
        param($Facts)
        $withDump = @($Facts.BlueScreens | Where-Object { $_.Dump })
        if ($withDump.Count -eq 0) {
            if (@($Facts.BlueScreens).Count -gt 0) { return New-CeResult -Status Advice -Summary 'No crash dump files were found for these blue screens, so the driver cannot be named. See the "crash-dumps" check.' }
            return New-CeResult -Status NotApplicable -Summary 'No crash dumps to read.'
        }
        $named = @($withDump | Where-Object { Get-CeCrashDriver -Facts $Facts -Crash $_ }).Count
        if ($named -eq $withDump.Count) { return New-CeResult -Status Ok -Summary ('The debugger has read all {0} crash dump(s); see Blue screens.' -f $named) }
        if (-not $Facts.Debugger) {
            return New-CeResult -Status Advice -Summary ('{0} crash dump(s) can name the driver if Microsoft''s debugger is installed.' -f $withDump.Count) -Details @(
                'Install "Debugging Tools for Windows": run the Windows SDK installer from Microsoft and tick only that one feature.',
                'Then run: crashex deep  (needs internet for Microsoft''s symbol files; takes a minute per dump)')
        }
        return New-CeResult -Status Advice -Summary ('{0} crash dump(s) have not been read yet. Run: crashex deep' -f ($withDump.Count - $named))
    }
}
