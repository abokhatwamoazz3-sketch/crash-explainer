# Ui.ps1
# Everything that prints or asks. Kept apart from Core so the engine can be tested.

function Write-CeLine { param([string]$Text = '', [string]$Color = 'Gray'); Write-Host $Text -ForegroundColor $Color }

function Write-CeWrapped {
    param([string]$Text, [string]$Indent = '      ', [string]$Color = 'Gray', [int]$Width = 92)
    $line = $Indent
    foreach ($w in ($Text -split '\s+')) {
        if ($line.Length + $w.Length + 1 -gt $Width -and $line.Trim()) { Write-CeLine $line $Color; $line = $Indent }
        if ($line.Trim()) { $line += ' ' }
        $line += $w
    }
    if ($line.Trim()) { Write-CeLine $line $Color }
}

function Get-CeStatusColor {
    param([string]$Status)
    switch ($Status) { 'Problem' { 'Red' } 'Recommended' { 'Yellow' } 'Optional' { 'Cyan' } 'Advice' { 'Magenta' } 'Ok' { 'Green' } 'Error' { 'Red' } default { 'DarkGray' } }
}

function Show-CeFacts {
    param([Parameter(Mandatory)]$Facts)
    Write-CeLine ''
    Write-CeLine ("crash-explainer {0}" -f $script:CeVersion) Cyan
    Write-CeLine ("  Last {0} days: {1} blue screen(s), {2} sudden shutdown(s), {3} app crash(es), {4} graphics reset(s)" -f $Facts.Days, @($Facts.BlueScreens).Count, @($Facts.HardShutdowns).Count, @($Facts.AppCrashes).Count, @($Facts.DisplayResets).Count)
    if (-not $Facts.IsAdmin) { Write-CeLine '  Not running as administrator: drive health and fixes are limited.' Yellow }
}

function Show-CeScan {
    param([Parameter(Mandatory)][object[]]$Results)
    $n = 0
    $numbered = @()
    foreach ($r in $Results) {
        $s = $r.Result.Status
        if ($s -eq 'NotApplicable') { continue }
        Write-CeLine ''
        $tag = $s.ToUpper()
        if ($s -eq 'Problem') { $tag = 'FOUND' }
        if ($s -eq 'Recommended' -or $s -eq 'Optional') {
            $n++
            $numbered += $r
            Write-CeLine ("{0,2}. [{1}] {2}" -f $n, $tag, $r.Check.Name) (Get-CeStatusColor $s)
        } else {
            Write-CeLine ("    [{0}] {1}" -f $tag, $r.Check.Name) (Get-CeStatusColor $s)
        }
        Write-CeWrapped $r.Result.Summary
        foreach ($d in $r.Result.Details) {
            $c = 'DarkGray'
            if ($d -like 'To do:*') { $c = 'Gray' }
            Write-CeWrapped ('- ' + $d) '      ' $c
        }
        if ($s -eq 'Recommended' -or $s -eq 'Optional') {
            Write-CeWrapped ('Why: ' + $r.Check.Why) '      ' 'DarkGray'
            if ($r.Check.Tradeoff) { Write-CeWrapped ('You give up: ' + $r.Check.Tradeoff) '      ' 'DarkGray' }
            foreach ($i in $r.Result.Items) {
                $mark = ' '
                if ($i.Suggested) { $mark = '*' }
                $extra = ''
                if ($i.Detail) { $extra = '  (' + $i.Detail + ')' }
                Write-CeLine ("        {0} {1}{2}" -f $mark, $i.Label, $extra) DarkGray
            }
        }
    }
    $na = @($Results | Where-Object { $_.Result.Status -eq 'NotApplicable' }).Count
    if ($na) { Write-CeLine ''; Write-CeLine ("    {0} check(s) do not apply to this PC." -f $na) DarkGray }
    return $numbered
}

