# ==============================================================================
# DevEnvChecker Pro v4.0 - Interactive PowerShell TUI Studio
# Modern Box-Drawing UI | Mandatory Pre-Install Confirmation with Live Sizes |
# Real-Time Download Progress Bar (%, MB/MB, Speed, ETA) | 200+ Tools & Libs
# ==============================================================================

$ErrorActionPreference = "SilentlyContinue"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $ScriptDir "Core.ps1")
Initialize-DevChecker

# --- ANSI Palette (Gracefully degrades if ANSI unavailable) ---
$e = $script:ESC
$C_Cyan    = if ($script:AnsiEnabled) { "$e[38;5;39m" }  else { "" }
$C_Sky     = if ($script:AnsiEnabled) { "$e[38;5;117m" } else { "" }
$C_Green   = if ($script:AnsiEnabled) { "$e[38;5;48m" }  else { "" }
$C_Red     = if ($script:AnsiEnabled) { "$e[38;5;203m" } else { "" }
$C_Yellow  = if ($script:AnsiEnabled) { "$e[38;5;220m" } else { "" }
$C_Magenta = if ($script:AnsiEnabled) { "$e[38;5;177m" } else { "" }
$C_Gray    = if ($script:AnsiEnabled) { "$e[38;5;245m" } else { "" }
$C_Dim     = if ($script:AnsiEnabled) { "$e[38;5;240m" } else { "" }
$C_White   = if ($script:AnsiEnabled) { "$e[97m" }       else { "" }
$C_Bold    = if ($script:AnsiEnabled) { "$e[1m" }        else { "" }
$C_Reset   = if ($script:AnsiEnabled) { "$e[0m" }        else { "" }

$W = 108  # Inner width of TUI frame
$PageSize = 18

function Cut-Pad {
    param([string]$Text, [int]$Len, [switch]$Right)
    if ($null -eq $Text) { $Text = "" }
    $clean = ($Text -replace '[\r\n\t]+', ' ')
    if ($clean.Length -gt $Len) {
        if ($Len -gt 3) { $clean = $clean.Substring(0, $Len - 3) + "..." }
        else { $clean = $clean.Substring(0, $Len) }
    }
    if ($Right) { return $clean.PadLeft($Len) }
    return $clean.PadRight($Len)
}

function Write-BoxTop    { param([string]$Color = $C_Cyan) [Console]::WriteLine("$Color╔" + ("═" * $W) + "╗$C_Reset") }
function Write-BoxMid    { param([string]$Color = $C_Cyan) [Console]::WriteLine("$Color╠" + ("═" * $W) + "╣$C_Reset") }
function Write-BoxSep    { param([string]$Color = $C_Dim)  [Console]::WriteLine("$C_Cyan╟$Color" + ("─" * $W) + "$C_Cyan╢$C_Reset") }
function Write-BoxBot    { param([string]$Color = $C_Cyan) [Console]::WriteLine("$Color╚" + ("═" * $W) + "╝$C_Reset") }

function Write-BoxLine {
    param([string]$Text, [string]$TextColor = $C_White, [string]$BorderColor = $C_Cyan)
    $padded = Cut-Pad $Text $W
    [Console]::WriteLine("$BorderColor║$C_Reset$TextColor$padded$C_Reset$BorderColor║$C_Reset")
}

function Show-SplashScan {
    Clear-Host
    Write-Host ""
    Write-BoxTop
    Write-BoxLine "  DEVENVCHECKER PRO v4.0   |   ULTIMATE DEVELOPER ENVIRONMENT STUDIO (200+ TOOLS & LIBRARIES)" "$C_Bold$C_White"
    Write-BoxMid
    Write-BoxLine "  Scanning system: Languages, IDEs, Git, Databases, DevOps, npm, pip, Composer & VS Code Extensions..." "$C_Sky"
    Write-BoxLine "  Checking hardware & PATH diagnostics... Please wait a few seconds." "$C_Gray"
    Write-BoxBot
    Write-Host ""
}

