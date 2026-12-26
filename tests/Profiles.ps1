# Profiles.ps1
# Made-up PCs for the tests. No real people, PCs or serial numbers.

function New-CeEvent {
    param([string]$When, [string]$Provider, [int]$Id, [hashtable]$Named = @{}, [string[]]$Values = @(), [string]$Message = '', [int]$Level = 2)
    return [pscustomobject]@{ Time = [datetime]$When; Log = 'System'; Provider = $Provider; Id = $Id; Level = $Level; Named = $Named; Values = $Values; Message = $Message }
}

function New-CeBugcheckEvent {
    param([string]$When, [string]$Code, [string]$Dump = 'C:\Windows\Minidump\122026-0001-01.dmp')
    $text = '{0} (0x0000000000000000, 0xffffa0012345f000, 0x0000000000000000, 0x0000000000000000)' -f $Code
    return New-CeEvent -When $When -Provider 'Microsoft-Windows-WER-SystemErrorReporting' -Id 1001 -Values @($text, $Dump, '00000000-0000-0000-0000-000000000000')
}

function New-CeAppCrash {
    param([string]$When, [string]$App, [string]$Module, [string]$Exception = 'c0000005')
    return New-CeEvent -When $When -Provider 'Application Error' -Id 1000 -Values @($App, '1.0.0.0', '00000000', $Module, '1.0.0.0', '00000000', $Exception, '0000000000001234', '0x1a2b', '01db0000', ('C:\Program Files\Example\' + $App), ('C:\Windows\System32\' + $Module), '00000000-0000-0000-0000-000000000000', '', '')
}

function New-CeDumpHeader {
    # A 96-byte kernel dump header (PAGEDU64) with the given stop code.
    param([int64]$Code)
    $b = New-Object byte[] 96
    $sig = [Text.Encoding]::ASCII.GetBytes('PAGEDU64')
    [Array]::Copy($sig, 0, $b, 0, 8)
    [Array]::Copy([BitConverter]::GetBytes([uint32]$Code), 0, $b, 0x38, 4)
    [Array]::Copy([BitConverter]::GetBytes([uint64]3), 0, $b, 0x40, 8)
    [Array]::Copy([BitConverter]::GetBytes([uint64]18446744073709551615), 0, $b, 0x48, 8)
    return , $b
}

function Get-CeProfile {
    param([Parameter(Mandatory)][string]$Name)
    switch ($Name) {
        'healthy' {
            return @{
                Reg = @{ ($script:CeCrashControlKey + '|CrashDumpEnabled') = @{ Value = 7; Kind = 'DWord' } }
                DiskHealth = @([pscustomobject]@{ Name = 'Example NVMe SSD 1TB'; Media = 'SSD'; Health = 'Healthy'; Wear = 3; ReadErrors = 0; Temperature = 38 })
            }
        }
        'gamer-gpu' {
            # A gaming PC whose NVIDIA driver crashes games, the browser and Windows.
            return @{
                Events = [pscustomobject]@{
                    Bugchecks = @(
                        (New-CeBugcheckEvent '2026-12-18T21:14:00' '0x00000116' 'C:\Windows\Minidump\121826-0001-01.dmp'),
                        (New-CeBugcheckEvent '2026-12-12T22:40:00' '0x00000116' 'C:\Windows\Minidump\121226-0002-01.dmp'),
                        (New-CeBugcheckEvent '2026-12-02T19:05:00' '0x1000007e' '')
                    )
                    KernelPower = @(
                        (New-CeEvent '2026-12-18T21:13:30' 'Microsoft-Windows-Kernel-Power' 41 @{ BugcheckCode = '278'; PowerButtonTimestamp = '0'; SleepInProgress = '0' } -Level 1),
                        (New-CeEvent '2026-12-10T23:59:00' 'Microsoft-Windows-Kernel-Power' 41 @{ BugcheckCode = '0'; PowerButtonTimestamp = '133000000000000000'; SleepInProgress = '0' } -Level 1),
                        (New-CeEvent '2026-12-08T20:00:00' 'Microsoft-Windows-Kernel-Power' 41 @{ BugcheckCode = '0'; PowerButtonTimestamp = '0'; SleepInProgress = '0' } -Level 1)
                    )
                    Whea = @((New-CeEvent '2026-12-15T20:00:00' 'Microsoft-Windows-WHEA-Logger' 17 -Level 3))
                    Disk = @()
                    Display = @(
                        (New-CeEvent '2026-12-17T20:00:00' 'Display' 4101 -Values @('nvlddmkm', '') -Level 3),
                        (New-CeEvent '2026-12-16T20:00:00' 'Display' 4101 -Values @('nvlddmkm', '') -Level 3),
                        (New-CeEvent '2026-12-14T20:00:00' 'Display' 4101 -Values @('nvlddmkm', '') -Level 3)
                    )
                    AppCrashes = @(
                        (New-CeAppCrash '2026-12-17T20:01:00' 'ExampleGame.exe' 'nvwgf2umx.dll'),
                        (New-CeAppCrash '2026-12-16T20:01:00' 'ExampleGame.exe' 'nvwgf2umx.dll'),
                        (New-CeAppCrash '2026-12-15T10:00:00' 'chrome.exe' 'nvwgf2umx.dll'),
                        (New-CeAppCrash '2026-12-13T10:00:00' 'Discord.exe' 'nvwgf2umx.dll'),
                        (New-CeAppCrash '2026-12-11T10:00:00' 'notepad++.exe' 'ntdll.dll')
                    )
                    AppHangs = @()
                }
                Minidumps = @(
                    [pscustomobject]@{ Path = 'C:\Windows\Minidump\121826-0001-01.dmp'; Name = '121826-0001-01.dmp'; Time = [datetime]'2026-12-18T21:13:50'; Size = 900000; Header = (New-CeDumpHeader 0x116) },
                    [pscustomobject]@{ Path = 'C:\Windows\Minidump\121226-0002-01.dmp'; Name = '121226-0002-01.dmp'; Time = [datetime]'2026-12-12T22:39:40'; Size = 900000; Header = (New-CeDumpHeader 0x116) },
                    [pscustomobject]@{ Path = 'C:\Windows\Minidump\110126-0003-01.dmp'; Name = '110126-0003-01.dmp'; Time = [datetime]'2026-11-01T10:00:00'; Size = 900000; Header = (New-CeDumpHeader 0x9F) }
                )
                Reg = @{ ($script:CeCrashControlKey + '|CrashDumpEnabled') = @{ Value = 7; Kind = 'DWord' } }
                DiskHealth = @([pscustomobject]@{ Name = 'Example NVMe SSD 1TB'; Media = 'SSD'; Health = 'Healthy'; Wear = 5; ReadErrors = 0; Temperature = 40 })
                Debugger = 'C:\Program Files (x86)\Windows Kits\10\Debuggers\x64\cdb.exe'
                DebuggerOutput = @{
                    'C:\Windows\Minidump\121826-0001-01.dmp' = @('*** analysis ***', 'BUGCHECK_CODE:  116', 'PROCESS_NAME:  System', 'MODULE_NAME: nvlddmkm', 'IMAGE_NAME:  nvlddmkm.sys', 'FAILURE_BUCKET_ID:  0x116_IMAGE_nvlddmkm.sys')
                    'C:\Windows\Minidump\121226-0002-01.dmp' = @('MODULE_NAME: nvlddmkm', 'IMAGE_NAME:  nvlddmkm.sys')
                }
            }
        }
        'dying-drive' {
            # An office laptop with a failing SSD, Driver Verifier left on, and crash dumps off.
            return @{
                Events = [pscustomobject]@{
                    Bugchecks = @(
                        (New-CeBugcheckEvent '2026-12-19T09:00:00' '0x0000007a' ''),
                        (New-CeBugcheckEvent '2026-12-15T09:00:00' '0x000000ef' ''),
                        (New-CeBugcheckEvent '2026-12-11T09:00:00' '0x000000c4' '')
                    )
                    KernelPower = @()
                    Whea = @()
                    Disk = @(
                        (New-CeEvent '2026-12-19T08:59:00' 'disk' 7),
                        (New-CeEvent '2026-12-19T08:58:00' 'disk' 7),
                        (New-CeEvent '2026-12-18T08:00:00' 'stornvme' 129 -Level 3),
                        (New-CeEvent '2026-12-18T08:01:00' 'disk' 153 -Level 3)
                    )
                    Display = @()
                    AppCrashes = @(
                        (New-CeAppCrash '2026-12-18T10:00:00' 'explorer.exe' 'ntdll.dll'),
                        (New-CeAppCrash '2026-12-17T10:00:00' 'explorer.exe' 'windows.storage.dll'),
                        (New-CeAppCrash '2026-12-16T10:00:00' 'SearchHost.exe' 'ntdll.dll')
                    )
                    AppHangs = @()
                }
                Reg = @{
                    ($script:CeCrashControlKey + '|CrashDumpEnabled') = @{ Value = 0; Kind = 'DWord' }
                    ($script:CeVerifierKey + '|VerifyDrivers') = @{ Value = 'exampledrv.sys'; Kind = 'String' }
                    ($script:CeVerifierKey + '|VerifyDriverLevel') = @{ Value = 0x209BB; Kind = 'DWord' }
                }
                DiskHealth = @([pscustomobject]@{ Name = 'Example SATA SSD 256GB'; Media = 'SSD'; Health = 'Warning'; Wear = 91; ReadErrors = 12; Temperature = 45 })
            }
        }
    }
    throw "Unknown profile $Name"
}
