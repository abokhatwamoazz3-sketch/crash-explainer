# Platform.ps1
# Every call that touches the real machine goes through a function in this file.
# Tests replace these functions with fakes (tests/FakePlatform.ps1).
# Keep this file ASCII only: Windows PowerShell 5.1 reads scripts as ANSI.

function Test-CeAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-CeNow { return (Get-Date) }

# ---------- Event log ----------

function Get-CeEventData {
    # Named event data as a hashtable, plus the positional values.
    param([Parameter(Mandatory)]$Event)
    $named = @{}
    try {
        $x = [xml]$Event.ToXml()
        foreach ($d in $x.Event.EventData.Data) { if ($d.Name) { $named[[string]$d.Name] = [string]$d.'#text' } }
    } catch { }
    $values = @()
    try { $values = @($Event.Properties | ForEach-Object { [string]$_.Value }) } catch { }
    return [pscustomobject]@{ Named = $named; Values = $values }
}

function Get-CeEvents {
    # Returns plain objects: Time, Log, Provider, Id, Level, Named, Values, Message.
    param([Parameter(Mandatory)][string]$Log, [Parameter(Mandatory)][string[]]$Providers, [int[]]$Ids, [int]$Days = 30, [int[]]$Levels)
    $out = @()
    foreach ($p in $Providers) {
        $filter = @{ LogName = $Log; ProviderName = $p; StartTime = (Get-Date).AddDays(-$Days) }
        if ($Ids) { $filter.Id = $Ids }
        if ($Levels) { $filter.Level = $Levels }
        foreach ($e in @(Get-WinEvent -FilterHashtable $filter -ErrorAction SilentlyContinue)) {
            $d = Get-CeEventData -Event $e
            $msg = ''
            try { $msg = [string]$e.Message } catch { }
            $out += [pscustomobject]@{
                Time = $e.TimeCreated; Log = $Log; Provider = [string]$e.ProviderName; Id = [int]$e.Id; Level = [int]$e.Level
                Named = $d.Named; Values = $d.Values; Message = $msg
            }
        }
    }
    return $out
}

function Get-CeAllEvents {
    # Everything the checks read, in one pass.
    param([int]$Days = 30)
    $r = [ordered]@{}
    $r.Bugchecks = @(Get-CeEvents -Log 'System' -Providers @('Microsoft-Windows-WER-SystemErrorReporting') -Ids @(1001) -Days $Days)
    $r.KernelPower = @(Get-CeEvents -Log 'System' -Providers @('Microsoft-Windows-Kernel-Power') -Ids @(41) -Days $Days)
    $r.Whea = @(Get-CeEvents -Log 'System' -Providers @('Microsoft-Windows-WHEA-Logger') -Days $Days -Levels @(1, 2, 3))
    $r.Disk = @(Get-CeEvents -Log 'System' -Providers @('disk', 'Ntfs', 'storahci', 'stornvme', 'iaStorA', 'iaStorAC', 'iaStorAVC', 'volmgr', 'Microsoft-Windows-Ntfs') -Days $Days -Levels @(1, 2, 3))
    $r.Display = @(Get-CeEvents -Log 'System' -Providers @('Display', 'nvlddmkm', 'amdkmdag', 'amdkmdap', 'igfx', 'igfxn') -Days $Days -Levels @(1, 2, 3))
    $r.AppCrashes = @(Get-CeEvents -Log 'Application' -Providers @('Application Error') -Ids @(1000) -Days $Days)
    $r.AppHangs = @(Get-CeEvents -Log 'Application' -Providers @('Application Hang') -Ids @(1002) -Days $Days)
    return [pscustomobject]$r
}

# ---------- Dump files ----------

function Get-CeMinidumps {
    # Newest first. Reads only the first 0x60 bytes of each file (the header).
    $dir = Join-Path $env:SystemRoot 'Minidump'
    $out = @()
    if (-not (Test-Path -LiteralPath $dir)) { return $out }
    foreach ($f in @(Get-ChildItem -LiteralPath $dir -Filter '*.dmp' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)) {
        $bytes = $null
        try {
            $fs = [IO.File]::Open($f.FullName, 'Open', 'Read', 'ReadWrite')
            try { $bytes = New-Object byte[] 96; [void]$fs.Read($bytes, 0, 96) } finally { $fs.Close() }
        } catch { $bytes = $null }
        $out += [pscustomobject]@{ Path = $f.FullName; Name = $f.Name; Time = $f.LastWriteTime; Size = $f.Length; Header = $bytes }
    }
    return $out
}