# ==============================================================================
# MANDATORY CONFIRMATION DIALOG + LIVE EXECUTION ENGINE
# ==============================================================================
function Confirm-And-RunPlan {
    param(
        [string[]]$ToolIds,
        $ScanResults,
        [ValidateSet("install", "upgrade", "uninstall")]
        [string]$Action = "install",
        [string]$Title = "INSTALLATION CONFIRMATION",
        $Diagnostics = $null
    )

    if (-not $ToolIds -or $ToolIds.Count -eq 0) {
        Write-Host "`n  No tools selected." -ForegroundColor Yellow
        Start-Sleep -Seconds 1
        return $false
    }

    Clear-Host
    Write-Host ""
    Write-BoxTop $C_Yellow
    Write-BoxLine "  PREPARING $($Action.ToUpper()) PLAN & FETCHING LIVE PACKAGE SIZES..." "$C_Bold$C_Yellow" $C_Yellow
    Write-BoxLine "  Checking dependencies, PyPI / npm / Winget versions & estimated download sizes..." "$C_Gray" $C_Yellow
    Write-BoxBot $C_Yellow

    $plan = Resolve-InstallPlan -ToolIds $ToolIds -CurrentScan $ScanResults -Action $Action -FetchLiveMeta

    if ($plan.Count -eq 0) {
        Write-Host ""
        Write-BoxTop $C_Green
        Write-BoxLine "  All selected tools are already installed on this system! Nothing to install." "$C_Bold$C_Green" $C_Green
        Write-BoxBot $C_Green
        Write-Host ""
        Read-Host "  Press Enter to return"
        return $false
    }

    Clear-Host
    Write-Host ""
    $accent = if ($Action -eq "uninstall") { $C_Red } elseif ($Action -eq "upgrade") { $C_Magenta } else { $C_Yellow }

    Write-BoxTop $accent
    Write-BoxLine ("  " + $Title.ToUpper() + "   |   ACTION: " + $Action.ToUpper()) "$C_Bold$C_White" $accent
    Write-BoxMid $accent

    # Table Header
    $hdr = "  " + (Cut-Pad "#" 4) + " " + (Cut-Pad "Package / Tool Name" 32) + " " + (Cut-Pad "Method" 11) + " " + (Cut-Pad "Target Version" 17) + " " + (Cut-Pad "Size" 15 -Right) + "   " + (Cut-Pad "Notes" 20)
    Write-BoxLine $hdr "$C_Bold$C_Sky" $accent
    Write-BoxSep $C_Dim

    $i = 1
    $hasHeavy = $false
    $hasAdminSuggested = $false
    foreach ($it in $plan.Items) {
        $noteStr = if ($it.IsAutoDep) { "[AUTO-DEPENDENCY]" } elseif ($Action -eq "upgrade") { "Current: $($it.CurrentVer)" } else { $it.Category }
        $sizeDisp = if ($Action -eq "uninstall") { "-" } else { "$($it.SizeLabel) [$($it.SizeSource)]" }
        if ($it.SizeMB -ge 250) { $hasHeavy = $true }
        if ($it.Id -in @("docker", "visualstudio", "mysql", "postgresql", "androidstudio", "xampp")) { $hasAdminSuggested = $true }

        $row = "  " + (Cut-Pad "$i." 4) + " " + (Cut-Pad $it.Name 32) + " " + (Cut-Pad $it.Method 11) + " " + (Cut-Pad $it.LatestVer 17) + " " + (Cut-Pad $sizeDisp 15 -Right) + "   " + (Cut-Pad $noteStr 20)
        $rowCol = if ($it.IsAutoDep) { $C_Cyan } else { $C_White }
        Write-BoxLine $row $rowCol $accent
        $i++
    }

    Write-BoxMid $accent
    $freeDisk = if ($Diagnostics) { "$($Diagnostics.DiskFreeGb) GB free on C:" } else { "Check C: drive" }
    $sumLine = if ($Action -eq "uninstall") {
        "  SUMMARY: $($plan.Count) package(s) will be REMOVED from your system."
    } else {
        "  SUMMARY: $($plan.Count) package(s)   |   Total Download Size: $($plan.TotalSizeLabel)   |   Disk: $freeDisk"
    }
    Write-BoxLine $sumLine "$C_Bold$C_Green" $accent

    if ($hasHeavy -and $Action -ne "uninstall") {
        Write-BoxLine "  NOTE: One or more packages are large (>250 MB). Download time depends on your internet speed." "$C_Yellow" $accent
    }
    if ($hasAdminSuggested -and $Diagnostics -and (-not $Diagnostics.IsAdmin)) {
        Write-BoxLine "  TIP : Some selected tools may ask for Windows UAC Admin permission during installation." "$C_Yellow" $accent
    }
    Write-BoxBot $accent

    Write-Host ""
    $promptColor = if ($Action -eq "uninstall") { "Red" } else { "Yellow" }
    Write-Host "  >>> Do you confirm and want to proceed with this $($Action.ToUpper())? " -ForegroundColor $promptColor -NoNewline
    Write-Host "[Y] Yes / [N] Cancel: " -ForegroundColor White -NoNewline
    $ans = (Read-Host).Trim().ToUpper()

    if ($ans -notin @("Y", "YES")) {
        Write-Host ""
        Write-Host "  [CANCELLED] Operation aborted by user. No changes were made." -ForegroundColor Yellow
        Start-Sleep -Milliseconds 1300
        return $false
    }

    # --- EXECUTE WITH LIVE PROGRESS BAR ---
    Clear-Host
    Write-Host ""
    Write-BoxTop $C_Cyan
    Write-BoxLine "  EXECUTING $($Action.ToUpper()) PLAN  ($($plan.Count) item(s) | Est. Total: $($plan.TotalSizeLabel))" "$C_Bold$C_White"
    Write-BoxLine "  Live download percentage, MB transferred, speed & ETA will update automatically below." "$C_Gray"
    Write-BoxBot $C_Cyan

    $allLogs = New-Object System.Collections.Generic.List[string]
    $okCount = 0
    $failCount = 0
    $failedNames = @()
    $step = 1

    foreach ($item in $plan.Items) {
        Write-Host ""
        $res = Invoke-ToolAction -ToolId $item.Id -Action $Action `
            -KnownSizeMB $item.SizeMB -LiveUi `
            -BatchIndex $step -BatchTotal $plan.Count
        $allLogs.Add($res.Log)
        if ($res.Success) {
            $okCount++
        } else {
            $failCount++
            $failedNames += "$($item.Name) (Exit $($res.ExitCode))"
        }
        $step++
    }

    Write-Host ""
    $resBorder = if ($failCount -eq 0) { $C_Green } else { $C_Yellow }
    Write-BoxTop $resBorder
    Write-BoxLine "  OPERATION COMPLETED  |  Succeeded: $okCount  |  Failed: $failCount" "$C_Bold$C_White" $resBorder
    if ($failedNames.Count -gt 0) {
        Write-BoxLine ("  Failed items: " + ($failedNames -join ", ")) "$C_Red" $resBorder
    }
    Write-BoxLine "  Full log saved inside: logs\session_$(Get-Date -Format 'yyyyMMdd').log" "$C_Gray" $resBorder
    Write-BoxLine "  TIP: If a newly installed CLI (Python/Node/Git) isn't recognized in older terminals, reopen PowerShell." "$C_Sky" $resBorder
    Write-BoxBot $resBorder
    Write-Host ""

    $post = (Read-Host "  Press [L] to view raw installer log, or Enter to rescan & continue").Trim().ToUpper()
    if ($post -eq "L") {
        Clear-Host
        Write-Host "================ RAW INSTALLER LOG ================" -ForegroundColor Cyan
        Write-Host ($allLogs -join "`n---------------------------------------------------`n")
        Write-Host "===================================================" -ForegroundColor Cyan
        Read-Host "`n  Press Enter to rescan & return"
    }
    return $true
}

