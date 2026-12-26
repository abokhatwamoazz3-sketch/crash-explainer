# Pure analysis: codes, dump headers, merging, culprits.

It 'reads the stop code and parameters from event 1001' {
    $b = ConvertFrom-CeBugcheckText -Text '0x0000009f (0x0000000000000003, 0xffffc00b1a2b3c40, 0xfffff80412345678, 0xffffc00b1a2b3000)'
    Assert-Equal (0x9F) $b.Code
    Assert-Equal 4 $b.Params.Count
    Assert-Equal '0xffffc00b1a2b3c40' $b.Params[1]
}

It 'knows common codes, the 0x10000000 variants, and codes above 0x7FFFFFFF' {
    Assert-Equal 'VIDEO_TDR_FAILURE' (Get-CeBugcheckInfo -Code 0x116).Name
    $i = Get-CeBugcheckInfo -Code 0x1000007E
    Assert-Equal 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED' $i.Name
    Assert-Equal '0x7E' $i.Hex
    Assert-Equal 'WINLOGON_FATAL_ERROR' (Get-CeBugcheckInfo -Code 3221226010).Name
    Assert-Equal 'System' (Get-CeBugcheckInfo -Code 3221226010).Category
    $u = Get-CeBugcheckInfo -Code 0x12345
    Assert-True (-not $u.Known)
}

It 'every known code has a plain explanation and a category with advice' {
    foreach ($k in $script:CeBugchecks.Keys) {
        $v = $script:CeBugchecks[$k]
        Assert-True ($v.Plain.Length -gt 30) "$($v.Name) needs a real explanation"
        Assert-True ($script:CeCategoryAdvice.ContainsKey($v.Category)) "$($v.Name): no advice for $($v.Category)"
    }
}

It 'reads the stop code from a 64-bit and a 32-bit dump header' {
    $h = Read-CeDumpHeader -Bytes (New-CeDumpHeader 0x133)
    Assert-Equal (0x133) $h.Code
    Assert-Equal '0x0000000000000003' $h.Params[0]
    Assert-Equal 64 $h.Bits
    $b = New-Object byte[] 96
    [Array]::Copy([Text.Encoding]::ASCII.GetBytes('PAGEDUMP'), 0, $b, 0, 8)
    [Array]::Copy([BitConverter]::GetBytes([uint32]0xD1), 0, $b, 0x20, 4)
    Assert-Equal (0xD1) (Read-CeDumpHeader -Bytes $b).Code
    Assert-True ($null -eq (Read-CeDumpHeader -Bytes (New-Object byte[] 96)))
    Assert-True ($null -eq (Read-CeDumpHeader -Bytes $null))
}

It 'merges the same blue screen from the event log, Kernel-Power and the dump file' {
    $p = Get-CeProfile 'gamer-gpu'
    $all = @(Get-CeBlueScreens -Events $p.Events -Minidumps $p.Minidumps)
    Assert-Equal 4 $all.Count 'Three recent crashes plus one old dump'
    $newest = $all[0]
    Assert-Equal (0x116) $newest.Code
    Assert-Equal 3 $newest.Sources.Count
    Assert-Equal 'C:\Windows\Minidump\121826-0001-01.dmp' $newest.Dump
    Assert-Equal (0x7E) @($all | Where-Object { $_.Time.Day -eq 2 -and $_.Time.Month -eq 12 })[0].Code
}

It 'tells a held power button from a power cut' {
    $s = @(Get-CeHardShutdowns -Events (Get-CeProfile 'gamer-gpu').Events)
    Assert-Equal 2 $s.Count
    Assert-Equal 1 @($s | Where-Object { $_.Kind -eq 'PowerButton' }).Count
    Assert-Equal 1 @($s | Where-Object { $_.Kind -eq 'Unknown' }).Count
}

It 'finds a file that crashes several different apps, and ignores general Windows files' {
    $c = @(Get-CeAppCrashes -Events (Get-CeProfile 'gamer-gpu').Events)
    Assert-Equal 5 $c.Count
    $shared = @(Find-CeSharedModules -Crashes $c)
    Assert-Equal 1 $shared.Count
    Assert-Equal 'nvwgf2umx.dll' $shared[0].Module
    Assert-Equal 3 $shared[0].Apps.Count
    $own = @(Find-CeSharedModules -Crashes @(
            [pscustomobject]@{ App = 'a.exe'; Module = 'ntdll.dll' }, [pscustomobject]@{ App = 'b.exe'; Module = 'ntdll.dll' },
            [pscustomobject]@{ App = 'c.exe'; Module = 'c.exe' }))
    Assert-Equal 0 $own.Count
}

It 'names well-known drivers and files' {
    Assert-Equal 'NVIDIA graphics driver' (Get-CeModuleInfo -Name 'nvlddmkm.sys').What
    Assert-Equal 'AMD graphics driver' (Get-CeModuleInfo -Name 'C:\Windows\System32\DriverStore\amdxx64.dll').What
    Assert-Equal 'Intel Wi-Fi driver' (Get-CeModuleInfo -Name 'Netwtw10.sys').What
    Assert-True (Get-CeModuleInfo -Name 'KERNELBASE.dll').Generic
    Assert-True (-not (Get-CeModuleInfo -Name 'something.sys').Known)
}

It 'ranks serious drive errors first' {
    $d = @(Get-CeDiskProblems -Events (Get-CeProfile 'dying-drive').Events)
    Assert-Equal 'disk|7' $d[0].Key
    Assert-Equal 2 $d[0].Count
    Assert-True $d[0].Serious
    Assert-Equal 3 $d.Count
}

It 'sorts hardware errors into fatal and corrected' {
    $w = Get-CeWheaSummary -Events ([pscustomobject]@{ Whea = @((New-CeEvent '2026-12-01' 'x' 18), (New-CeEvent '2026-12-01' 'x' 17), (New-CeEvent '2026-12-01' 'x' 19)) })
    Assert-Equal 1 $w.Fatal
    Assert-Equal 2 $w.Corrected
    Assert-Equal 2 $w.Cpu
    Assert-Equal 1 $w.Pcie
}

It 'reads the driver name from the debugger output' {
    $r = ConvertFrom-CeDebuggerOutput -Lines (Get-CeProfile 'gamer-gpu').DebuggerOutput['C:\Windows\Minidump\121826-0001-01.dmp']
    Assert-Equal 'nvlddmkm.sys' $r.Image
    Assert-Equal 'System' $r.Process
    Assert-True ($null -eq (ConvertFrom-CeDebuggerOutput -Lines @('nothing useful')))
}
