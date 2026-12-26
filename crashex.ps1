<#
.SYNOPSIS
  crash-explainer: explains why a Windows PC crashes (blue screens, sudden
  shutdowns, app crashes, graphics resets, drive and hardware errors) in plain
  words, and what to do about it.

.EXAMPLE
  .\crashex.ps1            # menu
  .\crashex.ps1 scan       # explain the crashes of the last 30 days (changes nothing)
  .\crashex.ps1 scan -Days 90
  .\crashex.ps1 deep       # name the exact driver from crash dumps (needs Microsoft's debugger)
  .\crashex.ps1 report     # save a Markdown report to paste into a forum post
  .\crashex.ps1 fix        # choose fixes (Driver Verifier off, crash dumps on, repair Windows files)
  .\crashex.ps1 undo       # put settings back
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)][ValidateSet('menu', 'scan', 'deep', 'report', 'fix', 'undo', 'help')][string]$Command = 'menu',
    [string[]]$Only,
    [int]$Days = 30,
    [switch]$Yes,
    [switch]$IncludeOptional,
    [switch]$IncludeOneWay,
    [switch]$All,
    [switch]$NoElevate,
    [switch]$PauseAtEnd,
    [string]$DataDir
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'src\Platform.ps1')
. (Join-Path $PSScriptRoot 'src\Knowledge.ps1')
. (Join-Path $PSScriptRoot 'src\Analysis.ps1')
. (Join-Path $PSScriptRoot 'src\Core.ps1')
. (Join-Path $PSScriptRoot 'src\Ui.ps1')
foreach ($checkFile in Get-CeCheckFiles (Join-Path $PSScriptRoot 'checks')) { . $checkFile }
if ($DataDir) { $script:CeDataDir = $DataDir }

if ($Command -eq 'help') { Get-Help $PSCommandPath -Detailed; return }

# Drive health, Driver Verifier and repairs need administrator rights.
if (-not $NoElevate -and -not (Test-CeAdmin)) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath), $Command, '-PauseAtEnd', '-Days', $Days)
    foreach ($p in 'Yes', 'IncludeOptional', 'IncludeOneWay', 'All') { if ((Get-Variable $p -ValueOnly)) { $argList += "-$p" } }
    if ($Only) { $argList += '-Only'; $argList += ($Only -join ',') }
    if ($DataDir) { $argList += '-DataDir'; $argList += ('"{0}"' -f $DataDir) }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList | Out-Null
        Write-Host 'Continuing in the administrator window.'
        return
    } catch {
        Write-Host 'Administrator rights were not given; running with limited checks.' -ForegroundColor Yellow
    }
}

$logDir = Join-Path (Get-CeDataDir) 'logs'
if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
try { Start-Transcript -Path (Join-Path $logDir ((Get-Date).ToString('yyyyMMdd-HHmmss') + "-$Command.log")) | Out-Null } catch { }

try {
    function Get-FactsOnce {
        if (-not $script:factsCache) { Write-Host 'Reading the event logs and crash dumps...' -ForegroundColor DarkGray; $script:factsCache = Get-CeFacts -Days $Days }
        return $script:factsCache
    }
    function Show-Scan { $f = Get-FactsOnce; Show-CeFacts $f; [void](Show-CeScan -Results (Invoke-CeChecks -Facts $f -Only $Only)) }
    switch ($Command) {
        'scan' { Show-Scan; Write-CeLine ''; Write-CeLine 'Nothing was changed. "report" saves this as a file; "fix" offers the changes.' Cyan }
        'deep' { [void](Invoke-CeDeep -Facts (Get-FactsOnce)); $script:factsCache = $null; Show-Scan }
        'report' { [void](Export-CeReport -Facts (Get-FactsOnce)) }
        'fix' { [void](Invoke-CeFixCommand -Facts (Get-FactsOnce) -Yes:$Yes -IncludeOptional:$IncludeOptional -IncludeOneWay:$IncludeOneWay -Only $Only) }
        'undo' { [void](Invoke-CeUndoCommand -All:$All -Yes:$Yes) }
        'menu' {
            while ($true) {
                Write-CeLine ''
                Write-CeLine 'crash-explainer' Cyan
                Write-CeLine '  1. Explain: why this PC crashes (changes nothing)'
                Write-CeLine '  2. Deep: name the exact driver from crash dumps'
                Write-CeLine '  3. Report: save a file to share on a forum'
                Write-CeLine '  4. Fix: choose what to change'
                Write-CeLine '  5. Undo: put settings back'
                Write-CeLine '  Q. Quit'
                $c = Read-Host 'Choose'
                switch -Regex ($c) {
                    '^\s*1' { Show-Scan }
                    '^\s*2' { [void](Invoke-CeDeep -Facts (Get-FactsOnce)); $script:factsCache = $null; Show-Scan }
                    '^\s*3' { [void](Export-CeReport -Facts (Get-FactsOnce)) }
                    '^\s*4' { [void](Invoke-CeFixCommand -Facts (Get-FactsOnce)); $script:factsCache = $null }
                    '^\s*5' { [void](Invoke-CeUndoCommand); $script:factsCache = $null }
                    '^\s*[qQ]' { return }
                }
            }
        }
    }
} finally {
    try { Stop-Transcript | Out-Null } catch { }
    if ($PauseAtEnd) { Read-Host 'Press Enter to close' | Out-Null }
}