# ==============================================================================
# MAIN PAGINATED TUI DASHBOARD
# ==============================================================================
function Show-MainTui {
    param(
        $AllResults,
        $FilteredResults,
        $Diagnostics,
        [string]$CategoryFilter,
        [string]$StatusFilter,
        [string]$SearchQuery,
        [System.Collections.Generic.HashSet[string]]$QueueSet,
        [int]$Page,
        [int]$TotalPages
    )

    Clear-Host
    $total = $AllResults.Count
    $okCnt = ($AllResults | Where-Object { $_.Installed }).Count
    $missCnt = $total - $okCnt
    $pct = if ($total -gt 0) { [math]::Round(($okCnt / $total) * 100) } else { 0 }
    $bar = Build-ProgressBarText -Percent $pct -Width 26

    # Calculate queued MB
    $qMB = 0.0
    if ($QueueSet.Count -gt 0) {
        foreach ($r in $AllResults) {
            if ($QueueSet.Contains($r.Id)) { $qMB += $r.ApproxSizeMB }
        }
    }

    $wingetTag = if ($script:HasWinget) { "Winget: OK" } else { "Winget: MISSING" }
    $adminTag  = if ($Diagnostics -and $Diagnostics.IsAdmin) { "Admin: YES" } else { "Admin: NO" }
    $diskTag   = if ($Diagnostics) { "C: Free $($Diagnostics.DiskFreeGb) GB" } else { "" }

    Write-BoxTop
    Write-BoxLine "  ⚡ DEVENVCHECKER PRO v4.0   |   POWERSHELL STUDIO   |   PC: $($env:COMPUTERNAME)   |   $wingetTag  |  $adminTag  |  $diskTag" "$C_Bold$C_White"
    Write-BoxMid

    # Readiness bar row
    $statText = "  Readiness: [$bar] $pct%   |   OK: $okCnt / $total   |   Missing: $missCnt   |   Queue: $($QueueSet.Count) ($(Format-SizeMB $qMB))"
    Write-BoxLine $statText "$C_Green"

    # Active Filter strip
    $srchDisp = if ($SearchQuery) { "'$SearchQuery'" } else { "None" }
    $fltText  = "  Category: $CategoryFilter   |   View: $StatusFilter   |   Search: $srchDisp   |   Showing: $($FilteredResults.Count)  (Page $Page / $TotalPages)"
    Write-BoxLine $fltText "$C_Sky"
    Write-BoxMid

    # Table Header
    $hdr = " " + (Cut-Pad "ID" 4 -Right) + " " + "Q " + (Cut-Pad "Tool / Library Name" 28) + " " + (Cut-Pad "Category" 20) + " " + (Cut-Pad "Status" 8) + " " + (Cut-Pad "Version / Method" 28) + " " + (Cut-Pad "Size" 9 -Right)
    Write-BoxLine $hdr "$C_Bold$C_Yellow"
    Write-BoxSep

    # Slice current page
    $startIdx = ($Page - 1) * $PageSize
    $endIdx = [math]::Min($FilteredResults.Count - 1, $startIdx + $PageSize - 1)

    if ($FilteredResults.Count -eq 0) {
        Write-BoxLine "  No tools match your current filter/search. Press [/] to clear search or [G] to show ALL categories." "$C_Yellow"
    } else {
        for ($k = $startIdx; $k -le $endIdx; $k++) {
            $item = $FilteredResults[$k]
            $qMark = if ($QueueSet.Contains($item.Id)) { "★" } else { " " }
            $idCol  = Cut-Pad "$($item.Index)" 4 -Right
            $nmCol  = Cut-Pad $item.Name 28
            $catCol = Cut-Pad $item.Category 20
            $szCol  = Cut-Pad $item.SizeLabel 9 -Right

            if ($item.Installed) {
                $stCol  = "$C_Green✔ OK    $C_Reset"
                $verCol = "$C_Gray" + (Cut-Pad $item.Version 28) + "$C_Reset"
            } else {
                $stCol  = "$C_Red✘ MISS  $C_Reset"
                $mTxt   = if ($item.Note) { "$($item.Method) ($($item.Note))" } else { "via $($item.Method)" }
                $verCol = "$C_Dim" + (Cut-Pad $mTxt 28) + "$C_Reset"
            }

            $qCol = if ($QueueSet.Contains($item.Id)) { "$C_Yellow$qMark$C_Reset" } else { " " }
            [Console]::WriteLine("$C_Cyan║$C_Reset $C_White$idCol$C_Reset $qCol $C_White$nmCol$C_Reset $C_Sky$catCol$C_Reset $stCol $verCol $C_Gray$szCol$C_Reset$C_Cyan║$C_Reset")
        }
    }

    Write-BoxMid
    Write-BoxLine "  [1,5,12] Install (with Confirm+Size)   [+1,5] Add to Queue   [U <id>] Upgrade   [X <id>] Uninstall" "$C_White"
    Write-BoxLine "  [N/B] Next/Prev Page   [G] Categories (12)   [/] Search   [V] Toggle View   [K] Queue ($($QueueSet.Count))" "$C_Sky"
    Write-BoxLine "  [P] Starter Packs (12)  [C] Install Category  [S] Project Scanner  [D] Doctor  [W] Updates  [T] Tools  [Q] Quit" "$C_Yellow"
    Write-BoxBot
}

