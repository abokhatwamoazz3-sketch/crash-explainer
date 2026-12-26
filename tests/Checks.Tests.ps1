# Checks, fixes and undo, run against made-up PCs from Profiles.ps1.

function Use-CeProfile {
    param([string]$Name, [hashtable]$Extra = @{})
    $p = Get-CeProfile $Name
    foreach ($k in $Extra.Keys) { $p[$k] = $Extra[$k] }
    Reset-CeFake -Profile $p
    return (Get-CeFacts)
}
function Get-CeTestResult { param($Facts, [string]$Id); return @(Invoke-CeChecks -Facts $Facts -Only @($Id))[0].Result }

It 'every check is complete and has a unique id' {
    Assert-True (@(Get-CeChecks).Count -ge 10)
    foreach ($c in Get-CeChecks) { Assert-True ($c.Why.Length -gt 40) "$($c.Id) needs a real Why" }
    $threw = $false
    try { Register-CeCheck @{ Id = 'blue-screens'; Name = 'x'; Impact = 'Big'; Why = 'x'; Kind = 'Advice'; Test = { } } } catch { $threw = $true }
    Assert-True $threw
}

It 'a healthy PC has nothing found and nothing recommended' {
    $f = Use-CeProfile 'healthy'
    $bad = @(Invoke-CeChecks -Facts $f | Where-Object { 'Problem', 'Recommended', 'Error' -contains $_.Result.Status })
    Assert-Equal 0 $bad.Count (($bad | ForEach-Object { $_.Check.Id + ': ' + $_.Result.Summary }) -join '; ')
}

It 'explains the graphics blue screens on a gaming PC' {
    $f = Use-CeProfile 'gamer-gpu'
    Assert-Equal 3 @($f.BlueScreens).Count 'The 2-month-old dump is outside the 30 days'
    $r = Get-CeTestResult $f 'blue-screens'
    Assert-Equal 'Problem' $r.Status
    Assert-True ($r.Summary -match '3 blue screen.*0x116 VIDEO_TDR_FAILURE') $r.Summary
    Assert-True ($r.Details[0] -match '^2 x 0x116') $r.Details[0]
    Assert-True (($r.Details -join ' ') -match 'clean install') 'Graphics advice expected'
}

It 'deep reads each dump once with the debugger and names the driver' {
    $f = Use-CeProfile 'gamer-gpu'
    Assert-True ((Get-CeTestResult $f 'driver-names').Summary -match '2 crash dump')
    $n = Invoke-CeDeep -Facts $f 6>$null
    Assert-Equal 2 $n
    $f2 = Get-CeFacts
    $r = Get-CeTestResult $f2 'blue-screens'
    Assert-True (($r.Details -join ' ') -match 'named nvlddmkm\.sys \(NVIDIA graphics driver\) in 2 crash') ($r.Details -join ' | ')
    Assert-Equal 'Ok' (Get-CeTestResult $f2 'driver-names').Status
    $calls = $script:Fake.Calls.Count
    [void](Invoke-CeDeep -Facts $f2 6>$null)
    Assert-Equal $calls $script:Fake.Calls.Count 'Dumps already read must not be read again'
}

It 'without the debugger it says how to get one' {
    $f = Use-CeProfile 'gamer-gpu' @{ Debugger = $null }
    $r = Get-CeTestResult $f 'driver-names'
    Assert-True (($r.Details -join ' ') -match 'Debugging Tools for Windows')
    Assert-Equal 0 (Invoke-CeDeep -Facts $f 6>$null)
}

It 'blames the graphics driver that crashes several apps' {
    $f = Use-CeProfile 'gamer-gpu'
    $r = Get-CeTestResult $f 'app-crashes'
    Assert-Equal 'Problem' $r.Status
    Assert-True ($r.Details[0] -match 'nvwgf2umx\.dll \(NVIDIA graphics driver\) crashed 3 different apps') $r.Details[0]
    Assert-True (($r.Details -join ' ') -match 'notepad\+\+\.exe crashed 1 time\(s\), mostly in ntdll\.dll, inside the app itself')
}

It 'separates a held power button from a power cut' {
    $r = Get-CeTestResult (Use-CeProfile 'gamer-gpu') 'hard-shutdowns'
    Assert-Equal 'Problem' $r.Status
    Assert-True (($r.Details -join ' ') -match '1 time\(s\) the power button was held')
    Assert-True (($r.Details -join ' ') -match '1 time\(s\) power was cut')
}

It 'counts graphics driver resets' {
    $r = Get-CeTestResult (Use-CeProfile 'gamer-gpu') 'graphics-resets'
    Assert-Equal 'Problem' $r.Status
    Assert-True ($r.Details[0] -match '3 x nvlddmkm \(NVIDIA graphics driver\)') $r.Details[0]
}

It 'a single corrected PCIe error is advice, not a problem' {
    Assert-Equal 'Advice' (Get-CeTestResult (Use-CeProfile 'gamer-gpu') 'hardware-errors').Status
}

