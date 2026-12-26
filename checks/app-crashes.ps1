# Apps that crash, and the file that crashes them.
Register-CeCheck @{
    Id     = 'app-crashes'
    Name   = 'Apps that crash'
    Impact = 'Medium'
    Kind   = 'Advice'
    Why    = 'Windows records the file an app was running when it crashed. If the same outside file (a graphics driver, an overlay, antivirus) crashes several different apps, that file is the cause, not the apps.'
    Test   = {
        param($Facts)
        $crashes = @($Facts.AppCrashes)
        if ($crashes.Count -eq 0) { return New-CeResult -Status Ok -Summary ('No app crashes in the last {0} days.' -f $Facts.Days) }
        $details = @()
        $shared = @(Find-CeSharedModules -Crashes $crashes)
        foreach ($s in ($shared | Select-Object -First 3)) {
            $m = Get-CeModuleInfo -Name $s.Module
            $what = 'a file from another program'
            if ($m.Known) { $what = $m.What }
            $details += ('{0} ({1}) crashed {2} different apps: {3}.' -f $s.Module, $what, $s.Apps.Count, (($s.Apps | Select-Object -First 5) -join ', '))
            $cat = $m.Category
            if ($script:CeCategoryAdvice.ContainsKey($cat)) { $details += ('To do: ' + $script:CeCategoryAdvice[$cat][0]) }
        }
        foreach ($a in (Get-CeAppCrashSummary -Crashes $crashes | Select-Object -First 5)) {
            $top = @($a.Modules.GetEnumerator() | Sort-Object @{ Expression = 'Value'; Descending = $true }, Name)[0]
            $m = Get-CeModuleInfo -Name $top.Name
            $hint = ''
            if ($a.App -match $script:CeWindowsAppPattern) { $hint = ', a part of Windows itself; the "system-files" repair is the usual fix' }
            elseif ($m.Known -and -not $m.Generic) { $hint = ', ' + $m.What }
            elseif ($m.Generic) { $hint = ', inside the app itself; update or reinstall it' }
            $details += ('{0} crashed {1} time(s), mostly in {2}{3}.' -f $a.App, $a.Count, $top.Name, $hint)
        }
        $status = 'Advice'
        if ($shared.Count -gt 0) { $status = 'Problem' }
        return New-CeResult -Status $status -Summary ('{0} app crash(es) in the last {1} days.' -f $crashes.Count, $Facts.Days) -Details $details
    }
}
