# Drive errors in the event log and the drives' own health status.
Register-CeCheck @{
    Id     = 'disk-trouble'
    Name   = 'Drive errors and drive health'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'A failing drive causes crashes, freezes and damaged Windows files. Windows logs bad blocks, resets and paging errors, and the drive reports its own health. Catching this early saves your files.'
    Test   = {
        param($Facts)
        $details = @()
        $serious = 0
        foreach ($p in @($Facts.DiskProblems)) {
            $details += ('{0} x {1} (last {2})' -f $p.Count, $p.Text, (Format-CeDate $p.Last))
            if ($p.Serious) { $serious += $p.Count }
        }
        $badHealth = @()
        foreach ($d in @($Facts.DiskHealth)) {
            $notes = @()
            if ($d.Health -and $d.Health -ne 'Healthy') { $notes += ('health: ' + $d.Health) }
            if ($null -ne $d.Wear -and [int]$d.Wear -ge 80) { $notes += ('wear: {0}% used' -f $d.Wear) }
            if ($null -ne $d.ReadErrors -and [int64]$d.ReadErrors -gt 0) { $notes += ('{0} uncorrected read errors' -f $d.ReadErrors) }
            if ($notes.Count) { $badHealth += $d.Name; $details += ('{0}: {1}' -f $d.Name, ($notes -join ', ')) }
        }
        if ($details.Count -eq 0) { return New-CeResult -Status Ok -Summary ('No drive errors in the last {0} days, and the drives report healthy.' -f $Facts.Days) }
        if ($serious -gt 0 -or $badHealth.Count -gt 0) {
            $details += 'To do: back up your files now, before anything else.'
            $details += 'To do: run the drive maker''s tool (Samsung Magician, WD Dashboard, Crucial Storage Executive...) for a full test and firmware update; replace the drive if it fails.'
            return New-CeResult -Status Problem -Summary 'The drive shows signs of failing. Back up your files now.' -Details $details
        }
        $details += 'To do: update the SSD firmware and storage (chipset) drivers; on a desktop, reseat the drive''s cable.'
        return New-CeResult -Status Advice -Summary 'Windows logged some drive warnings.' -Details $details
    }
}