function ConvertFrom-CeNumberList {
    # "1,3 5-7" -> 1,3,5,6,7
    param([string]$Text, [int]$Max)
    $out = @()
    foreach ($part in ($Text -split '[,\s]+')) {
        if ($part -match '^(\d+)-(\d+)$') { $a = [int]$Matches[1]; $b = [int]$Matches[2]; for ($i = $a; $i -le $b; $i++) { $out += $i } }
        elseif ($part -match '^\d+$') { $out += [int]$part }
    }
    return @($out | Where-Object { $_ -ge 1 -and $_ -le $Max } | Select-Object -Unique)
}

function Get-CeAutoSelection {
    # What "fix -Yes" applies: Recommended changes (plus Optional with
    # -IncludeOptional), each with its suggested items.
    param([Parameter(Mandatory)][object[]]$Results, [switch]$IncludeOptional, [switch]$IncludeOneWay)
    $out = @()
    foreach ($r in $Results) {
        if ($r.Check.Kind -eq 'Advice') { continue }
        if ($r.Check.Kind -eq 'OneWay' -and -not $IncludeOneWay) { continue }
        $ok = $r.Result.Status -eq 'Recommended' -or ($IncludeOptional -and $r.Result.Status -eq 'Optional')
        if (-not $ok) { continue }
        $items = @($r.Result.Items | Where-Object { $_.Suggested })
        if ($r.Result.Items.Count -gt 0 -and $items.Count -eq 0) { continue }
        $out += [pscustomobject]@{ Entry = $r; Items = $items }
    }
    return $out
}

function Read-CeItemChoice {
    param([Parameter(Mandatory)]$Entry)
    $items = @($Entry.Result.Items)
    if ($items.Count -eq 0) { return @() }
    Write-CeLine ("  {0}:" -f $Entry.Check.Name) Cyan
    for ($i = 0; $i -lt $items.Count; $i++) {
        $mark = ' '
        if ($items[$i].Suggested) { $mark = '*' }
        $extra = ''
        if ($items[$i].Detail) { $extra = '  (' + $items[$i].Detail + ')' }
        Write-CeLine ("    {0,2}. {1} {2}{3}" -f ($i + 1), $mark, $items[$i].Label, $extra)
    }
    $a = Read-Host '  Which ones? Enter for the ones marked *, numbers like 1,3, A for all, N for none'
    if (-not $a.Trim()) { return @($items | Where-Object { $_.Suggested }) }
    if ($a -match '^\s*[aA]') { return $items }
    if ($a -match '^\s*[nN]') { return @() }
    return @(ConvertFrom-CeNumberList -Text $a -Max $items.Count | ForEach-Object { $items[$_ - 1] })
}

function Invoke-CeApplyPlan {
    param([Parameter(Mandatory)]$Facts, [Parameter(Mandatory)][object[]]$Plan)
    $applied = 0
    foreach ($p in $Plan) {
        $c = $p.Entry.Check
        if ($p.Entry.Result.Items.Count -gt 0 -and @($p.Items).Count -eq 0) { continue }
        try {
            if ($c.Kind -eq 'OneWay') { Write-CeLine ("  running {0} (cannot be undone; it only repairs)" -f $c.Name) Cyan }
            $entry = Invoke-CeApply -Check $c -Facts $Facts -Selected @($p.Items)
            if ($entry) { $applied++; Write-CeLine ("  done   {0}" -f $c.Name) Green }
            else { Write-CeLine ("  skip   {0} (nothing to change)" -f $c.Name) DarkGray }
        } catch {
            Write-CeLine ("  failed {0}: {1}" -f $c.Name, $_.Exception.Message) Red
        }
    }
    Write-CeLine ''
    if ($applied -gt 0) {
        Write-CeLine ("{0} fix(es) applied. Settings changes can be put back with: undo" -f $applied) Cyan
        if (@($Plan | Where-Object { $_.Entry.Check.NeedsRestart }).Count) { Write-CeLine 'Restart the PC for the changes to take effect.' Yellow }
    }
    return $applied
}

