# Blue screens: what each code means, how often, and what to do.
Register-CeCheck @{
    Id     = 'blue-screens'
    Name   = 'Blue screens'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'Each blue screen leaves a stop code. The code says which kind of problem it was: a driver, the graphics card, memory, the drive or the hardware. The same code again and again points at one cause.'
    Test   = {
        param($Facts)
        $crashes = @($Facts.BlueScreens)
        if ($crashes.Count -eq 0) { return New-CeResult -Status Ok -Summary ('No blue screens in the last {0} days.' -f $Facts.Days) }
        $groups = @($crashes | Group-Object { $_.Code } | Sort-Object @{ Expression = 'Count'; Descending = $true }, @{ Expression = { @($_.Group | Sort-Object Time -Descending)[0].Time }; Descending = $true })
        $details = @()
        $drivers = @{}
        foreach ($g in $groups) {
            $info = Get-CeBugcheckInfo -Code ([int64]$g.Name)
            $last = @($g.Group | Sort-Object Time -Descending)[0].Time
            $details += ('{0} x {1} {2} (last {3}): {4}' -f $g.Count, $info.Hex, $info.Name, (Format-CeDate $last), $info.Plain)
            foreach ($c in $g.Group) {
                $d = Get-CeCrashDriver -Facts $Facts -Crash $c
                if ($d) {
                    $k = $d.Image.ToLower()
                    if (-not $drivers.ContainsKey($k)) { $drivers[$k] = 0 }
                    $drivers[$k]++
                }
            }
        }
        $topInfo = Get-CeBugcheckInfo -Code ([int64]$groups[0].Name)
        $category = $topInfo.Category
        foreach ($k in @($drivers.Keys | Sort-Object { $drivers[$_] } -Descending)) {
            $m = Get-CeModuleInfo -Name $k
            $what = $m.What
            if (-not $what) { $what = 'a driver' }
            $details += ('The debugger named {0} ({1}) in {2} crash(es).' -f $k, $what, $drivers[$k])
        }
        if ($drivers.Count -gt 0) {
            $topDriver = @($drivers.Keys | Sort-Object { $drivers[$_] } -Descending)[0]
            $mi = Get-CeModuleInfo -Name $topDriver
            if ($mi.Known -and $mi.Category -ne 'App') { $category = $mi.Category }
        }
        foreach ($a in $script:CeCategoryAdvice[$category]) { $details += ('To do: ' + $a) }
        # Driver Verifier crashes are self-inflicted: always say how to stop them.
        if ($category -ne 'Verifier' -and @($crashes | Where-Object { (Get-CeBugcheckInfo -Code $_.Code).Category -eq 'Verifier' }).Count -gt 0) {
            foreach ($a in $script:CeCategoryAdvice['Verifier']) { $details += ('To do: ' + $a) }
        }
        $summary = '{0} blue screen(s) in the last {1} days, most often {2} {3}.' -f $crashes.Count, $Facts.Days, $topInfo.Hex, $topInfo.Name
        return New-CeResult -Status Problem -Summary $summary -Details $details
    }
}