It 'a failing drive says to back up first' {
    $f = Use-CeProfile 'dying-drive'
    $r = Get-CeTestResult $f 'disk-trouble'
    Assert-Equal 'Problem' $r.Status
    Assert-True ($r.Summary -match 'Back up')
    Assert-True (($r.Details -join ' ') -match 'wear: 91% used, 12 uncorrected read errors')
    $b = Get-CeTestResult $f 'blue-screens'
    Assert-True ($b.Summary -match '0x7A KERNEL_DATA_INPAGE_ERROR') 'Newest code first when counts tie'
}

It 'turns Driver Verifier off and undo puts back the exact settings' {
    $f = Use-CeProfile 'dying-drive'
    Assert-Equal 'Recommended' (Get-CeTestResult $f 'driver-verifier').Status
    $before = Get-CeFakeState
    $entry = Invoke-CeApply -Check (Get-CeCheck 'driver-verifier') -Facts $f 6>$null
    Assert-True ($script:Fake.Calls -contains 'verifier /reset')
    Assert-True (-not $script:Fake.Reg.ContainsKey($script:CeVerifierKey + '|VerifyDrivers'))
    Invoke-CeUndoEntry -Entry $entry
    Assert-Equal $before (Get-CeFakeState)
    Assert-Equal 'DWord' $script:Fake.Reg[$script:CeVerifierKey + '|VerifyDriverLevel'].Kind
}

It 'turns crash dumps back on when they were off and the PC crashes' {
    $f = Use-CeProfile 'dying-drive'
    Assert-Equal 'Recommended' (Get-CeTestResult $f 'crash-dumps').Status
    $entry = Invoke-CeApply -Check (Get-CeCheck 'crash-dumps') -Facts $f
    Assert-Equal 7 $script:Fake.Reg[$script:CeCrashControlKey + '|CrashDumpEnabled'].Value
    Invoke-CeUndoEntry -Entry $entry
    Assert-Equal 0 $script:Fake.Reg[$script:CeCrashControlKey + '|CrashDumpEnabled'].Value
}

It 'on a failing drive, says to back up before repairing Windows files' {
    $f = Use-CeProfile 'dying-drive'
    $r = Get-CeTestResult $f 'system-files'
    Assert-Equal 'Optional' $r.Status
    Assert-True ($r.Summary -match '^Back up first')
    Assert-True (((Get-CeTestResult $f 'app-crashes').Details -join ' ') -match 'explorer\.exe crashed 2 time\(s\), mostly in ntdll\.dll, a part of Windows itself')
    Assert-True (((Get-CeTestResult $f 'blue-screens').Details -join ' ') -match 'Turn off Driver Verifier')
}

It 'offers to repair Windows files after a CRITICAL_PROCESS_DIED, but fix -Yes only runs it when asked' {
    $f = Use-CeProfile 'dying-drive' @{ DiskHealth = @(); Events = (Get-CeProfile 'dying-drive').Events }
    $f.DiskProblems = @()
    Assert-Equal 'Recommended' (Get-CeTestResult $f 'system-files').Status
    $results = @(Invoke-CeChecks -Facts $f)
    $plan = @(Get-CeAutoSelection -Results $results)
    Assert-True (@($plan | Where-Object { $_.Entry.Check.Id -eq 'system-files' }).Count -eq 0)
    $plan2 = @(Get-CeAutoSelection -Results $results -IncludeOneWay)
    [void](Invoke-CeApplyPlan -Facts $f -Plan $plan2 6>$null)
    Assert-True ($script:Fake.Calls -contains 'dism+sfc')
    Assert-Equal 2 @(Get-CeOpenJournalEntries).Count 'The repair is not in the undo journal'
}

It 'fix -Yes then undo -All restores every setting' {
    $f = Use-CeProfile 'dying-drive'
    $before = Get-CeFakeState
    [void](Invoke-CeApplyPlan -Facts $f -Plan @(Get-CeAutoSelection -Results @(Invoke-CeChecks -Facts $f)) 6>$null)
    Assert-True ($before -ne (Get-CeFakeState))
    [void](Invoke-CeUndoCommand -All 6>$null)
    Assert-Equal $before (Get-CeFakeState)
}

It 'the report has the findings and the crash list, and hides the user folder' {
    $f = Use-CeProfile 'gamer-gpu'
    $f.BlueScreens[0].Dump = 'C:\Users\example-user\AppData\Local\CrashDumps\x.dmp'
    $text = New-CeReportText -Facts $f -Results @(Invoke-CeChecks -Facts $f) -UserProfile 'C:\Users\example-user'
    Assert-True ($text -match '## Blue screens')
    Assert-True ($text -match '\| 2026-12-18 21:13 \| 0x116 \| VIDEO_TDR_FAILURE')
    Assert-True ($text -notmatch '## Turn off Driver Verifier') 'Checks that are fine are left out'
    Assert-True ($text -notmatch 'example-user')
}

It 'a check that crashes shows as an error instead of stopping the scan' {
    $f = Use-CeProfile 'healthy'
    Register-CeCheck @{ Id = 'zz-crash'; Name = 'Crashes'; Impact = 'Small'; Kind = 'Advice'; Why = 'test'; Test = { throw 'boom' } }
    try {
        $crash = @(Invoke-CeChecks -Facts $f | Where-Object { $_.Check.Id -eq 'zz-crash' })[0]
        Assert-Equal 'Error' $crash.Result.Status
    } finally { $script:CeChecks.Remove('zz-crash') }
}