# ==============================================================================
# SUB-MENUS: CATEGORIES, PRESETS, QUEUE, PROJECT SCANNER, DOCTOR, WINGET, TOOLS
# ==============================================================================
function Show-CategoryPicker {
    param($AllResults)
    Clear-Host
    Write-Host ""
    Write-BoxTop
    Write-BoxLine "  CATEGORY EXPLORER (12 CATEGORIES  |  200+ TOOLS & LIBRARIES)" "$C_Bold$C_White"
    Write-BoxMid
    Write-BoxLine "   [ 0]  ALL CATEGORIES  ($($AllResults.Count) tools total)" "$C_Yellow"
    Write-BoxSep

    $cats = @($AllResults | Select-Object -ExpandProperty Category -Unique)
    for ($i = 0; $i -lt $cats.Count; $i++) {
        $c = $cats[$i]
        $group = @($AllResults | Where-Object { $_.Category -eq $c })
        $ok = ($group | Where-Object { $_.Installed }).Count
        $miss = $group.Count - $ok
        $pct = if ($group.Count -gt 0) { [math]::Round(($ok / $group.Count) * 100) } else { 0 }
        $missMB = ($group | Where-Object { -not $_.Installed } | Measure-Object -Property ApproxSizeMB -Sum).Sum
        if (-not $missMB) { $missMB = 0 }
        $bar = Build-ProgressBarText -Percent $pct -Width 16
        $num = ($i + 1).ToString().PadLeft(2, ' ')
        $line = "   [$num]  " + (Cut-Pad $c 24) + " [$bar] " + (Cut-Pad "$pct%" 4 -Right) + "   OK: " + (Cut-Pad "$ok/$($group.Count)" 7) + "  Missing: " + (Cut-Pad "$miss" 3) + "  (~$(Format-SizeMB $missMB))"
        Write-BoxLine $line "$C_White"
    }
    Write-BoxBot
    Write-Host ""
    $pick = (Read-Host "  Select category number (0 for ALL, Enter to cancel)").Trim()
    if ($pick -eq "0") { return "ALL" }
    if ($pick -match '^\d+$') {
        $idx = [int]$pick - 1
        if ($idx -ge 0 -and $idx -lt $cats.Count) { return $cats[$idx] }
    }
    return $null
}

function Show-PresetsScreen {
    param($AllResults, $Diagnostics)
    Clear-Host
    Write-Host ""
    Write-BoxTop
    Write-BoxLine "  CURATED STARTER PACKS (12 SPECIALIZED STACKS  |  CONFIRMATION + SIZE BEFORE INSTALL)" "$C_Bold$C_White"
    Write-BoxMid

    $scanMap = @{}
    foreach ($r in $AllResults) { $scanMap[$r.Id] = $r }

    for ($i = 0; $i -lt $script:Presets.Count; $i++) {
        $p = $script:Presets[$i]
        $items = @($p.items | ForEach-Object { $scanMap[$_] } | Where-Object { $null -ne $_ })
        $ok = ($items | Where-Object { $_.Installed }).Count
        $missItems = @($items | Where-Object { -not $_.Installed })
        $missMB = ($missItems | Measure-Object -Property ApproxSizeMB -Sum).Sum
        if (-not $missMB) { $missMB = 0 }
        $num = ($i + 1).ToString().PadLeft(2, ' ')
        $pTitle = if ($p.name_en) { $p.name_en } else { $p.id }
        $statusTag = if ($missItems.Count -eq 0) { "ALL INSTALLED" } else { "Missing: $($missItems.Count) (~$(Format-SizeMB $missMB))" }
        $line = "   [$num] " + (Cut-Pad $pTitle 40) + "  OK: " + (Cut-Pad "$ok/$($items.Count)" 7) + "  |  " + $statusTag
        $col = if ($missItems.Count -eq 0) { $C_Green } else { $C_White }
        Write-BoxLine $line $col
        Write-BoxLine ("        " + (Cut-Pad $p.subtitle ($W - 10))) "$C_Dim"
    }
    Write-BoxBot
    Write-Host ""
    $pick = (Read-Host "  Choose Starter Pack number to review & install (0 to back)").Trim()
    if ($pick -match '^\d+$') {
        $idx = [int]$pick - 1
        if ($idx -ge 0 -and $idx -lt $script:Presets.Count) {
            $pack = $script:Presets[$idx]
            $pTitle = if ($pack.name_en) { $pack.name_en } else { $pack.id }
            return Confirm-And-RunPlan -ToolIds @($pack.items) -ScanResults $AllResults -Action "install" -Title "STARTER PACK: $pTitle" -Diagnostics $Diagnostics
        }
    }
    return $false
}

