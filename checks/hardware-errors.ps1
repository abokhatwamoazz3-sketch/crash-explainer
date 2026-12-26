# WHEA-Logger: errors reported by the processor, memory or PCI Express bus.
Register-CeCheck @{
    Id     = 'hardware-errors'
    Name   = 'Errors reported by the hardware'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'The processor, memory and PCI Express bus report their own errors to Windows (WHEA). Fatal ones cause crashes; many corrected ones are a warning sign of unstable overclocks, heat or failing hardware.'
    Test   = {
        param($Facts)
        $w = $Facts.Whea
        if ($w.Total -eq 0) { return New-CeResult -Status Ok -Summary ('No hardware errors in the last {0} days.' -f $Facts.Days) }
        $details = @()
        if ($w.Fatal) { $details += ('{0} fatal hardware error(s). These crash the PC; Windows cannot fix them.' -f $w.Fatal) }
        if ($w.Cpu) { $details += ('{0} processor error(s): most often an overclock or undervolt, overheating, or a BIOS that needs an update.' -f $w.Cpu) }
        if ($w.Memory) { $details += ('{0} memory error(s): test the RAM and turn off XMP/EXPO to see if they stop.' -f $w.Memory) }
        if ($w.Pcie) { $details += ('{0} corrected PCI Express error(s): usually harmless, but many of them point at the graphics card or NVMe drive slot, a riser cable, or power saving on the PCIe link.' -f $w.Pcie) }
        $details += 'To do: load BIOS defaults (removes overclocks), update the BIOS, and check temperatures under load.'
        $status = 'Advice'
        if ($w.Fatal -gt 0 -or $w.Corrected -ge 10) { $status = 'Problem' }
        return New-CeResult -Status $status -Summary ('{0} hardware error(s) in the last {1} days ({2} fatal).' -f $w.Total, $Facts.Days, $w.Fatal) -Details $details
    }
}
