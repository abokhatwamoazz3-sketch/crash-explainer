# DISM + SFC: Windows' own repair for damaged system files.
Register-CeCheck @{
    Id       = 'system-files'
    Name     = 'Repair damaged Windows files (DISM and SFC)'
    Impact   = 'Medium'
    Kind     = 'OneWay'
    Why      = 'Some crashes come from damaged Windows files, after a power cut, a failing drive or a broken update. DISM downloads clean copies from Windows Update and SFC puts them in place. Both are Microsoft''s own tools.'
    Tradeoff = 'Takes 10 to 30 minutes and needs internet. It only replaces damaged Windows files, so there is nothing to undo.'
    Test     = {
        param($Facts)
        $system = @($Facts.BlueScreens | Where-Object { (Get-CeBugcheckInfo -Code $_.Code).Category -eq 'System' }).Count
        $shell = @($Facts.AppCrashes | Where-Object { $_.App -match $script:CeWindowsAppPattern }).Count
        $failing = @($Facts.DiskProblems | Where-Object { $_.Serious }).Count -gt 0 -or @($Facts.DiskHealth | Where-Object { $_.Health -and $_.Health -ne 'Healthy' }).Count -gt 0
        if ($failing -and ($system -gt 0 -or $shell -gt 0)) { return New-CeResult -Status Optional -Summary 'Back up first: the drive looks like it is failing, so repaired files may get damaged again. Replace the drive, then repair.' }
        if ($system -gt 0) { return New-CeResult -Status Recommended -Summary ('{0} blue screen(s) of a kind that damaged Windows files can cause.' -f $system) }
        if ($shell -ge 3) { return New-CeResult -Status Recommended -Summary ('Parts of Windows itself crashed {0} time(s) (taskbar, Start, search or system services).' -f $shell) }
        if (@($Facts.BlueScreens).Count -gt 0 -or $shell -gt 0) { return New-CeResult -Status Optional -Summary 'Worth running once after crashes, to rule out damaged Windows files.' }
        return New-CeResult -Status NotApplicable -Summary 'No sign of damaged Windows files.'
    }
    Apply    = {
        param($Facts, $Selected)
        $r = Invoke-CeSystemRepair
        if ($r.Dism -ne 0) { Write-Host ('  DISM ended with code {0}; see C:\Windows\Logs\DISM\dism.log' -f $r.Dism) -ForegroundColor Yellow }
        return $r
    }
}
