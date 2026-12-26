# FakePlatform.ps1
# In-memory stand-ins for every function in src\Platform.ps1.

function Reset-CeFake {
    param([Parameter(Mandatory)][hashtable]$Profile)
    $script:Fake = @{
        Admin = $true
        Events = [pscustomobject]@{ Bugchecks = @(); KernelPower = @(); Whea = @(); Disk = @(); Display = @(); AppCrashes = @(); AppHangs = @() }
        Minidumps = @()
        Reg = @{}
        DiskHealth = @()
        Debugger = $null
        DebuggerOutput = @{}
        Calls = New-Object System.Collections.ArrayList
    }
    foreach ($k in $Profile.Keys) { $script:Fake[$k] = $Profile[$k] }
    $script:Fake.Reg = @{} + $script:Fake.Reg
}

function Get-CeFakeState {
    return (($script:Fake.Reg.GetEnumerator() | Sort-Object Name | ForEach-Object { '{0}={1}' -f $_.Name, $_.Value.Value }) -join ';')
}

function Test-CeAdmin { return [bool]$script:Fake.Admin }
$script:FakeNow = [datetime]'2026-12-20T12:00:00'
function Get-CeNow { return $script:FakeNow }
function Get-CeAllEvents { param([int]$Days = 30); return $script:Fake.Events }
function Get-CeMinidumps { return @($script:Fake.Minidumps) }
function Get-CeDiskHealth { return @($script:Fake.DiskHealth) }
function Find-CeDebugger { return $script:Fake.Debugger }
function Invoke-CeDebugger {
    param([string]$Debugger, [string]$Dump, [int]$TimeoutSeconds = 300)
    [void]$script:Fake.Calls.Add("debug $Dump")
    return @($script:Fake.DebuggerOutput[$Dump])
}
function Invoke-CeVerifierReset { [void]$script:Fake.Calls.Add('verifier /reset') }
function Invoke-CeSystemRepair { [void]$script:Fake.Calls.Add('dism+sfc'); return [pscustomobject]@{ Dism = 0; Sfc = 0 } }

function Get-CeRegValue {
    param([string]$Path, [string]$Name)
    $k = $Path + '|' + $Name
    if ($script:Fake.Reg.ContainsKey($k)) { $v = $script:Fake.Reg[$k]; return [pscustomobject]@{ Exists = $true; Value = $v.Value; Kind = $v.Kind } }
    return [pscustomobject]@{ Exists = $false; Value = $null; Kind = $null }
}
function Set-CeRegValue { param([string]$Path, [string]$Name, $Value, [string]$Kind); $script:Fake.Reg[$Path + '|' + $Name] = @{ Value = $Value; Kind = $Kind } }
function Remove-CeRegValue { param([string]$Path, [string]$Name); $script:Fake.Reg.Remove($Path + '|' + $Name) }
