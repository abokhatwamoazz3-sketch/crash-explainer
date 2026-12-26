# With crash dumps off, the next blue screen leaves no evidence.
Register-CeCheck @{
    Id       = 'crash-dumps'
    Name     = 'Save a crash report when the PC blue-screens'
    Impact   = 'Medium'
    Why      = 'Windows can save a small "dump" file at each blue screen. It is the only way to find out which driver caused it. Some tweak guides and cleaner apps turn this off.'
    Tradeoff = 'A small file in C:\Windows\Minidump per crash (usually under 1 MB), plus one larger file that is replaced each time.'
    Test     = {
        param($Facts)
        $v = $Facts.CrashDump
        if ($v.Exists -and [int]$v.Value -ne 0) { return New-CeResult -Status Ok -Summary 'Windows saves crash dumps.' }
        if (-not $v.Exists) { return New-CeResult -Status Ok -Summary 'Windows uses its default crash dump setting.' }
        if (@($Facts.BlueScreens).Count -gt 0 -or @($Facts.HardShutdowns).Count -gt 0) {
            return New-CeResult -Status Recommended -Summary 'Crash dumps are turned off, so the blue screens on this PC leave no evidence of their cause.'
        }
        return New-CeResult -Status Optional -Summary 'Crash dumps are turned off.'
    }
    Apply    = {
        param($Facts, $Selected)
        $before = $Facts.CrashDump
        Set-CeRegValue -Path $script:CeCrashControlKey -Name 'CrashDumpEnabled' -Value 7 -Kind DWord
        return [pscustomobject]@{ Existed = [bool]$before.Exists; Value = $before.Value }
    }
    Undo     = {
        param($U)
        if ($U.Existed) { Set-CeRegValue -Path $script:CeCrashControlKey -Name 'CrashDumpEnabled' -Value ([int]$U.Value) -Kind DWord }
        else { Remove-CeRegValue -Path $script:CeCrashControlKey -Name 'CrashDumpEnabled' }
    }
}
