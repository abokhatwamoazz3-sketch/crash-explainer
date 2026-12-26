# Analysis.ps1
# Pure functions: turn event log entries, dump headers and debugger output
# into crashes, causes and counts. No Windows calls here, so all of it is tested.

function ConvertFrom-CeBugcheckText {
    # "0x0000009f (0x0000000000000003, 0xffffc00b1a2b3c40, ...)" from event 1001.
    param([string]$Text)
    $m = [regex]::Match([string]$Text, '0x([0-9a-fA-F]{1,16})\s*\(([^)]*)\)')
    if (-not $m.Success) {
        $m2 = [regex]::Match([string]$Text, '0x([0-9a-fA-F]{1,16})')
        if (-not $m2.Success) { return $null }
        return [pscustomobject]@{ Code = [Convert]::ToInt64($m2.Groups[1].Value, 16); Params = @() }
    }
    $params = @()
    foreach ($p in ($m.Groups[2].Value -split ',')) {
        $t = $p.Trim()
        if ($t -match '^0x([0-9a-fA-F]+)$') { $params += ('0x' + $Matches[1].ToLower()) }
    }
    return [pscustomobject]@{ Code = [Convert]::ToInt64($m.Groups[1].Value, 16); Params = $params }
}

function Read-CeDumpHeader {
    # Kernel dump header: "PAGEDU64" (64-bit) keeps the code at 0x38 and the four
    # parameters at 0x40; "PAGEDUMP" (32-bit) at 0x20 and 0x24.
    param([byte[]]$Bytes)
    if (-not $Bytes -or $Bytes.Length -lt 0x60) { return $null }
    $sig = [Text.Encoding]::ASCII.GetString($Bytes, 0, 8)
    if ($sig -eq 'PAGEDU64') {
        $code = [BitConverter]::ToUInt32($Bytes, 0x38)
        $params = @()
        foreach ($o in 0x40, 0x48, 0x50, 0x58) { $params += ('0x{0:x16}' -f [BitConverter]::ToUInt64($Bytes, $o)) }
        return [pscustomobject]@{ Code = [int64]$code; Params = $params; Bits = 64 }
    }
    if ($sig -eq 'PAGEDUMP') {
        $code = [BitConverter]::ToUInt32($Bytes, 0x20)
        $params = @()
        foreach ($o in 0x24, 0x28, 0x2C, 0x30) { $params += ('0x{0:x8}' -f [BitConverter]::ToUInt32($Bytes, $o)) }
        return [pscustomobject]@{ Code = [int64]$code; Params = $params; Bits = 32 }
    }
    return $null
}

function Get-CeNamedInt {
    param($Named, [string]$Name)
    if (-not $Named -or -not $Named.ContainsKey($Name)) { return 0 }
    $v = [string]$Named[$Name]
    if ($v -match '^0x([0-9a-fA-F]+)$') { return [Convert]::ToInt64($Matches[1], 16) }
    $n = [int64]0
    if ([int64]::TryParse($v, [ref]$n)) { return $n }
    return 0
}

function Get-CeBlueScreens {
    # One entry per blue screen, merged from event 1001, Kernel-Power 41 and
    # the minidump files (the same crash often shows up in all three).
    param($Events, [object[]]$Minidumps)
    $raw = @()
    foreach ($e in @($Events.Bugchecks)) {
        $text = ''
        if (@($e.Values).Count -gt 0) { $text = [string]$e.Values[0] }
        $b = ConvertFrom-CeBugcheckText -Text $text
        if (-not $b) { $b = ConvertFrom-CeBugcheckText -Text $e.Message }
        if (-not $b) { continue }
        $dump = ''
        if (@($e.Values).Count -gt 1) { $dump = [string]$e.Values[1] }
        $raw += [pscustomobject]@{ Time = $e.Time; Code = (ConvertTo-CeUInt32 $b.Code); Params = $b.Params; Dump = $dump; Source = 'event 1001' }
    }
    foreach ($e in @($Events.KernelPower)) {
        $code = Get-CeNamedInt $e.Named 'BugcheckCode'
        if ($code -eq 0) { continue }
        $raw += [pscustomobject]@{ Time = $e.Time; Code = (ConvertTo-CeUInt32 $code); Params = @(); Dump = ''; Source = 'Kernel-Power 41' }
    }
    foreach ($d in @($Minidumps)) {
        $h = Read-CeDumpHeader -Bytes $d.Header
        if (-not $h) { continue }
        $raw += [pscustomobject]@{ Time = $d.Time; Code = $h.Code; Params = $h.Params; Dump = $d.Path; Source = 'minidump' }
    }
    $merged = @()
    foreach ($r in @($raw | Sort-Object Time)) {
        $same = $null
        foreach ($m in $merged) {
            if ((ConvertTo-CeBugcheckCode $m.Code) -eq (ConvertTo-CeBugcheckCode $r.Code) -and [math]::Abs(($m.Time - $r.Time).TotalMinutes) -le 15) { $same = $m; break }
        }
        if ($same) {
            if (-not $same.Dump -and $r.Dump) { $same.Dump = $r.Dump }
            if (@($same.Params).Count -eq 0 -and @($r.Params).Count -gt 0) { $same.Params = $r.Params }
            if ($same.Sources -notcontains $r.Source) { $same.Sources += $r.Source }
        } else {
            $merged += [pscustomobject]@{ Time = $r.Time; Code = (ConvertTo-CeBugcheckCode $r.Code); Params = @($r.Params); Dump = $r.Dump; Sources = @($r.Source) }
        }
    }
    return @($merged | Sort-Object Time -Descending)
}