function Show-QueueScreen {
    param(
        [System.Collections.Generic.HashSet[string]]$QueueSet,
        $AllResults,
        $Diagnostics
    )
    while ($true) {
        Clear-Host
        Write-Host ""
        Write-BoxTop $C_Magenta
        Write-BoxLine "  INSTALL QUEUE (CART)   |   ITEMS QUEUED: $($QueueSet.Count)" "$C_Bold$C_White" $C_Magenta
        Write-BoxMid $C_Magenta

        $qItems = @($AllResults | Where-Object { $QueueSet.Contains($_.Id) })
        if ($qItems.Count -eq 0) {
            Write-BoxLine "  Your install queue is empty. Use '+1,5,22' on the main screen to queue tools across categories." "$C_Gray" $C_Magenta
            Write-BoxBot $C_Magenta
            Write-Host ""
            Read-Host "  Press Enter to return"
            return $false
        }

        $totalMB = 0.0
        foreach ($qi in $qItems) {
            $totalMB += $qi.ApproxSizeMB
            $st = if ($qi.Installed) { "[Already OK]" } else { "[Will Install]" }
            $line = "   #" + (Cut-Pad "$($qi.Index)" 4) + " " + (Cut-Pad $qi.Name 32) + " " + (Cut-Pad $qi.Method 12) + " " + (Cut-Pad $qi.SizeLabel 11 -Right) + "   " + $st
            Write-BoxLine $line "$C_White" $C_Magenta
        }
        Write-BoxMid $C_Magenta
        Write-BoxLine "  Estimated Total Download Size: $(Format-SizeMB $totalMB)" "$C_Bold$C_Green" $C_Magenta
        Write-BoxLine "  [I] Review & Install Entire Queue   |   [R <id>] Remove Item   |   [C] Clear Queue   |   [0] Back" "$C_Yellow" $C_Magenta
        Write-BoxBot $C_Magenta
        Write-Host ""
        $ans = (Read-Host "  Queue option").Trim()
        if ($ans -eq "0" -or $ans -eq "") { return $false }
        elseif ($ans -match '^[cC]$') { $QueueSet.Clear(); return $false }
        elseif ($ans -match '^[rR]\s+(\d+)$') {
            $remNum = [int]$matches[1]
            $match = $AllResults | Where-Object { $_.Index -eq $remNum } | Select-Object -First 1
            if ($match) { [void]$QueueSet.Remove($match.Id) }
        }
        elseif ($ans -match '^[iI]$') {
            $ids = @($qItems | ForEach-Object { $_.Id })
            $ran = Confirm-And-RunPlan -ToolIds $ids -ScanResults $AllResults -Action "install" -Title "QUEUE INSTALLATION" -Diagnostics $Diagnostics
            if ($ran) { $QueueSet.Clear() }
            return $ran
        }
    }
}

function Show-ProjectScannerScreen {
    param($AllResults, $Diagnostics)
    Clear-Host
    Write-Host ""
    Write-BoxTop
    Write-BoxLine "  SMART PROJECT AUTO-SCANNER (package.json, requirements.txt, composer.json, Dockerfile, .csproj, ...)" "$C_Bold$C_White"
    Write-BoxMid
    Write-BoxLine "  Paste the full path of any project folder (or drag & drop a folder into this window):" "$C_Sky"
    Write-BoxBot
    Write-Host ""
    $p = Read-Host "  Project folder path (Enter to cancel)"
    if (-not $p) { return $false }

    Write-Host "`n  Analyzing project files..." -ForegroundColor Cyan
    $res = Scan-ProjectFolder -FolderPath $p
    if (-not $res.Success) {
        Write-Host "  ERROR: $($res.Error)" -ForegroundColor Red
        Read-Host "`n  Press Enter to return"
        return $false
    }

    Clear-Host
    Write-Host ""
    Write-BoxTop
    Write-BoxLine "  PROJECT: $($res.ProjectName)   |   Files: $($res.DetectedFiles -join ', ')" "$C_Bold$C_White"
    Write-BoxLine "  Path   : $($res.ProjectPath)" "$C_Gray"
    Write-BoxMid

    if ($res.Requirements.Count -eq 0) {
        Write-BoxLine "  No specific build/dependency files were found in the root of this folder." "$C_Yellow"
        Write-BoxBot
        Read-Host "`n  Press Enter to return"
        return $false
    }

    foreach ($r in $res.Requirements) {
        $st = if ($r.Installed) { "✔ OK  " } else { "✘ MISS" }
        $col = if ($r.Installed) { $C_Green } else { $C_Red }
        $line = "  $st  " + (Cut-Pad $r.Name 28) + " " + (Cut-Pad $r.SizeLabel 10 -Right) + "   " + (Cut-Pad $r.Reason 50)
        Write-BoxLine $line $col
    }
    Write-BoxMid
    Write-BoxLine "  Detected: $($res.TotalCount)  |  Missing: $($res.MissingCount)  |  Est. Missing Size: $(Format-SizeMB $res.MissingSizeMB)" "$C_Bold$C_Yellow"
    Write-BoxBot

    if ($res.MissingCount -gt 0) {
        Write-Host ""
        $missIds = @($res.Requirements | Where-Object { -not $_.Installed } | ForEach-Object { $_.Id })
        $ans = (Read-Host "  Review confirmation screen to install $($res.MissingCount) missing prerequisite(s)? [Y/N]").Trim().ToUpper()
        if ($ans -in @("Y", "YES")) {
            return Confirm-And-RunPlan -ToolIds $missIds -ScanResults $AllResults -Action "install" -Title "PROJECT PREREQUISITES: $($res.ProjectName)" -Diagnostics $Diagnostics
        }
    } else {
        Write-Host "`n  ✔ Your system has everything needed to run this project!" -ForegroundColor Green
        Read-Host "  Press Enter to return"
    }
    return $false
}