function Invoke-CeFixCommand {
    param([Parameter(Mandatory)]$Facts, [switch]$Yes, [switch]$IncludeOptional, [switch]$IncludeOneWay, [string[]]$Only)
    $results = @(Invoke-CeChecks -Facts $Facts -Only $Only)
    if ($Yes) {
        $plan = @(Get-CeAutoSelection -Results $results -IncludeOptional:$IncludeOptional -IncludeOneWay:$IncludeOneWay)
        if ($plan.Count -eq 0) { Write-CeLine 'Nothing recommended to change.' Green; return 0 }
        return Invoke-CeApplyPlan -Facts $Facts -Plan $plan
    }
    Show-CeFacts $Facts
    $numbered = @(Show-CeScan -Results $results)
    $changeable = @($numbered | Where-Object { $_.Check.Kind -ne 'Advice' })
    if ($changeable.Count -eq 0) { Write-CeLine ''; Write-CeLine 'Nothing this tool can change. Follow the "To do" lines above.' Green; return 0 }
    Write-CeLine ''
    $a = Read-Host 'Which fixes? R = all Recommended, A = all, numbers like 1,3, Enter = none'
    $chosen = @()
    if ($a -match '^\s*[rR]') { $chosen = @($numbered | Where-Object { $_.Result.Status -eq 'Recommended' }) }
    elseif ($a -match '^\s*[aA]') { $chosen = $numbered }
    elseif ($a.Trim()) { $chosen = @(ConvertFrom-CeNumberList -Text $a -Max $numbered.Count | ForEach-Object { $numbered[$_ - 1] }) }
    $chosen = @($chosen | Where-Object { $_.Check.Kind -ne 'Advice' })
    if ($chosen.Count -eq 0) { Write-CeLine 'Nothing changed.'; return 0 }
    $plan = @()
    foreach ($c in $chosen) {
        if ($c.Check.Kind -eq 'OneWay') {
            $ok = Read-Host ("  {0} cannot be undone and takes a while. Run it? y/N" -f $c.Check.Name)
            if ($ok -notmatch '^\s*[yY]') { continue }
        }
        $items = @()
        if ($c.Result.Items.Count -gt 0) { $items = @(Read-CeItemChoice -Entry $c) }
        $plan += [pscustomobject]@{ Entry = $c; Items = $items }
    }
    return Invoke-CeApplyPlan -Facts $Facts -Plan $plan
}

function Invoke-CeUndoCommand {
    param([switch]$All, [switch]$Yes)
    $open = @(Get-CeOpenJournalEntries)
    if ($open.Count -eq 0) { Write-CeLine 'There is nothing to undo.' Green; return 0 }
    $pick = $open
    if (-not $All) {
        for ($i = 0; $i -lt $open.Count; $i++) {
            Write-CeLine ("  {0,2}. {1}  ({2})" -f ($i + 1), $open[$i].Label, ((ConvertFrom-CeJournalTime $open[$i].Time).ToString('yyyy-MM-dd HH:mm')))
        }
        $a = Read-Host 'Undo which? A = all, numbers like 1,2, Enter = none'
        if ($a -match '^\s*[aA]') { $pick = $open }
        elseif ($a.Trim()) { $pick = @(ConvertFrom-CeNumberList -Text $a -Max $open.Count | ForEach-Object { $open[$_ - 1] }) }
        else { return 0 }
    }
    $n = 0
    foreach ($e in $pick) {
        try { Invoke-CeUndoEntry -Entry $e; $n++; Write-CeLine ("  undone {0}" -f $e.Label) Green }
        catch { Write-CeLine ("  failed {0}: {1}" -f $e.Label, $_.Exception.Message) Red }
    }
    return $n
}


