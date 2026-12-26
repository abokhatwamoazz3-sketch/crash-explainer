# "Display driver stopped responding and has recovered" and graphics blue screens.
Register-CeCheck @{
    Id     = 'graphics-resets'
    Name   = 'Graphics driver resets'
    Impact = 'Medium'
    Kind   = 'Advice'
    Why    = 'When the graphics card stops responding for 2 seconds, Windows restarts its driver: the screen goes black for a moment, or a game crashes. Many of these mean a driver problem, an overclocked or hot graphics card, or a weak power supply.'
    Test   = {
        param($Facts)
        $resets = @($Facts.DisplayResets)
        if ($resets.Count -eq 0) { return New-CeResult -Status Ok -Summary ('No graphics driver resets in the last {0} days.' -f $Facts.Days) }
        $details = @()
        foreach ($g in @($resets | Group-Object Driver | Sort-Object Count -Descending)) {
            $name = $g.Name
            if (-not $name) { $name = 'graphics driver' }
            $m = Get-CeModuleInfo -Name ($name + '.sys')
            $what = ''
            if ($m.Known) { $what = ' (' + $m.What + ')' }
            $details += ('{0} x {1}{2}' -f $g.Count, $name, $what)
        }
        foreach ($a in $script:CeCategoryAdvice['Graphics']) { $details += ('To do: ' + $a) }
        $status = 'Advice'
        if ($resets.Count -ge 3) { $status = 'Problem' }
        return New-CeResult -Status $status -Summary ('The graphics driver stopped responding {0} time(s) in the last {1} days.' -f $resets.Count, $Facts.Days) -Details $details
    }
}