function Show-DoctorScreen {
    Clear-Host
    Write-Host "`n  Running System Doctor & Hardware Diagnostics..." -ForegroundColor Cyan
    $d = Get-SystemDiagnostics
    Clear-Host
    Write-Host ""
    Write-BoxTop
    Write-BoxLine "  SYSTEM DOCTOR & HARDWARE HEALTH MONITOR" "$C_Bold$C_White"
    Write-BoxMid

    $ramBar  = Build-ProgressBarText -Percent $d.RamUsedPct  -Width 24
    $diskBar = Build-ProgressBarText -Percent $d.DiskUsedPct -Width 24
    Write-BoxLine ("  PC / User : $($d.ComputerName) ($($d.UserName))   |   OS: $($d.OsName) (Build $($d.OsBuild))") "$C_White"
    Write-BoxLine ("  CPU       : $($d.CpuName) ($($d.CpuCores) logical processors)") "$C_Sky"
    Write-BoxLine ("  RAM Usage : [$ramBar] $($d.RamUsedPct)%   ($($d.RamFreeGb) GB free / $($d.RamTotalGb) GB total)") "$C_Green"
    Write-BoxLine ("  Disk (C:) : [$diskBar] $($d.DiskUsedPct)%   ($($d.DiskFreeGb) GB free / $($d.DiskTotalGb) GB total)") "$C_Yellow"
    Write-BoxMid

    foreach ($chk in $d.Checks) {
        $tag = if ($chk.Status -eq "ok") { "✔ OK  " } elseif ($chk.Status -eq "warn") { "▲ WARN" } else { "✘ ERR " }
        $col = if ($chk.Status -eq "ok") { $C_Green } elseif ($chk.Status -eq "warn") { $C_Yellow } else { $C_Red }
        $line = "  $tag  " + (Cut-Pad $chk.TitleEn 28) + " : " + (Cut-Pad $chk.Value 64)
        Write-BoxLine $line $col
    }

    if ($d.BrokenPaths -and $d.BrokenPaths.Count -gt 0) {
        Write-BoxSep
        Write-BoxLine "  Broken PATH entries detected (non-existent folders still in PATH):" "$C_Yellow"
        foreach ($bp in $d.BrokenPaths) {
            Write-BoxLine ("    - " + $bp) "$C_Dim"
        }
    }
    Write-BoxBot
    Write-Host ""
    Read-Host "  Press Enter to return"
    return $d
}

function Show-WingetUpdatesScreen {
    Clear-Host
    Write-Host ""
    if (-not $script:HasWinget) {
        Write-Host "  ERROR: winget is not installed on this system." -ForegroundColor Red
        Read-Host "  Press Enter to return"
        return $false
    }
    Write-BoxTop
    Write-BoxLine "  CHECKING SYSTEM-WIDE SOFTWARE UPDATES VIA WINGET..." "$C_Bold$C_White"
    Write-BoxBot
    Write-Host ""
    & winget upgrade --accept-source-agreements
    Write-Host ""
    Write-Host "  Options: Type a specific Package ID to upgrade, type 'ALL' to upgrade all, or press Enter to return." -ForegroundColor Yellow
    $inp = (Read-Host "  Upgrade target").Trim()
    if (-not $inp) { return $false }

    Write-Host ""
    $conf = (Read-Host "  CONFIRM: Proceed with winget upgrade for '$inp'? [Y/N]").Trim().ToUpper()
    if ($conf -notin @("Y", "YES")) {
        Write-Host "  Cancelled." -ForegroundColor Yellow
        Start-Sleep -Seconds 1
        return $false
    }

    if ($inp.ToUpper() -eq "ALL") {
        $res = Invoke-LiveProcess -FileName "winget" -Arguments "upgrade --all --accept-package-agreements --accept-source-agreements" `
            -ToolName "All Outdated Packages" -Method "winget" -Action "upgrade" -LiveUi
    } else {
        $res = Invoke-LiveProcess -FileName "winget" -Arguments "upgrade --id `"$inp`" --exact --accept-package-agreements --accept-source-agreements" `
            -ToolName $inp -Method "winget" -Action "upgrade" -LiveUi
    }
    Write-Host ""
    Read-Host "  Upgrade finished (Exit $($res.ExitCode)). Press Enter to return"
    return $true
}

