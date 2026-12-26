# The PC turned off without a blue screen.
Register-CeCheck @{
    Id     = 'hard-shutdowns'
    Name   = 'Sudden shutdowns without a blue screen'
    Impact = 'Big'
    Kind   = 'Advice'
    Why    = 'When a PC switches off with no blue screen, Windows had no time to record a reason. That usually means power was lost (power supply, battery, cable), the PC overheated, or it froze so hard that someone held the power button.'
    Test   = {
        param($Facts)
        $all = @($Facts.HardShutdowns)
        if ($all.Count -eq 0) { return New-CeResult -Status Ok -Summary ('No sudden shutdowns in the last {0} days.' -f $Facts.Days) }
        $button = @($all | Where-Object { $_.Kind -eq 'PowerButton' }).Count
        $sleep = @($all | Where-Object { $_.Kind -eq 'DuringSleep' }).Count
        $unknown = @($all | Where-Object { $_.Kind -eq 'Unknown' }).Count
        $details = @()
        if ($button) { $details += ('{0} time(s) the power button was held down. If the PC had frozen first, the freezes are the real problem: check graphics resets and hardware errors below.' -f $button) }
        if ($sleep) { $details += ('{0} time(s) it happened while going to sleep or asleep. Usually a driver that does not handle sleep, or a laptop battery that ran flat.' -f $sleep) }
        if ($unknown) {
            $details += ('{0} time(s) power was cut or the PC froze with no warning.' -f $unknown)
            $details += 'To do: check temperatures under load and clean dust from fans; on a desktop, a weak or ageing power supply is a common cause, especially in games.'
            $details += 'To do: undo any processor, memory or graphics overclock or undervolt.'
        }
        return New-CeResult -Status Problem -Summary ('The PC switched off suddenly {0} time(s) in the last {1} days.' -f $all.Count, $Facts.Days) -Details $details
    }
}