function Invoke-CeDeep {
    # Runs Microsoft's debugger on crash dumps it has not read yet (newest first).
    param([Parameter(Mandatory)]$Facts, [int]$Max = 5)
    if (-not $Facts.Debugger) {
        Write-CeLine 'Microsoft''s debugger (cdb.exe) is not installed.' Yellow
        Write-CeLine 'Install "Debugging Tools for Windows" from the Windows SDK installer (tick only that feature), then run this again.'
        return 0
    }
    $cache = $Facts.DebuggerResults
    $todo = @($Facts.BlueScreens | Where-Object { $_.Dump -and -not (Get-CeCrashDriver -Facts $Facts -Crash $_) } | Select-Object -First $Max)
    if ($todo.Count -eq 0) { Write-CeLine 'Every crash dump has been read already.' Green; return 0 }
    $n = 0
    foreach ($c in $todo) {
        Write-CeLine ("Reading {0} (blue screen {1})..." -f $c.Dump, (Get-CeBugcheckInfo -Code $c.Code).Hex) DarkGray
        try {
            $r = ConvertFrom-CeDebuggerOutput -Lines (Invoke-CeDebugger -Debugger $Facts.Debugger -Dump $c.Dump)
            if (-not $r) { Write-CeLine '  The debugger did not name a driver (often missing symbols: check the internet connection).' Yellow; continue }
            $cache[[string]$c.Dump] = [pscustomobject]@{ Dump = [string]$c.Dump; Image = $r.Image; Module = $r.Module; Process = $r.Process; Bucket = $r.Bucket }
            $m = Get-CeModuleInfo -Name $r.Image
            $what = ''
            if ($m.What) { $what = ' (' + $m.What + ')' }
            Write-CeLine ("  Caused by: {0}{1}" -f $r.Image, $what) Green
            $n++
        } catch {
            Write-CeLine ("  Could not read it: {0}" -f $_.Exception.Message) Red
        }
    }
    Write-CeDebuggerCache -Cache $cache
    return $n
}

function New-CeReportText {
    # A Markdown summary to paste into a forum post or support ticket.
    # Leaves out the PC name and the user name.
    param([Parameter(Mandatory)]$Facts, [Parameter(Mandatory)][object[]]$Results, [string]$UserProfile = '')
    $lines = @()
    $lines += '# Crash report (crash-explainer {0})' -f $script:CeVersion
    $lines += ''
    $lines += ('Last {0} days: {1} blue screen(s), {2} sudden shutdown(s), {3} app crash(es), {4} graphics driver reset(s).' -f $Facts.Days, @($Facts.BlueScreens).Count, @($Facts.HardShutdowns).Count, @($Facts.AppCrashes).Count, @($Facts.DisplayResets).Count)
    foreach ($r in $Results) {
        $s = $r.Result.Status
        if ($s -eq 'NotApplicable' -or $s -eq 'Ok') { continue }
        $lines += ''
        $lines += ('## {0}' -f $r.Check.Name)
        $lines += ''
        $lines += $r.Result.Summary
        foreach ($d in $r.Result.Details) { $lines += ('- ' + $d) }
    }
    if (@($Facts.BlueScreens).Count -gt 0) {
        $lines += ''
        $lines += '## Blue screen list'
        $lines += ''
        $lines += '| When | Code | Name | Parameters | Driver |'
        $lines += '|---|---|---|---|---|'
        foreach ($c in ($Facts.BlueScreens | Select-Object -First 20)) {
            $i = Get-CeBugcheckInfo -Code $c.Code
            $d = Get-CeCrashDriver -Facts $Facts -Crash $c
            $drv = ''
            if ($d) { $drv = $d.Image }
            $lines += ('| {0} | {1} | {2} | {3} | {4} |' -f $c.Time.ToString('yyyy-MM-dd HH:mm'), $i.Hex, $i.Name, (@($c.Params) -join ' '), $drv)
        }
    }
    $text = ($lines -join "`r`n")
    if ($UserProfile) { $text = $text.Replace($UserProfile, '%USERPROFILE%') }
    return $text
}

function Export-CeReport {
    param([Parameter(Mandatory)]$Facts)
    $text = New-CeReportText -Facts $Facts -Results (Invoke-CeChecks -Facts $Facts) -UserProfile $env:USERPROFILE
    $dir = Get-CeDataDir
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $path = Join-Path $dir ('crash-report-' + (Get-CeNow).ToString('yyyyMMdd-HHmm') + '.md')
    Set-Content -LiteralPath $path -Value $text -Encoding UTF8
    Write-CeLine ("Report saved to {0}" -f $path) Green
    Write-CeLine 'It leaves out your PC name and user name. Read it before you post it anywhere.' DarkGray
    return $path
}
