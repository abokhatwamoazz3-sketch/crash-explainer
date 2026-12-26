# Driver Verifier left on after a forum guide: it causes blue screens on purpose.
Register-CeCheck @{
    Id         = 'driver-verifier'
    Name       = 'Turn off Driver Verifier'
    Impact     = 'Big'
    Why        = 'Driver Verifier is a test tool that stress-tests drivers and causes a blue screen (0xC4) whenever one misbehaves. Guides sometimes tell people to turn it on, and it is easy to forget it is still running. It also slows the PC down.'
    Tradeoff   = 'Nothing for everyday use. Undo turns it back on with the same settings after a restart.'
    NeedsRestart = $true
    Test       = {
        param($Facts)
        if (-not $Facts.VerifyDrivers.Exists -and -not $Facts.VerifyLevel.Exists) { return New-CeResult -Status Ok -Summary 'Driver Verifier is off.' }
        $which = [string]$Facts.VerifyDrivers.Value
        if (-not $which) { $which = '(settings only)' }
        return New-CeResult -Status Recommended -Summary ('Driver Verifier is on, checking: {0}' -f $which)
    }
    Apply      = {
        param($Facts, $Selected)
        $u = [pscustomobject]@{
            Drivers = [pscustomobject]@{ Exists = [bool]$Facts.VerifyDrivers.Exists; Value = $Facts.VerifyDrivers.Value; Kind = $Facts.VerifyDrivers.Kind }
            Level = [pscustomobject]@{ Exists = [bool]$Facts.VerifyLevel.Exists; Value = $Facts.VerifyLevel.Value; Kind = $Facts.VerifyLevel.Kind }
        }
        Invoke-CeVerifierReset
        # Make sure it is really off, whatever verifier.exe reported.
        Remove-CeRegValue -Path $script:CeVerifierKey -Name 'VerifyDrivers'
        Remove-CeRegValue -Path $script:CeVerifierKey -Name 'VerifyDriverLevel'
        Write-Host '  Restart the PC to finish turning off Driver Verifier.' -ForegroundColor Yellow
        return $u
    }
    Undo       = {
        param($U)
        foreach ($pair in @(@('VerifyDrivers', $U.Drivers), @('VerifyDriverLevel', $U.Level))) {
            $v = $pair[1]
            if ($v.Exists) {
                $kind = [string]$v.Kind
                if (-not $kind) { $kind = 'String' }
                Set-CeRegValue -Path $script:CeVerifierKey -Name $pair[0] -Value $v.Value -Kind $kind
            }
        }
    }
}
