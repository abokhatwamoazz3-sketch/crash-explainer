# Knowledge.ps1
# What blue screen codes and crashing files usually mean, in plain words.
# Sources: Microsoft's "Bug check code reference" (learn.microsoft.com) for the
# meaning of each code; the "usual cause" lines summarize Microsoft's
# resolution notes for that code. Edit freely: this file is the heart of the tool.

# Category drives the advice: Driver, Graphics, Memory, Storage, Hardware, Power, System, Network, Security, Verifier
$script:CeBugchecks = @{
    0x0A  = @{ Name = 'IRQL_NOT_LESS_OR_EQUAL'; Category = 'Driver'; Plain = 'A driver touched memory it was not allowed to. Usually a faulty or outdated driver, sometimes bad memory (RAM).' }
    0x19  = @{ Name = 'BAD_POOL_HEADER'; Category = 'Driver'; Plain = 'Windows found its memory bookkeeping damaged. Usually a driver bug, sometimes bad RAM.' }
    0x1A  = @{ Name = 'MEMORY_MANAGEMENT'; Category = 'Memory'; Plain = 'Windows found memory in a state that should be impossible. Most often a failing RAM stick or unstable memory overclock (XMP/EXPO).' }
    0x1E  = @{ Name = 'KMODE_EXCEPTION_NOT_HANDLED'; Category = 'Driver'; Plain = 'A driver crashed and nothing caught the error.' }
    0x24  = @{ Name = 'NTFS_FILE_SYSTEM'; Category = 'Storage'; Plain = 'The file system on a drive hit an error. Often a failing drive, a loose cable, or damaged files on the disk.' }
    0x3B  = @{ Name = 'SYSTEM_SERVICE_EXCEPTION'; Category = 'Driver'; Plain = 'A driver crashed while handling a request from an app. Graphics drivers and anti-cheat or antivirus drivers are common causes.' }
    0x4E  = @{ Name = 'PFN_LIST_CORRUPT'; Category = 'Memory'; Plain = 'The list Windows uses to track memory pages got damaged. Usually bad RAM or a driver.' }
    0x50  = @{ Name = 'PAGE_FAULT_IN_NONPAGED_AREA'; Category = 'Driver'; Plain = 'Something read memory that does not exist. A driver, antivirus software, bad RAM or a damaged disk can do this.' }
    0x7A  = @{ Name = 'KERNEL_DATA_INPAGE_ERROR'; Category = 'Storage'; Plain = 'Windows could not read data it needed back from the drive. Usually a failing drive, a loose cable or a dying SSD.' }
    0x77  = @{ Name = 'KERNEL_STACK_INPAGE_ERROR'; Category = 'Storage'; Plain = 'Windows could not read data back from the page file on the drive. Usually the drive or its cable.' }
    0x7E  = @{ Name = 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED'; Category = 'Driver'; Plain = 'A driver crashed inside a Windows background task.' }
    0x7F  = @{ Name = 'UNEXPECTED_KERNEL_MODE_TRAP'; Category = 'Hardware'; Plain = 'The processor reported an error it could not recover from. Usually hardware: overclocking, overheating, RAM.' }
    0x8E  = @{ Name = 'KERNEL_MODE_EXCEPTION_NOT_HANDLED'; Category = 'Driver'; Plain = 'A driver crashed and nothing caught the error. Bad RAM can also cause this.' }
    0x9F  = @{ Name = 'DRIVER_POWER_STATE_FAILURE'; Category = 'Power'; Plain = 'A driver did not respond while the PC was going to sleep, waking up or shutting down. USB, Wi-Fi, Bluetooth and graphics drivers are the usual ones.' }
    0xA0  = @{ Name = 'INTERNAL_POWER_ERROR'; Category = 'Power'; Plain = 'Windows hit an error while handling sleep or hibernation, often a driver or a full or damaged hibernation file.' }
    0xBE  = @{ Name = 'ATTEMPTED_WRITE_TO_READONLY_MEMORY'; Category = 'Driver'; Plain = 'A driver tried to change memory that is read-only.' }
    0xC2  = @{ Name = 'BAD_POOL_CALLER'; Category = 'Driver'; Plain = 'A driver asked Windows for memory in a wrong way.' }
    0xC4  = @{ Name = 'DRIVER_VERIFIER_DETECTED_VIOLATION'; Category = 'Verifier'; Plain = 'Driver Verifier is turned on and caught a driver breaking the rules. Driver Verifier is a test tool that causes blue screens on purpose.' }
    0xC5  = @{ Name = 'DRIVER_CORRUPTED_EXPOOL'; Category = 'Driver'; Plain = 'A driver damaged memory it did not own.' }
    0xD1  = @{ Name = 'DRIVER_IRQL_NOT_LESS_OR_EQUAL'; Category = 'Driver'; Plain = 'A driver touched memory it was not allowed to. Network, Wi-Fi and USB drivers are the most common causes.' }
    0xEA  = @{ Name = 'THREAD_STUCK_IN_DEVICE_DRIVER'; Category = 'Graphics'; Plain = 'The graphics driver got stuck waiting for the graphics card.' }
    0xEF  = @{ Name = 'CRITICAL_PROCESS_DIED'; Category = 'System'; Plain = 'A part of Windows that must always run stopped. Damaged system files, a failing drive or a bad update are the usual causes.' }
    0xF4  = @{ Name = 'CRITICAL_OBJECT_TERMINATION'; Category = 'System'; Plain = 'A part of Windows that must always run stopped, often because the drive it lives on could not be read.' }
    0xFC  = @{ Name = 'ATTEMPTED_EXECUTE_OF_NOEXECUTE_MEMORY'; Category = 'Driver'; Plain = 'A driver tried to run code from memory that holds data. A driver bug, or sometimes malware.' }
    0x101 = @{ Name = 'CLOCK_WATCHDOG_TIMEOUT'; Category = 'Hardware'; Plain = 'One processor core stopped responding. Usually an unstable overclock or undervolt, overheating, or a BIOS that needs updating.' }
    0x109 = @{ Name = 'CRITICAL_STRUCTURE_CORRUPTION'; Category = 'Driver'; Plain = 'Windows found its core code changed. Old anti-cheat, virtualization or "tuning" drivers, or bad RAM.' }
    0x116 = @{ Name = 'VIDEO_TDR_FAILURE'; Category = 'Graphics'; Plain = 'The graphics card stopped responding and Windows could not restart its driver. A graphics driver problem, an overclocked or overheating graphics card, or a weak power supply.' }
    0x117 = @{ Name = 'VIDEO_TDR_TIMEOUT_DETECTED'; Category = 'Graphics'; Plain = 'The graphics card stopped responding for a moment; Windows restarted its driver.' }
    0x119 = @{ Name = 'VIDEO_SCHEDULER_INTERNAL_ERROR'; Category = 'Graphics'; Plain = 'The part of Windows that schedules graphics work hit an error. Usually the graphics driver.' }
    0x124 = @{ Name = 'WHEA_UNCORRECTABLE_ERROR'; Category = 'Hardware'; Plain = 'The hardware itself reported an error it could not fix. Processor, RAM, overclocking, overheating or the power supply.' }
    0x133 = @{ Name = 'DPC_WATCHDOG_VIOLATION'; Category = 'Driver'; Plain = 'A driver took far too long. Storage drivers and SSD firmware are common causes, then graphics and network drivers.' }
    0x139 = @{ Name = 'KERNEL_SECURITY_CHECK_FAILURE'; Category = 'Driver'; Plain = 'Windows caught a driver damaging its data. A driver, or sometimes bad RAM.' }
    0x13A = @{ Name = 'KERNEL_MODE_HEAP_CORRUPTION'; Category = 'Driver'; Plain = 'A driver damaged memory. Graphics drivers often show up here.' }
    0x154 = @{ Name = 'UNEXPECTED_STORE_EXCEPTION'; Category = 'Storage'; Plain = 'Windows could not read memory it had compressed and stored. Usually the drive (often an SSD) or antivirus software.' }
    0x15F = @{ Name = 'CONNECTED_STANDBY_WATCHDOG_TIMEOUT_LIVEDUMP'; Category = 'Power'; Plain = 'A device did not respond during Modern Standby sleep.' }
    0x1E0 = @{ Name = 'INVALID_IO_BOOST_STATE'; Category = 'Driver'; Plain = 'A driver left Windows in a bad state.' }
    0x1D5 = @{ Name = 'DRIVER_PNP_WATCHDOG'; Category = 'Driver'; Plain = 'A driver took too long while a device was being added or removed.' }
    0x20001 = @{ Name = 'HYPERVISOR_ERROR'; Category = 'Hardware'; Plain = 'The virtualization layer (Hyper-V, WSL, Memory Integrity) hit an error. Often a BIOS setting or an unstable overclock.' }
    0xC000021A = @{ Name = 'WINLOGON_FATAL_ERROR'; Category = 'System'; Plain = 'The part of Windows that handles sign-in stopped. Usually damaged system files or a bad update.' }
}

$script:CeCategoryAdvice = @{
    Driver   = @('Update the driver named here from the PC maker or the hardware maker, not from a "driver updater" app.', 'If it started after a new driver or app, roll that back (Device Manager > the device > Driver > Roll Back Driver).', 'If no driver is named and it keeps happening, test the RAM (see Memory).')
    Graphics = @('Download the newest graphics driver from NVIDIA, AMD or Intel and choose "clean install".', 'Undo any graphics card overclock, and check that the card is not overheating.', 'If it happens in games under load, the power supply may be too weak.')
    Memory   = @('Test the RAM: press Windows+R, type mdsched, choose "Restart now and check for problems".', 'If you turned on XMP/EXPO or overclocked memory in the BIOS, turn it off and see if the crashes stop.', 'With two sticks, try one at a time to find a bad one.')
    Storage  = @('Back up your files now. These crashes often come before a drive fails.', 'Check the drive health below, and update the SSD firmware from the maker''s tool.', 'On a desktop, reseat or replace the drive''s data cable.')
    Hardware = @('Undo any overclock or undervolt of the processor or memory (load BIOS defaults).', 'Check temperatures under load; clean dust from fans and heatsinks.', 'Update the BIOS from the PC or motherboard maker.')
    Power    = @('Update chipset, USB, Wi-Fi, Bluetooth and graphics drivers from the PC maker.', 'If it happens when waking from sleep, try turning off Fast Startup, and check which devices may wake the PC (sleep-doctor helps).')
    System   = @('Repair Windows files: this tool can run DISM and SFC (the "system-files" fix).', 'Check the drive for errors: these often come from a failing drive.')
    Network  = @('Update the network or Wi-Fi driver from the PC maker or Intel, Realtek, Killer or Qualcomm.', 'Uninstall VPN or network filter apps you no longer use.')
    Security = @('Update or uninstall third-party antivirus or anti-cheat software; Windows Security is enough for most people.')
    Verifier = @('Turn off Driver Verifier (the "driver-verifier" fix). It is a test tool and is not meant to stay on.')
}

# Apps that are part of Windows itself.
$script:CeWindowsAppPattern = '^(explorer|shellexperiencehost|startmenuexperiencehost|searchhost|searchapp|searchui|svchost|sihost|ctfmon|dwm|lsass|winlogon|runtimebroker|textinputhost|systemsettings|applicationframehost)\.exe$'

# File name patterns -> what the file is. First match wins.
$script:CeModules = @(
    @{ Pattern = '^(nvlddmkm\.sys|nvwgf2umx?\.dll|nvd3dumx?\.dll|nvoglv64\.dll|nvwgf2um\.dll|nvapi64\.dll|nvcuda64\.dll|nvgpucomp64\.dll)$'; What = 'NVIDIA graphics driver'; Category = 'Graphics' }
    @{ Pattern = '^(atikmdag\.sys|amdkmdag\.sys|atikmpag\.sys|amdkmpfd\.sys|atiumd.*\.dll|amdxx64\.dll|atidxx64\.dll|amdxc64\.dll|amdvlk64\.dll|atio6axx\.dll)$'; What = 'AMD graphics driver'; Category = 'Graphics' }
    @{ Pattern = '^(igdkmd64\.sys|igdkmdn64\.sys|igdkmdnd64\.sys|igdumdim64\.dll|igd10iumd64\.dll|igd12umd64\.dll|igxelpicd64\.dll|ig\d+icd64\.dll|igc64\.dll)$'; What = 'Intel graphics driver'; Category = 'Graphics' }
    @{ Pattern = '^(dxgkrnl\.sys|dxgmms[12]\.sys|watchdog\.sys|d3d11\.dll|d3d12core\.dll|dxgi\.dll)$'; What = 'Windows graphics system (usually caused by the graphics driver)'; Category = 'Graphics' }
    @{ Pattern = '^(netwtw\d+\.sys|netwlv64\.sys|netwbw\d+\.sys|netwsw\d+\.sys)$'; What = 'Intel Wi-Fi driver'; Category = 'Network' }
    @{ Pattern = '^(rtwlan[eu]?\.sys|rtwlane\d*\.sys|rtl8\w+\.sys|rtux64w10\.sys|rt640x64\.sys|rt68cx21x64\.sys|rtcx21x64\.sys)$'; What = 'Realtek network driver'; Category = 'Network' }
    @{ Pattern = '^(e1[a-z]\d*x64\.sys|e1d\d*x64\.sys|e1i\d*x64\.sys)$'; What = 'Intel Ethernet driver'; Category = 'Network' }
    @{ Pattern = '^(athw\w*\.sys|qcamain\d+x64\.sys|qca\w*\.sys|kfwfp\.sys|killer\w*\.sys)$'; What = 'Qualcomm/Killer network driver'; Category = 'Network' }
    @{ Pattern = '^(tcpip\.sys|ndis\.sys|netio\.sys|afd\.sys|fwpkclnt\.sys)$'; What = 'Windows networking (usually caused by a network driver, VPN or firewall)'; Category = 'Network' }
    @{ Pattern = '^(rtkvhd64\.sys|rtkvhd\.sys|rtkapo\w*\.dll|rtkhdaud\.dat)$'; What = 'Realtek audio driver'; Category = 'Driver' }
    @{ Pattern = '^(storport\.sys|stornvme\.sys|storahci\.sys|iastora?\w*\.sys|iastorv\w*\.sys|secnvme\.sys|nvme\w*\.sys|amdsata\.sys|amd_sata\.sys)$'; What = 'storage (disk or SSD) driver'; Category = 'Storage' }
    @{ Pattern = '^(ntfs\.sys|fltmgr\.sys|volsnap\.sys|disk\.sys|classpnp\.sys)$'; What = 'Windows file system or disk layer (usually the drive or a filter driver)'; Category = 'Storage' }
    @{ Pattern = '^(usbxhci\.sys|ucx01000\.sys|usbhub3?\.sys|usbport\.sys|usbccgp\.sys|usbstor\.sys)$'; What = 'USB system (usually a USB device or its driver)'; Category = 'Driver' }
    @{ Pattern = '^(bthport\.sys|bthusb\.sys|bthenum\.sys|ibtusb\.sys|btfilter\.sys)$'; What = 'Bluetooth driver'; Category = 'Driver' }
    @{ Pattern = '^(vgk\.sys|vgc\.exe)$'; What = 'Riot Vanguard anti-cheat'; Category = 'Security' }
    @{ Pattern = '^(easyanticheat\w*\.sys|easyanticheat.*)$'; What = 'Easy Anti-Cheat'; Category = 'Security' }
    @{ Pattern = '^(bedaisy\.sys|beclient\w*\.dll)$'; What = 'BattlEye anti-cheat'; Category = 'Security' }
    @{ Pattern = '^(asw\w+\.sys|aswhook\.dll)$'; What = 'Avast/AVG antivirus'; Category = 'Security' }
    @{ Pattern = '^(klif\.sys|kl\w+\.sys)$'; What = 'Kaspersky antivirus'; Category = 'Security' }
    @{ Pattern = '^(mbam\w*\.sys|mwac\.sys|farflt\.sys)$'; What = 'Malwarebytes'; Category = 'Security' }
    @{ Pattern = '^(epfwwfp\.sys|eamonm\.sys|ehdrv\.sys)$'; What = 'ESET antivirus'; Category = 'Security' }
    @{ Pattern = '^(mfe\w+\.sys|mfehidk\.sys)$'; What = 'McAfee antivirus'; Category = 'Security' }
    @{ Pattern = '^(nort\w*\.sys|symefasi\w*\.sys|srtsp\w*\.sys|bhdrvx64\.sys)$'; What = 'Norton antivirus'; Category = 'Security' }
    @{ Pattern = '^(wdfilter\.sys|wdnisdrv\.sys|mpengine\.dll)$'; What = 'Microsoft Defender'; Category = 'Security' }
    @{ Pattern = '^(rtcore64\.sys|winring0x?64\.sys|aswarpot\.sys|gdrv\.sys|asio\d*\.sys|asmmap64\.sys|glckio2\.sys|iomap64\.sys)$'; What = 'hardware tuning/RGB tool driver (MSI Afterburner, RGB or fan apps)'; Category = 'Driver' }
    @{ Pattern = '^(gameoverlayrenderer64\.dll|discordhook64\.dll|rtsshooks64\.dll|nvspcap64\.dll|overlay64\.dll|igo64\.dll)$'; What = 'in-game overlay (Steam, Discord, RivaTuner, NVIDIA, EA)'; Category = 'Driver' }
    @{ Pattern = '^(ntoskrnl\.exe|hal\.dll|ntkrnlmp\.exe)$'; What = 'Windows core (it reports the crash; the cause is usually a driver or RAM)'; Category = 'Driver' }
    @{ Pattern = '^(win32k\w*\.sys)$'; What = 'Windows desktop/graphics core (usually a graphics driver or an app hooking the screen)'; Category = 'Graphics' }
    @{ Pattern = '^(ntdll\.dll|kernelbase\.dll|kernel32\.dll|ucrtbase\.dll|msvcrt\.dll|vcruntime140\w*\.dll|msvcp140\w*\.dll|combase\.dll|clr\.dll|coreclr\.dll|unknown)$'; What = 'general Windows or runtime code (the app itself is usually at fault)'; Category = 'App'; Generic = $true }
)

function ConvertTo-CeBugcheckCode {
    # Strips the 0x10000000 flag Windows adds for some codes (0x1000007E = 0x7E).
    param([Parameter(Mandatory)][int64]$Code)
    if ($Code -ge 0x10000000 -and $Code -lt 0x20000000) { return ($Code - 0x10000000) }
    return $Code
}

function ConvertTo-CeUInt32 {
    # PowerShell reads hex literals like 0xC000021A as negative numbers.
    param([Parameter(Mandatory)][int64]$Value)
    if ($Value -lt 0) { return ($Value + 4294967296) }
    return $Value
}

function Get-CeBugcheckInfo {
    param([Parameter(Mandatory)][int64]$Code)
    $c = ConvertTo-CeBugcheckCode -Code (ConvertTo-CeUInt32 -Value $Code)
    $hex = '0x{0:X}' -f $c
    foreach ($key in $script:CeBugchecks.Keys) {
        if ((ConvertTo-CeUInt32 -Value ([int64]$key)) -eq $c) {
            $k = $script:CeBugchecks[$key]
            return [pscustomobject]@{ Code = $c; Hex = $hex; Name = $k.Name; Category = $k.Category; Plain = $k.Plain; Known = $true }
        }
    }
    return [pscustomobject]@{ Code = $c; Hex = $hex; Name = 'unknown code'; Category = 'Driver'; Plain = 'A blue screen code this tool does not know yet. Search Microsoft''s "Bug check code reference" for it.'; Known = $false }
}

function Get-CeModuleInfo {
    param([string]$Name)
    $n = ([string]$Name).Trim().ToLower()
    if ($n -match '[\\/]') { $n = ($n -split '[\\/]')[-1] }
    foreach ($m in $script:CeModules) {
        if ($n -match $m.Pattern) {
            return [pscustomobject]@{ Name = $n; What = $m.What; Category = $m.Category; Generic = [bool]$m.Generic; Known = $true }
        }
    }
    return [pscustomobject]@{ Name = $n; What = ''; Category = 'Driver'; Generic = $false; Known = $false }
}