# ---------- Registry ----------

function Get-CeRegValue {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    $result = [pscustomobject]@{ Exists = $false; Value = $null; Kind = $null }
    if (-not (Test-Path -LiteralPath $Path)) { return $result }
    $key = Get-Item -LiteralPath $Path
    if ($key.GetValueNames() -notcontains $Name) { return $result }
    $result.Exists = $true
    $result.Kind = $key.GetValueKind($Name).ToString()
    $result.Value = $key.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
    return $result
}

function Set-CeRegValue {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)]$Value, [Parameter(Mandatory)][ValidateSet('String', 'ExpandString', 'DWord', 'MultiString')][string]$Kind)
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Kind -Force | Out-Null
}

function Remove-CeRegValue {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    if (Test-Path -LiteralPath $Path) { Remove-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction SilentlyContinue }
}

# ---------- Disks ----------

function Get-CeDiskHealth {
    $out = @()
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        $rel = $null
        try { $rel = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch { }
        $out += [pscustomobject]@{
            Name = [string]$d.FriendlyName; Media = [string]$d.MediaType; Health = [string]$d.HealthStatus
            Wear = $(if ($rel) { $rel.Wear } else { $null })
            ReadErrors = $(if ($rel) { $rel.ReadErrorsUncorrected } else { $null })
            Temperature = $(if ($rel) { $rel.Temperature } else { $null })
        }
    }
    return $out
}

# ---------- Tools ----------

function Invoke-CeVerifierReset {
    # The exit code is not reliable (it signals "restart needed"); the caller
    # checks the registry afterwards instead.
    [void](& verifier.exe /reset 2>&1)
}

function Find-CeDebugger {
    # cdb.exe from "Debugging Tools for Windows" (part of the Windows SDK).
    $candidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Debuggers\x64\cdb.exe'),
        (Join-Path $env:ProgramFiles 'Windows Kits\10\Debuggers\x64\cdb.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Debuggers\arm64\cdb.exe')
    )
    foreach ($c in $candidates) { if ($c -and (Test-Path -LiteralPath $c)) { return $c } }
    $cmd = Get-Command cdb.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Invoke-CeDebugger {
    # Runs "!analyze -v" on a dump and returns the output lines. Downloads
    # symbols from Microsoft's public symbol server, so it needs internet.
    param([Parameter(Mandatory)][string]$Debugger, [Parameter(Mandatory)][string]$Dump, [int]$TimeoutSeconds = 300)
    $cache = Join-Path (Get-CeDataDir) 'symbols'
    if (-not (Test-Path -LiteralPath $cache)) { New-Item -ItemType Directory -Path $cache -Force | Out-Null }
    $outFile = Join-Path (Get-CeDataDir) 'debugger-output.txt'
    $sym = "srv*$cache*https://msdl.microsoft.com/download/symbols"
    $p = Start-Process -FilePath $Debugger -ArgumentList @('-z', ('"{0}"' -f $Dump), '-y', ('"{0}"' -f $sym), '-c', '"!analyze -v; q"') -NoNewWindow -PassThru -RedirectStandardOutput $outFile
    if (-not $p.WaitForExit($TimeoutSeconds * 1000)) { try { $p.Kill() } catch { }; throw 'The debugger took too long.' }
    return @(Get-Content -LiteralPath $outFile)
}

function Invoke-CeSystemRepair {
    # Windows' own repair tools. They fix damaged system files; nothing to undo.
    Write-Host 'Running DISM /RestoreHealth (can take 10-20 minutes)...' -ForegroundColor DarkGray
    & dism.exe /Online /Cleanup-Image /RestoreHealth
    $dism = $LASTEXITCODE
    Write-Host 'Running sfc /scannow...' -ForegroundColor DarkGray
    & sfc.exe /scannow
    $sfc = $LASTEXITCODE
    return [pscustomobject]@{ Dism = $dism; Sfc = $sfc }
}

# ---------- Files ----------

function Get-CeDataDir {
    if ($script:CeDataDir) { return $script:CeDataDir }
    $base = $env:LOCALAPPDATA
    if (-not $base) { $base = [IO.Path]::GetTempPath() }
    return (Join-Path $base 'CrashExplainer')
}