function Show-DevQuickToolsScreen {
    param($AllResults, $Diagnostics)
    while ($true) {
        Clear-Host
        Write-Host ""
        Write-BoxTop $C_Sky
        Write-BoxLine "  DEVELOPER QUICK TOOLS & UTILITIES" "$C_Bold$C_White" $C_Sky
        Write-BoxMid $C_Sky
        Write-BoxLine "   [1]  Configure Git Global Identity (user.name & user.email)" "$C_White" $C_Sky
        Write-BoxLine "   [2]  Create Python Virtual Environment (.venv) + Optional requirements.txt Install" "$C_White" $C_Sky
        Write-BoxLine "   [3]  Clean pip & npm Caches (Free Up Disk Space)" "$C_White" $C_Sky
        Write-BoxLine "   [4]  Generate Portable Setup Script (My_DevSetup_Portable.ps1) from Installed Tools" "$C_White" $C_Sky
        Write-BoxLine "   [5]  Export & Open Interactive Persian HTML Report (DevCheck_Report.html)" "$C_White" $C_Sky
        Write-BoxLine "   [6]  Open Session Logs Folder" "$C_White" $C_Sky
        Write-BoxLine "   [0]  Back to Main Dashboard" "$C_Yellow" $C_Sky
        Write-BoxBot $C_Sky
        Write-Host ""

        $c = (Read-Host "  Select utility").Trim()
        if ($c -eq "0" -or $c -eq "") { return }
        elseif ($c -eq "1") {
            if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
                Write-Host "  Git is not installed yet!" -ForegroundColor Red
                Read-Host "  Press Enter"
                continue
            }
            $curN = (& git config --global user.name 2>$null)
            $curE = (& git config --global user.email 2>$null)
            Write-Host "`n  Current Git Name : $curN" -ForegroundColor Gray
            Write-Host "  Current Git Email: $curE`n" -ForegroundColor Gray
            $n = (Read-Host "  New Git user.name (Enter to keep)").Trim()
            $em = (Read-Host "  New Git user.email (Enter to keep)").Trim()
            if ($n -or $em) {
                $ok = (Read-Host "  Confirm saving Git global config? [Y/N]").Trim().ToUpper()
                if ($ok -in @("Y", "YES")) {
                    if ($n)  { & git config --global user.name "$n" }
                    if ($em) { & git config --global user.email "$em" }
                    Write-Host "  ✔ Git identity updated!" -ForegroundColor Green
                }
            }
            Read-Host "  Press Enter"
        }
        elseif ($c -eq "2") {
            if (-not $script:HasPython) {
                Write-Host "  Python is not installed yet!" -ForegroundColor Red
                Read-Host "  Press Enter"
                continue
            }
            $dir = (Read-Host "`n  Target project folder path").Trim().Trim('"')
            if (-not $dir -or -not (Test-Path $dir -PathType Container)) {
                Write-Host "  Invalid folder path." -ForegroundColor Red
                Read-Host "  Press Enter"
                continue
            }
            $venvPath = Join-Path $dir ".venv"
            $reqFile = Join-Path $dir "requirements.txt"
            Write-Host "  Will create: $venvPath" -ForegroundColor Cyan
            if (Test-Path $reqFile) { Write-Host "  Found requirements.txt -> can install packages inside .venv too." -ForegroundColor Yellow }
            $ok = (Read-Host "  Confirm creating .venv? [Y/N]").Trim().ToUpper()
            if ($ok -in @("Y", "YES")) {
                $argsVenv = if ($script:PythonBin -eq "py") { "-3 -m venv `"$venvPath`"" } else { "-m venv `"$venvPath`"" }
                $r = Invoke-LiveProcess -FileName $script:PythonBin -Arguments $argsVenv -ToolName "Python .venv" -Method "python" -Action "create" -LiveUi
                if ($r.ExitCode -eq 0 -and (Test-Path $reqFile)) {
                    $instReq = (Read-Host "`n  Install packages from requirements.txt into .venv? [Y/N]").Trim().ToUpper()
                    if ($instReq -in @("Y", "YES")) {
                        $venvPy = Join-Path $venvPath "Scripts\python.exe"
                        $r2 = Invoke-LiveProcess -FileName $venvPy -Arguments "-m pip install -r `"$reqFile`" --progress-bar ascii" -ToolName "requirements.txt" -Method "pip" -Action "install" -LiveUi
                    }
                }
                Write-Host "`n  Activate in PowerShell with:  `"$venvPath\Scripts\Activate.ps1`"" -ForegroundColor Green
            }
            Read-Host "  Press Enter"
        }
        elseif ($c -eq "3") {
            $ok = (Read-Host "`n  Confirm clearing pip and npm download caches? [Y/N]").Trim().ToUpper()
            if ($ok -in @("Y", "YES")) {
                if ($script:HasPython) { Write-Host "  Purging pip cache..." -ForegroundColor Cyan; & $script:PythonBin -m pip cache purge 2>&1 | Out-Null }
                if ($script:HasNode)   { Write-Host "  Cleaning npm cache..." -ForegroundColor Cyan; & npm cache clean --force 2>&1 | Out-Null }
                Write-Host "  ✔ Caches cleaned!" -ForegroundColor Green
            }
            Read-Host "  Press Enter"
        }
        elseif ($c -eq "4") {
            $installedIds = @($AllResults | Where-Object { $_.Installed } | ForEach-Object { $_.Id })
            $sc = Generate-PortableSetupScript -ToolIds $installedIds
            Write-Host "`n  ✔ Portable setup script created ($($sc.Count) tools):" -ForegroundColor Green
            Write-Host "    $($sc.Path)" -ForegroundColor White
            Read-Host "`n  Press Enter"
        }
        elseif ($c -eq "5") {
            Write-Host "`n  Generating Persian HTML Report..." -ForegroundColor Cyan
            $rp = Export-StandaloneHtmlReport -ScanResults $AllResults -Diagnostics $Diagnostics
            Write-Host "  ✔ Report opened: $rp" -ForegroundColor Green
            Start-Process $rp
            Read-Host "  Press Enter"
        }
        elseif ($c -eq "6") {
            Start-Process explorer.exe $script:LogsDir
        }
    }
}

# ==============================================================================
# APPLICATION BOOT & MAIN EVENT LOOP
# ==============================================================================
Show-SplashScan
$Results = Run-FullScan
$Diag = Get-SystemDiagnostics

$CategoryFilter = "ALL"
$StatusFilter   = "ALL"  # ALL | MISSING | INSTALLED
$SearchQuery    = ""
$QueueSet       = New-Object 'System.Collections.Generic.HashSet[string]'
$CurrentPage    = 1

while ($true) {
    # Apply filters
    $Filtered = @($Results | Where-Object {
        if ($CategoryFilter -ne "ALL" -and $_.Category -ne $CategoryFilter) { return $false }
        if ($StatusFilter -eq "MISSING" -and $_.Installed) { return $false }
        if ($StatusFilter -eq "INSTALLED" -and (-not $_.Installed)) { return $false }
        if ($SearchQuery) {
            $hay = ($_.Name + " " + $_.Category + " " + $_.CategoryFa + " " + $_.Description + " " + $_.Method + " " + $_.Target).ToLower()
            if (-not $hay.Contains($SearchQuery.ToLower())) { return $false }
        }
        return $true
    })

    $TotalPages = [math]::Max(1, [int][math]::Ceiling($Filtered.Count / [double]$PageSize))
    if ($CurrentPage -gt $TotalPages) { $CurrentPage = $TotalPages }
    if ($CurrentPage -lt 1) { $CurrentPage = 1 }

    Show-MainTui -AllResults $Results -FilteredResults $Filtered -Diagnostics $Diag `
        -CategoryFilter $CategoryFilter -StatusFilter $StatusFilter -SearchQuery $SearchQuery `
        -QueueSet $QueueSet -Page $CurrentPage -TotalPages $TotalPages

    Write-Host ""
    Write-Host "  ❯ Command: " -ForegroundColor Cyan -NoNewline
    $cmd = (Read-Host).Trim()

    if ($cmd -match '^[qQ]$') {
        Write-Host "`n  Goodbye! Happy coding." -ForegroundColor Cyan
        break
    }
    elseif ($cmd -match '^[nN]$') {
        if ($CurrentPage -lt $TotalPages) { $CurrentPage++ }
    }
    elseif ($cmd -match '^[bB]$') {
        if ($CurrentPage -gt 1) { $CurrentPage-- }
    }
    elseif ($cmd -match '^[vV]$') {
        if ($StatusFilter -eq "ALL") { $StatusFilter = "MISSING" }
        elseif ($StatusFilter -eq "MISSING") { $StatusFilter = "INSTALLED" }
        else { $StatusFilter = "ALL" }
        $CurrentPage = 1
    }
    elseif ($cmd -eq "/") {
        $SearchQuery = (Read-Host "  Search keyword (Enter to clear search)").Trim()
        $CurrentPage = 1
    }
    elseif ($cmd -match '^/(.+)$') {
        $SearchQuery = $matches[1].Trim()
        $CurrentPage = 1
    }
    elseif ($cmd -match '^[gG]$') {
        $picked = Show-CategoryPicker -AllResults $Results
        if ($null -ne $picked) { $CategoryFilter = $picked; $CurrentPage = 1 }
    }
    elseif ($cmd -match '^[pP]$') {
        if (Show-PresetsScreen -AllResults $Results -Diagnostics $Diag) {
            Show-SplashScan
            $Results = Run-FullScan
            $Diag = Get-SystemDiagnostics
        }
    }
    elseif ($cmd -match '^[cC]$') {
        $picked = Show-CategoryPicker -AllResults $Results
        if ($picked -and $picked -ne "ALL") {
            $missIds = @($Results | Where-Object { $_.Category -eq $picked -and (-not $_.Installed) } | ForEach-Object { $_.Id })
            if (Confirm-And-RunPlan -ToolIds $missIds -ScanResults $Results -Action "install" -Title "INSTALL CATEGORY: $picked" -Diagnostics $Diag) {
                Show-SplashScan
                $Results = Run-FullScan
                $Diag = Get-SystemDiagnostics
            }
        }
    }
    elseif ($cmd -match '^[kK]$') {
        if (Show-QueueScreen -QueueSet $QueueSet -AllResults $Results -Diagnostics $Diag) {
            Show-SplashScan
            $Results = Run-FullScan
            $Diag = Get-SystemDiagnostics
        }
    }
    elseif ($cmd -match '^[sS]$') {
        if (Show-ProjectScannerScreen -AllResults $Results -Diagnostics $Diag) {
            Show-SplashScan
            $Results = Run-FullScan
            $Diag = Get-SystemDiagnostics
        }
    }
    elseif ($cmd -match '^[dD]$') {
        $Diag = Show-DoctorScreen
    }
    elseif ($cmd -match '^[wW]$') {
        if (Show-WingetUpdatesScreen) {
            Show-SplashScan
            $Results = Run-FullScan
            $Diag = Get-SystemDiagnostics
        }
    }
    elseif ($cmd -match '^[tT]$') {
        Show-DevQuickToolsScreen -AllResults $Results -Diagnostics $Diag
    }
    elseif ($cmd -match '^[rR]$') {
        Show-SplashScan
        $Results = Run-FullScan
        $Diag = Get-SystemDiagnostics
    }
    elseif ($cmd -match '^\+\s*(\d+(,\s*\d+)*)$') {
        $nums = $matches[1] -split ',' | ForEach-Object { [int]($_.Trim()) }
        foreach ($n in $nums) {
            $m = $Results | Where-Object { $_.Index -eq $n } | Select-Object -First 1
            if ($m) { [void]$QueueSet.Add($m.Id) }
        }
    }
    elseif ($cmd -match '^[uU]\s+(\d+(,\s*\d+)*)$') {
        $nums = $matches[1] -split ',' | ForEach-Object { [int]($_.Trim()) }
        $ids = @()
        foreach ($n in $nums) {
            $m = $Results | Where-Object { $_.Index -eq $n } | Select-Object -First 1
            if ($m) { $ids += $m.Id }
        }
        if (Confirm-And-RunPlan -ToolIds $ids -ScanResults $Results -Action "upgrade" -Title "UPGRADE CONFIRMATION" -Diagnostics $Diag) {
            Show-SplashScan
            $Results = Run-FullScan
            $Diag = Get-SystemDiagnostics
        }
    }
    elseif ($cmd -match '^[xX]\s+(\d+(,\s*\d+)*)$') {
        $nums = $matches[1] -split ',' | ForEach-Object { [int]($_.Trim()) }
        $ids = @()
        foreach ($n in $nums) {
            $m = $Results | Where-Object { $_.Index -eq $n } | Select-Object -First 1
            if ($m) { $ids += $m.Id }
        }
        if (Confirm-And-RunPlan -ToolIds $ids -ScanResults $Results -Action "uninstall" -Title "UNINSTALL CONFIRMATION" -Diagnostics $Diag) {
            Show-SplashScan
            $Results = Run-FullScan
            $Diag = Get-SystemDiagnostics
        }
    }
    elseif ($cmd -match '^\d+(,\s*\d+)*$') {
        $nums = $cmd -split ',' | ForEach-Object { [int]($_.Trim()) }
        $ids = @()
        foreach ($n in $nums) {
            $m = $Results | Where-Object { $_.Index -eq $n } | Select-Object -First 1
            if ($m) { $ids += $m.Id }
        }
        if (Confirm-And-RunPlan -ToolIds $ids -ScanResults $Results -Action "install" -Title "INSTALL CONFIRMATION" -Diagnostics $Diag) {
            Show-SplashScan
            $Results = Run-FullScan
            $Diag = Get-SystemDiagnostics
        }
    }
    else {
        Write-Host "  Invalid command. Use numbers (e.g. 1,5), +1,5 to queue, G, P, S, D, W, T, /, N, B, or Q." -ForegroundColor Red
        Start-Sleep -Milliseconds 1200
    }
}
