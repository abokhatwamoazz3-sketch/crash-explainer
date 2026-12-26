# Core.ps1
# The check registry, the facts every check reads, the undo journal and the
# engine that applies and reverts fixes. Checks live in checks\*.ps1.

$script:CeVersion = '0.1.0'
$script:CeChecks = [ordered]@{}
$script:CeStatusOrder = @{ Problem = 0; Recommended = 1; Optional = 2; Advice = 3; Ok = 4; NotApplicable = 5; Error = 6 }
$script:CeCrashControlKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl'
$script:CeVerifierKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'

# ---------- Check registration ----------

function Register-CeCheck {
    param([Parameter(Mandatory)][hashtable]$Definition)
    $d = $Definition
    foreach ($k in 'Id', 'Name', 'Impact', 'Why', 'Test') {
        if (-not $d.ContainsKey($k) -or $null -eq $d[$k] -or $d[$k] -eq '') { throw "Check '$($d.Id)' is missing '$k'." }
    }
    if ($d.Id -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') { throw "Check id '$($d.Id)' must be lower-case words joined by dashes." }
    if ($script:CeChecks.Contains($d.Id)) { throw "Two checks use the id '$($d.Id)'." }
    if ('Big', 'Medium', 'Small' -notcontains $d.Impact) { throw "Check '$($d.Id)': Impact must be Big, Medium or Small." }
    if (-not $d.ContainsKey('Kind')) { $d.Kind = 'Change' }
    if ('Change', 'OneWay', 'Advice' -notcontains $d.Kind) { throw "Check '$($d.Id)': Kind must be Change, OneWay or Advice." }
    if ($d.Kind -eq 'Change' -and (-not $d.Apply -or -not $d.Undo)) { throw "Check '$($d.Id)' is a Change, so it needs Apply and Undo." }
    if ($d.Kind -eq 'OneWay' -and -not $d.Apply) { throw "Check '$($d.Id)' is OneWay, so it needs Apply." }
    if (-not $d.ContainsKey('Tradeoff')) { $d.Tradeoff = '' }
    $script:CeChecks[$d.Id] = $d
}

function Get-CeChecks { return @($script:CeChecks.Values) }
function Get-CeCheck { param([string]$Id); return $script:CeChecks[$Id] }

function Get-CeCheckFiles {
    param([Parameter(Mandatory)][string]$Folder)
    return @(Get-ChildItem -LiteralPath $Folder -Filter '*.ps1' | Sort-Object Name |
            Where-Object { -not $_.Name.StartsWith('_') } | ForEach-Object { $_.FullName })
}

function New-CeResult {
    param(
        [Parameter(Mandatory)][ValidateSet('Problem', 'Recommended', 'Optional', 'Ok', 'NotApplicable', 'Advice')][string]$Status,
        [Parameter(Mandatory)][string]$Summary,
        [string[]]$Details = @(),
        [object[]]$Items = @()
    )
    return [pscustomobject]@{ Status = $Status; Summary = $Summary; Details = @($Details); Items = @($Items) }
}

function New-CeItem {
    # One choice inside a list fix (one device, one task, one app).
    param([Parameter(Mandatory)][string]$Key, [Parameter(Mandatory)][string]$Label, [string]$Detail = '', [bool]$Suggested = $true, $Data = $null)
    return [pscustomobject]@{ Key = $Key; Label = $Label; Detail = $Detail; Suggested = $Suggested; Data = $Data }
}

# ---------- Facts ----------

function Get-CeDebuggerCachePath { return (Join-Path (Get-CeDataDir) 'debugger-results.json') }

function Read-CeDebuggerCache {
    # Results of earlier "deep" runs, keyed by dump file path.
    $p = Get-CeDebuggerCachePath
    $out = @{}
    if (-not (Test-Path -LiteralPath $p)) { return $out }
    $raw = Get-Content -LiteralPath $p -Raw
    if (-not $raw -or -not $raw.Trim()) { return $out }
    foreach ($x in (ConvertFrom-Json $raw)) { $out[[string]$x.Dump] = $x }
    return $out
}

function Write-CeDebuggerCache {
    param([hashtable]$Cache)
    $dir = Get-CeDataDir
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Set-Content -LiteralPath (Get-CeDebuggerCachePath) -Value (ConvertTo-Json -InputObject @($Cache.Values) -Depth 5) -Encoding UTF8
}

function Get-CeFacts {
    # Reads everything once. Each part fails soft.
    param([int]$Days = 30)
    $f = [ordered]@{}
    $f.Days = $Days
    $f.Now = Get-CeNow
    $f.IsAdmin = $false
    try { $f.IsAdmin = [bool](Test-CeAdmin) } catch { }
    $f.Events = [pscustomobject]@{ Bugchecks = @(); KernelPower = @(); Whea = @(); Disk = @(); Display = @(); AppCrashes = @(); AppHangs = @() }
    try { $f.Events = Get-CeAllEvents -Days $Days } catch { }
    $f.Minidumps = @()
    try { $f.Minidumps = @(Get-CeMinidumps) } catch { }
    $f.BlueScreens = @(Get-CeBlueScreens -Events $f.Events -Minidumps $f.Minidumps | Where-Object { $_.Time -ge $f.Now.AddDays(-$Days) })
    $f.HardShutdowns = @(Get-CeHardShutdowns -Events $f.Events)
    $f.AppCrashes = @(Get-CeAppCrashes -Events $f.Events)
    $f.DisplayResets = @(Get-CeDisplayResets -Events $f.Events)
    $f.DiskProblems = @(Get-CeDiskProblems -Events $f.Events)
    $f.Whea = Get-CeWheaSummary -Events $f.Events
    $f.DiskHealth = @()
    try { $f.DiskHealth = @(Get-CeDiskHealth) } catch { }
    $f.CrashDump = [pscustomobject]@{ Exists = $false; Value = $null; Kind = $null }
    try { $f.CrashDump = Get-CeRegValue -Path $script:CeCrashControlKey -Name 'CrashDumpEnabled' } catch { }
    $f.VerifyDrivers = [pscustomobject]@{ Exists = $false; Value = $null; Kind = $null }
    $f.VerifyLevel = [pscustomobject]@{ Exists = $false; Value = $null; Kind = $null }
    try {
        $f.VerifyDrivers = Get-CeRegValue -Path $script:CeVerifierKey -Name 'VerifyDrivers'
        $f.VerifyLevel = Get-CeRegValue -Path $script:CeVerifierKey -Name 'VerifyDriverLevel'
    } catch { }
    $f.Debugger = $null
    try { $f.Debugger = Find-CeDebugger } catch { }
    $f.DebuggerResults = @{}
    try { $f.DebuggerResults = Read-CeDebuggerCache } catch { }
    return [pscustomobject]$f
}

function Get-CeCrashDriver {
    # The driver the debugger named for a blue screen, if a "deep" run saw its dump.
    param($Facts, $Crash)
    if (-not $Crash.Dump) { return $null }
    foreach ($k in $Facts.DebuggerResults.Keys) {
        if ([IO.Path]::GetFileName($k) -eq [IO.Path]::GetFileName([string]$Crash.Dump) -and $Facts.DebuggerResults[$k].Image) { return $Facts.DebuggerResults[$k] }
    }
    return $null
}

# ---------- Running checks ----------

function Invoke-CeChecks {
    param([Parameter(Mandatory)]$Facts, [string[]]$Only)
    $results = @()
    foreach ($c in Get-CeChecks) {
        if ($Only -and $Only -notcontains $c.Id) { continue }
        try {
            $r = & $c.Test $Facts
            if (-not $r) { $r = New-CeResult -Status NotApplicable -Summary 'No result.' }
        } catch {
            $r = [pscustomobject]@{ Status = 'Error'; Summary = "Check failed: $($_.Exception.Message)"; Details = @(); Items = @() }
        }
        $results += [pscustomobject]@{ Check = $c; Result = $r }
    }
    return @($results | Sort-Object { $script:CeStatusOrder[$_.Result.Status] }, { @{ Big = 0; Medium = 1; Small = 2 }[$_.Check.Impact] })
}

# ---------- Journal ----------

function Get-CeJournalPath { return (Join-Path (Get-CeDataDir) 'journal.json') }

function Read-CeJournal {
    $p = Get-CeJournalPath
    if (-not (Test-Path -LiteralPath $p)) { return @() }
    $raw = Get-Content -LiteralPath $p -Raw
    if (-not $raw -or -not $raw.Trim()) { return @() }
    # Windows PowerShell 5.1 returns a JSON array as one object; foreach unrolls it.
    $parsed = ConvertFrom-Json $raw
    foreach ($x in $parsed) { $x }
}

function Write-CeJournal {
    param([object[]]$Entries)
    $dir = Get-CeDataDir
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $json = ConvertTo-Json -InputObject @($Entries) -Depth 8
    Set-Content -LiteralPath (Get-CeJournalPath) -Value $json -Encoding UTF8
}

function Add-CeJournalEntry {
    param([Parameter(Mandatory)][string]$CheckId, [Parameter(Mandatory)][string]$Label, $UndoData)
    $entries = @(Read-CeJournal)
    $entry = [pscustomobject]@{
        Id = [guid]::NewGuid().ToString('N').Substring(0, 8)
        Time = (Get-CeNow).ToString('s')
        CheckId = $CheckId
        Label = $Label
        UndoData = $UndoData
        Undone = $false
    }
    Write-CeJournal -Entries ($entries + $entry)
    return $entry
}

function ConvertFrom-CeJournalTime {
    # Times are stored as local time in the sortable 'yyyy-MM-ddTHH:mm:ss' form.
    # PowerShell 7 turns them back into dates when it reads the JSON; 5.1 keeps text.
    param([Parameter(Mandatory)]$Text)
    if ($Text -is [datetime]) { return $Text }
    return [datetime]::ParseExact([string]$Text, 's', [Globalization.CultureInfo]::InvariantCulture)
}

# ---------- Apply and undo ----------

function Invoke-CeApply {
    # Applies one check with the chosen items. Returns the journal entry, or $null.
    param([Parameter(Mandatory)]$Check, [Parameter(Mandatory)]$Facts, [object[]]$Selected = @())
    if ($Check.Kind -eq 'Advice') { return $null }
    $undo = & $Check.Apply $Facts @($Selected)
    if ($Check.Kind -eq 'OneWay') { return [pscustomobject]@{ CheckId = $Check.Id; OneWay = $true; Result = $undo } }
    if ($null -eq $undo) { return $null }
    return Add-CeJournalEntry -CheckId $Check.Id -Label $Check.Name -UndoData $undo
}

function Invoke-CeUndoEntry {
    param([Parameter(Mandatory)]$Entry)
    $check = Get-CeCheck -Id $Entry.CheckId
    if (-not $check) { throw "This version does not know the fix '$($Entry.CheckId)', so it cannot undo it." }
    & $check.Undo $Entry.UndoData
    $entries = @(Read-CeJournal)
    foreach ($e in $entries) { if ($e.Id -eq $Entry.Id) { $e.Undone = $true } }
    Write-CeJournal -Entries $entries
}

function Get-CeOpenJournalEntries {
    return @(Read-CeJournal | Where-Object { -not $_.Undone } | Sort-Object Time -Descending)
}