function Get-CeHardShutdowns {
    # Kernel-Power 41 with no blue screen: the PC lost power, froze hard, or
    # someone held the power button.
    param($Events)
    $out = @()
    foreach ($e in @($Events.KernelPower)) {
        if ((Get-CeNamedInt $e.Named 'BugcheckCode') -ne 0) { continue }
        $kind = 'Unknown'
        if ((Get-CeNamedInt $e.Named 'PowerButtonTimestamp') -ne 0) { $kind = 'PowerButton' }
        elseif ((Get-CeNamedInt $e.Named 'SleepInProgress') -ne 0) { $kind = 'DuringSleep' }
        $out += [pscustomobject]@{ Time = $e.Time; Kind = $kind }
    }
    return $out
}

function Get-CeAppCrashes {
    # Event 1000 "Application Error": positions 0 app, 3 module, 6 exception code.
    param($Events)
    $out = @()
    foreach ($e in @($Events.AppCrashes)) {
        $v = @($e.Values)
        if ($v.Count -lt 7) { continue }
        $out += [pscustomobject]@{ Time = $e.Time; App = ([string]$v[0]).ToLower(); Module = ([string]$v[3]).ToLower(); Exception = ([string]$v[6]).ToLower() }
    }
    return $out
}

function Get-CeAppCrashSummary {
    param([object[]]$Crashes)
    $apps = @{}
    foreach ($c in @($Crashes)) {
        if (-not $apps.ContainsKey($c.App)) { $apps[$c.App] = [pscustomobject]@{ App = $c.App; Count = 0; Modules = @{}; Last = $c.Time } }
        $a = $apps[$c.App]
        $a.Count++
        if (-not $a.Modules.ContainsKey($c.Module)) { $a.Modules[$c.Module] = 0 }
        $a.Modules[$c.Module]++
        if ($c.Time -gt $a.Last) { $a.Last = $c.Time }
    }
    return @($apps.Values | Sort-Object @{ Expression = 'Count'; Descending = $true }, App)
}

function Find-CeSharedModules {
    # A file that is not part of the app and crashes two or more different
    # apps is very likely the real cause (a graphics driver, overlay, antivirus).
    param([object[]]$Crashes)
    $byModule = @{}
    foreach ($c in @($Crashes)) {
        if (-not $c.Module) { continue }
        if ((Get-CeModuleInfo -Name $c.Module).Generic) { continue }
        $appBase = [IO.Path]::GetFileNameWithoutExtension($c.App)
        if ($c.Module -eq $c.App -or $c.Module -like "$appBase*") { continue }
        if (-not $byModule.ContainsKey($c.Module)) { $byModule[$c.Module] = [pscustomobject]@{ Module = $c.Module; Apps = @(); Count = 0 } }
        $m = $byModule[$c.Module]
        $m.Count++
        if ($m.Apps -notcontains $c.App) { $m.Apps += $c.App }
    }
    return @($byModule.Values | Where-Object { $_.Apps.Count -ge 2 } | Sort-Object @{ Expression = { $_.Apps.Count }; Descending = $true }, @{ Expression = 'Count'; Descending = $true })
}

function Get-CeDisplayResets {
    # "Display driver X stopped responding and has successfully recovered" (Display 4101)
    # plus the graphics drivers' own error events.
    param($Events)
    $out = @()
    foreach ($e in @($Events.Display)) {
        $driver = ''
        if ($e.Provider -eq 'Display' -and $e.Id -ne 4101) { continue }
        if ($e.Provider -eq 'Display' -and @($e.Values).Count -gt 0) { $driver = [string]$e.Values[0] }
        elseif ($e.Provider -ne 'Display') { $driver = $e.Provider }
        $out += [pscustomobject]@{ Time = $e.Time; Driver = $driver.ToLower(); Provider = $e.Provider; Id = $e.Id }
    }
    return $out
}

$script:CeDiskEventText = @{
    'disk|7'      = 'a bad block was found on the drive'
    'disk|11'     = 'the drive controller reported an error'
    'disk|51'     = 'an error happened while paging to the drive'
    'disk|52'     = 'the drive itself predicts it will fail'
    'disk|153'    = 'reads or writes had to be retried'
    'disk|154'    = 'the drive returned a fatal error'
    'disk|157'    = 'the drive disappeared while in use'
    'ntfs|55'     = 'the file system on a drive is damaged'
    'ntfs|98'     = 'a volume needs to be checked for errors'
    'ntfs|130'    = 'the file system repaired damage'
    'ntfs|137'    = 'the file system could not repair damage'
    'storahci|129' = 'the drive stopped responding and was reset'
    'stornvme|129' = 'the SSD stopped responding and was reset'
    'stornvme|11'  = 'the SSD controller reported an error'
    'volmgr|161'  = 'Windows could not save a crash dump (page file or disk problem)'
}

function Get-CeDiskProblems {
    param($Events)
    $groups = @{}
    foreach ($e in @($Events.Disk)) {
        $prov = ([string]$e.Provider).ToLower() -replace '^microsoft-windows-', ''
        $key = $prov + '|' + $e.Id
        $text = $script:CeDiskEventText[$key]
        if (-not $text) {
            if ($prov -match '^iastor') { $text = 'the Intel storage driver reported a problem' }
            else { continue }
        }
        if (-not $groups.ContainsKey($key)) { $groups[$key] = [pscustomobject]@{ Key = $key; Text = $text; Count = 0; Last = $e.Time; Serious = ($key -in @('disk|7', 'disk|52', 'disk|154', 'ntfs|55', 'ntfs|137', 'disk|51')) } }
        $g = $groups[$key]
        $g.Count++
        if ($e.Time -gt $g.Last) { $g.Last = $e.Time }
    }
    return @($groups.Values | Sort-Object @{ Expression = 'Serious'; Descending = $true }, @{ Expression = 'Count'; Descending = $true })
}

function Get-CeWheaSummary {
    # WHEA-Logger: 1 and 18 are fatal hardware errors; 17, 19, 47 were corrected.
    param($Events)
    $fatal = 0; $corrected = 0; $pcie = 0; $memory = 0; $cpu = 0
    foreach ($e in @($Events.Whea)) {
        switch ($e.Id) {
            1 { $fatal++ }
            18 { $fatal++; $cpu++ }
            17 { $corrected++; $pcie++ }
            19 { $corrected++; $cpu++ }
            47 { $corrected++; $memory++ }
            46 { $fatal++; $memory++ }
            default { $corrected++ }
        }
    }
    return [pscustomobject]@{ Fatal = $fatal; Corrected = $corrected; Pcie = $pcie; Memory = $memory; Cpu = $cpu; Total = @($Events.Whea).Count }
}

function ConvertFrom-CeDebuggerOutput {
    # The useful lines of "!analyze -v".
    param([string[]]$Lines)
    $r = [ordered]@{ Image = ''; Module = ''; Process = ''; Bucket = ''; Code = '' }
    foreach ($l in @($Lines)) {
        $t = [string]$l
        if ($t -match '^\s*IMAGE_NAME:\s+(\S+)') { $r.Image = $Matches[1] }
        elseif ($t -match '^\s*MODULE_NAME:\s+(\S+)') { $r.Module = $Matches[1] }
        elseif ($t -match '^\s*PROCESS_NAME:\s+(\S+)') { $r.Process = $Matches[1] }
        elseif ($t -match '^\s*FAILURE_BUCKET_ID:\s+(\S+)') { $r.Bucket = $Matches[1] }
        elseif ($t -match '^\s*BUGCHECK_CODE:\s+([0-9a-fA-F]+)') { $r.Code = $Matches[1] }
    }
    if (-not $r.Image -and -not $r.Module) { return $null }
    return [pscustomobject]$r
}

function Format-CeDate { param([datetime]$Time); return $Time.ToString('MMM d, HH:mm', [Globalization.CultureInfo]::InvariantCulture) }
