# ==============================================================================
# DevEnvChecker Pro v4.0 - Core Engine
# 100% Compatible with Windows 10 PowerShell 5.1 & PowerShell 7+
# Features: 200+ Tools, Live Size Fetch (PyPI/npm/winget), Real-Time Download
# Progress Bar (%, MB/MB, Speed, ETA), Auto-Dependency Resolver, System Doctor
# ==============================================================================

$ErrorActionPreference = "SilentlyContinue"
$script:ESC = [char]27
$script:AnsiEnabled = $false

$script:CoreDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:ProjectRoot = Split-Path -Parent $script:CoreDir
$script:ConfigPath = Join-Path $script:ProjectRoot "config\tools.json"
$script:ReportPath = Join-Path $script:ProjectRoot "DevCheck_Report.html"
$script:PortableScriptPath = Join-Path $script:ProjectRoot "My_DevSetup_Portable.ps1"
$script:LogsDir = Join-Path $script:ProjectRoot "logs"

if (-not (Test-Path $script:LogsDir)) {
    New-Item -ItemType Directory -Path $script:LogsDir -Force | Out-Null
}

$script:Config = $null
$script:AllTools = @()
$script:Presets = @()

$script:PipCache = @{}
$script:NpmCache = @{}
$script:VsCodeExtCache = @{}
$script:LiveMetaCache = @{}

$script:HasPython = $false
$script:PythonBin = "python"
$script:HasNode = $false
$script:HasWinget = $false
$script:HasComposer = $false
$script:HasVsCode = $false
$script:VsCodeCmd = "code"

function Enable-AnsiConsole {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        [Console]::InputEncoding  = [System.Text.Encoding]::UTF8
    } catch {}

    if ($PSVersionTable.PSVersion.Major -ge 7) {
        $script:AnsiEnabled = $true
        return
    }
    try {
        $sig = @"
[DllImport("kernel32.dll", SetLastError = true)]
public static extern IntPtr GetStdHandle(int nStdHandle);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);
"@
        if (-not ("DevEnvAnsiHelper" -as [type])) {
            Add-Type -MemberDefinition $sig -Name "DevEnvAnsiHelper" -Namespace "Win32" -PassThru | Out-Null
        }
        $handle = [Win32.DevEnvAnsiHelper]::GetStdHandle(-11)
        [uint32]$mode = 0
        if ([Win32.DevEnvAnsiHelper]::GetConsoleMode($handle, [ref]$mode)) {
            $newMode = $mode -bor 0x0004
            if ([Win32.DevEnvAnsiHelper]::SetConsoleMode($handle, $newMode)) {
                $script:AnsiEnabled = $true
            }
        }
    } catch {
        $script:AnsiEnabled = $false
    }
}

function Initialize-DevChecker {
    Enable-AnsiConsole
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13
    } catch {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
    }

    if (-not (Test-Path $script:ConfigPath)) {
        throw "Config file not found: $script:ConfigPath"
    }
    $raw = [System.IO.File]::ReadAllText($script:ConfigPath, [System.Text.Encoding]::UTF8)
    $script:Config = $raw | ConvertFrom-Json
    $script:AllTools = @($script:Config.tools)
    $script:Presets = @($script:Config.presets)
}

function Refresh-EnvPath {
    $machinePath = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath = [System.Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machinePath;$userPath"
}

function Format-SizeMB {
    param([double]$MB)
    if ($MB -le 0) { return "N/A" }
    if ($MB -ge 1024) {
        return ("{0:N2} GB" -f ($MB / 1024.0))
    } elseif ($MB -lt 1.0) {
        return ("{0:N0} KB" -f ($MB * 1024.0))
    } else {
        return ("{0:N1} MB" -f $MB)
    }
}

function Convert-ToMB {
    param([double]$Val, [string]$Unit)
    switch ($Unit.ToLower()) {
        "b"     { return $Val / 1048576.0 }
        "bytes" { return $Val / 1048576.0 }
        "kb"    { return $Val / 1024.0 }
        "kib"   { return $Val / 1024.0 }
        "mb"    { return $Val }
        "mib"   { return $Val }
        "gb"    { return $Val * 1024.0 }
        "gib"   { return $Val * 1024.0 }
        default { return $Val }
    }
}

function Normalize-PkgName {
    param([string]$Name)
    if (-not $Name) { return "" }
    return ($Name.ToLower().Trim() -replace '[-_.]+', '-')
}

function Expand-EnvString {
    param([string]$PathStr)
    return [System.Environment]::ExpandEnvironmentVariables($PathStr)
}

function Test-RealPython {
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if ($cmd -and ($cmd.Source -notlike "*WindowsApps*")) {
        try {
            $out = & python --version 2>&1 | Select-Object -First 1
            if ($LASTEXITCODE -eq 0 -and $out -match "Python") {
                $script:PythonBin = "python"
                return @{ Installed = $true; Version = $out.ToString().Trim(); Note = "" }
            }
        } catch {}
    }
    $pyCmd = Get-Command py -ErrorAction SilentlyContinue
    if ($pyCmd) {
        try {
            $out = & py -3 --version 2>&1 | Select-Object -First 1
            if ($LASTEXITCODE -eq 0 -and $out -match "Python") {
                $script:PythonBin = "py"
                return @{ Installed = $true; Version = $out.ToString().Trim(); Note = "via py launcher" }
            }
        } catch {}
    }
    return @{ Installed = $false; Version = "-"; Note = "" }
}

function Test-VisualStudio {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
    if (Test-Path $vswhere) {
        try {
            $name = & $vswhere -latest -property displayName 2>$null | Select-Object -First 1
            $ver = & $vswhere -latest -property catalog_productDisplayVersion 2>$null | Select-Object -First 1
            if ($name) {
                $vStr = if ($ver) { "$name ($ver)" } else { "$name" }
                return @{ Installed = $true; Version = $vStr.Trim(); Note = "" }
            }
        } catch {}
    }
    $vs2015 = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio 14.0\Common7\IDE\devenv.exe"
    if (Test-Path $vs2015) {
        return @{ Installed = $true; Version = "Visual Studio 2015"; Note = "Legacy IDE" }
    }
    $vs2017 = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\2017"
    if (Test-Path $vs2017) {
        return @{ Installed = $true; Version = "Visual Studio 2017"; Note = "" }
    }
    return @{ Installed = $false; Version = "-"; Note = "" }
}

function Resolve-VsCodeBinary {
    $cmd = Get-Command code -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        (Expand-EnvString "%LOCALAPPDATA%\Programs\Microsoft VS Code\bin\code.cmd"),
        (Expand-EnvString "%ProgramFiles%\Microsoft VS Code\bin\code.cmd")
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    return $null
}

function Load-PackageCaches {
    $script:PipCache = @{}
    $script:NpmCache = @{}
    $script:VsCodeExtCache = @{}

    $pyStatus = Test-RealPython
    $script:HasPython = $pyStatus.Installed

    $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
    $script:HasNode = ($null -ne $nodeCmd)

    $wingetCmd = Get-Command winget -ErrorAction SilentlyContinue
    $script:HasWinget = ($null -ne $wingetCmd)

    $compCmd = Get-Command composer -ErrorAction SilentlyContinue
    $script:HasComposer = ($null -ne $compCmd)

    $vsCodePath = Resolve-VsCodeBinary
    $script:HasVsCode = ($null -ne $vsCodePath)
    if ($vsCodePath) { $script:VsCodeCmd = $vsCodePath }

    # 1. Batch fetch pip packages (1 fast process)
    if ($script:HasPython) {
        try {
            $pipArgs = if ($script:PythonBin -eq "py") { @("-3", "-m", "pip", "list", "--format=json") } else { @("-m", "pip", "list", "--format=json") }
            $pipJson = & $script:PythonBin @pipArgs 2>$null
            if ($LASTEXITCODE -eq 0 -and $pipJson) {
                $pkgs = ($pipJson -join "`n") | ConvertFrom-Json
                foreach ($p in $pkgs) {
                    $norm = Normalize-PkgName $p.name
                    $script:PipCache[$norm] = $p.version
                }
            }
        } catch {}
    }

    # 2. Batch fetch global npm packages (1 fast process)
    if ($script:HasNode -and (Get-Command npm -ErrorAction SilentlyContinue)) {
        try {
            $npmJson = & npm list -g --depth=0 --json 2>$null
            if ($npmJson) {
                $parsed = ($npmJson -join "`n") | ConvertFrom-Json
                if ($parsed -and $parsed.dependencies) {
                    foreach ($prop in $parsed.dependencies.PSObject.Properties) {
                        $ver = if ($prop.Value.version) { $prop.Value.version } else { "installed" }
                        $script:NpmCache[$prop.Name.ToLower()] = $ver
                    }
                }
            }
        } catch {}
    }

    # 3. Batch fetch VS Code extensions (1 fast process)
    if ($script:HasVsCode) {
        try {
            $exts = & $script:VsCodeCmd --list-extensions --show-versions 2>$null
            if ($exts) {
                foreach ($line in $exts) {
                    $t = $line.ToString().Trim()
                    if ($t -match '^([^@]+)@(.+)$') {
                        $script:VsCodeExtCache[$matches[1].ToLower()] = $matches[2]
                    } elseif ($t) {
                        $script:VsCodeExtCache[$t.ToLower()] = "installed"
                    }
                }
            }
        } catch {}
    }
}

function Get-ToolCheckResult {
    param($Tool)

    switch ($Tool.check_type) {
        "python" { return Test-RealPython }
        "visualstudio" { return Test-VisualStudio }
        "pip" {
            if (-not $script:HasPython) {
                return @{ Installed = $false; Version = "-"; Note = "Requires Python" }
            }
            $key = Normalize-PkgName $Tool.package_name
            if ($script:PipCache.ContainsKey($key)) {
                return @{ Installed = $true; Version = "v$($script:PipCache[$key])"; Note = "" }
            }
            return @{ Installed = $false; Version = "-"; Note = "" }
        }
        "npm_global" {
            if (-not $script:HasNode) {
                return @{ Installed = $false; Version = "-"; Note = "Requires Node.js" }
            }
            $key = $Tool.package_name.ToLower()
            if ($script:NpmCache.ContainsKey($key)) {
                return @{ Installed = $true; Version = "v$($script:NpmCache[$key])"; Note = "" }
            }
            return @{ Installed = $false; Version = "-"; Note = "" }
        }
        "vscode_ext" {
            if (-not $script:HasVsCode) {
                return @{ Installed = $false; Version = "-"; Note = "Requires VS Code" }
            }
            $key = $Tool.package_name.ToLower()
            if ($script:VsCodeExtCache.ContainsKey($key)) {
                return @{ Installed = $true; Version = "v$($script:VsCodeExtCache[$key])"; Note = "" }
            }
            return @{ Installed = $false; Version = "-"; Note = "" }
        }
        "cmd" {
            $cmd = Get-Command $Tool.command -ErrorAction SilentlyContinue
            if (-not $cmd) { return @{ Installed = $false; Version = "-"; Note = "" } }
            try {
                if ($Tool.args -and $Tool.args.Count -gt 0) {
                    $out = & $Tool.command @($Tool.args) 2>&1 | Where-Object { $_.ToString().Trim() -ne "" } | Select-Object -First 1
                    $verStr = if ($out) { $out.ToString().Trim() } else { "Installed" }
                    if ($verStr.Length -gt 44) { $verStr = $verStr.Substring(0, 44) + "..." }
                    return @{ Installed = $true; Version = $verStr; Note = "" }
                }
                return @{ Installed = $true; Version = "Installed"; Note = "" }
            } catch {
                return @{ Installed = $true; Version = "Installed"; Note = "" }
            }
        }
        "cmd_or_path" {
            $cmd = Get-Command $Tool.command -ErrorAction SilentlyContinue
            if ($cmd) {
                try {
                    if ($Tool.args -and $Tool.args.Count -gt 0) {
                        $out = & $Tool.command @($Tool.args) 2>&1 | Where-Object { $_.ToString().Trim() -ne "" } | Select-Object -First 1
                        $verStr = if ($out) { $out.ToString().Trim() } else { "Installed" }
                        if ($verStr.Length -gt 44) { $verStr = $verStr.Substring(0, 44) + "..." }
                        return @{ Installed = $true; Version = $verStr; Note = "" }
                    }
                    return @{ Installed = $true; Version = "Installed"; Note = "" }
                } catch {
                    return @{ Installed = $true; Version = "Installed"; Note = "" }
                }
            }
            if ($Tool.fallback_paths) {
                foreach ($fp in $Tool.fallback_paths) {
                    $expanded = Expand-EnvString $fp
                    if (Test-Path $expanded) {
                        return @{ Installed = $true; Version = "Local Install"; Note = "Not in PATH" }
                    }
                }
            }
            return @{ Installed = $false; Version = "-"; Note = "" }
        }
        default { return @{ Installed = $false; Version = "-"; Note = "" } }
    }
}

function Run-FullScan {
    Refresh-EnvPath
    Load-PackageCaches

    $results = @()
    $idx = 1
    foreach ($t in $script:AllTools) {
        $res = Get-ToolCheckResult -Tool $t
        $sizeVal = if ($null -ne $t.approx_size_mb) { [double]$t.approx_size_mb } else { 15.0 }
        $reqs = if ($t.requires) { @($t.requires) } else { @() }
        $results += [PSCustomObject]@{
            Index        = $idx
            Id           = $t.id
            Name         = $t.name
            Category     = $t.category
            CategoryFa   = $t.category_fa
            Description  = $t.description
            Installed    = [bool]$res.Installed
            Version      = $res.Version
            Note         = $res.Note
            Method       = $t.install_method
            Target       = $t.install_target
            ApproxSizeMB = $sizeVal
            SizeLabel    = (Format-SizeMB $sizeVal)
            Requires     = $reqs
        }
        $idx++
    }
    return $results
}

# ==============================================================================
# LIVE PACKAGE METADATA RESOLVER (PyPI / npm / Winget) FOR CONFIRMATION SCREEN
# ==============================================================================
function Get-PackageLiveMetadata {
    param(
        $ToolObj,
        [switch]$SkipNetwork
    )

    $estMB = if ($null -ne $ToolObj.ApproxSizeMB) { [double]$ToolObj.ApproxSizeMB } elseif ($null -ne $ToolObj.approx_size_mb) { [double]$ToolObj.approx_size_mb } else { 15.0 }
    $result = [PSCustomObject]@{
        SizeMB        = $estMB
        SizeSource    = "Est."
        LatestVersion = "Latest"
    }

    if ($SkipNetwork) { return $result }

    $cacheKey = "$($ToolObj.Id)_meta"
    if ($script:LiveMetaCache.ContainsKey($cacheKey)) {
        return $script:LiveMetaCache[$cacheKey]
    }

    $method = if ($ToolObj.Method) { $ToolObj.Method } else { $ToolObj.install_method }
    $target = if ($ToolObj.Target) { $ToolObj.Target } else { $ToolObj.install_target }

    try {
        if ($method -eq "pip") {
            $firstPkg = ($target -split '\s+')[0]
            $uri = "https://pypi.org/pypi/$firstPkg/json"
            $resp = Invoke-RestMethod -Uri $uri -TimeoutSec 2 -ErrorAction Stop
            if ($resp -and $resp.info -and $resp.info.version) {
                $result.LatestVersion = "v$($resp.info.version)"
            }
            if ($resp -and $resp.urls -and $resp.urls.Count -gt 0) {
                $whl = $resp.urls | Where-Object { $_.packagetype -eq "bdist_wheel" -and ($_.filename -match "win_amd64|none-any") } | Select-Object -First 1
                if (-not $whl) { $whl = $resp.urls | Select-Object -First 1 }
                if ($whl -and $whl.size -gt 0) {
                    $mb = [math]::Round(($whl.size / 1MB), 2)
                    if ($mb -gt 0.01) {
                        $result.SizeMB = $mb
                        $result.SizeSource = "PyPI"
                    }
                }
            }
        }
        elseif ($method -eq "npm") {
            $uri = "https://registry.npmjs.org/$target/latest"
            $resp = Invoke-RestMethod -Uri $uri -TimeoutSec 2 -ErrorAction Stop
            if ($resp -and $resp.version) {
                $result.LatestVersion = "v$($resp.version)"
            }
            if ($resp -and $resp.dist -and $resp.dist.unpackedSize -gt 0) {
                $mb = [math]::Round(($resp.dist.unpackedSize / 1MB), 2)
                if ($mb -gt 0.01) {
                    $result.SizeMB = $mb
                    $result.SizeSource = "npm"
                }
            }
        }
        elseif ($method -eq "winget" -and $script:HasWinget) {
            # Fast winget show check (capped to avoid long stalls)
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = "winget"
            $psi.Arguments = "show --id `"$target`" --exact --accept-source-agreements"
            $psi.RedirectStandardOutput = $true
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
            $p = New-Object System.Diagnostics.Process
            $p.StartInfo = $psi
            [void]$p.Start()
            if ($p.WaitForExit(3500)) {
                $txt = $p.StandardOutput.ReadToEnd()
                if ($txt -match '(?m)^Version:\s*(.+)$') {
                    $result.LatestVersion = $matches[1].Trim()
                }
                if ($txt -match '(?m)^\s*Installer Url:\s*(https?://\S+)') {
                    $dlUrl = $matches[1].Trim()
                    try {
                        $req = [System.Net.HttpWebRequest]::Create($dlUrl)
                        $req.Method = "HEAD"
                        $req.Timeout = 2000
                        $req.AllowAutoRedirect = $true
                        $hResp = $req.GetResponse()
                        if ($hResp.ContentLength -gt 0) {
                            $result.SizeMB = [math]::Round(($hResp.ContentLength / 1MB), 2)
                            $result.SizeSource = "Live"
                        }
                        $hResp.Close()
                    } catch {}
                }
            } else {
                try { $p.Kill() } catch {}
            }
        }
    } catch {}

    $script:LiveMetaCache[$cacheKey] = $result
    return $result
}

# ==============================================================================
# SMART INSTALL PLAN & DEPENDENCY AUTO-RESOLVER
# ==============================================================================
function Resolve-InstallPlan {
    param(
        [string[]]$ToolIds,
        $CurrentScan = $null,
        [ValidateSet("install", "upgrade", "uninstall")]
        [string]$Action = "install",
        [switch]$FetchLiveMeta
    )

    if (-not $CurrentScan) { $CurrentScan = Run-FullScan }
    $scanMap = @{}
    foreach ($item in $CurrentScan) { $scanMap[$item.Id] = $item }

    $planMap = [ordered]@{}

    function Add-ToPlan {
        param([string]$Id, [bool]$IsAutoDep)
        if (-not $scanMap.ContainsKey($Id)) { return }
        $obj = $scanMap[$Id]

        if ($Action -eq "install") {
            # First resolve parent requirements recursively
            foreach ($reqId in $obj.Requires) {
                if ($scanMap.ContainsKey($reqId) -and (-not $scanMap[$reqId].Installed)) {
                    Add-ToPlan -Id $reqId -IsAutoDep $true
                }
            }
            if ($obj.Installed) { return }
        }

        if (-not $planMap.Contains($Id)) {
            $planMap[$Id] = [PSCustomObject]@{
                Tool      = $obj
                IsAutoDep = $IsAutoDep
            }
        }
    }

    foreach ($id in ($ToolIds | Select-Object -Unique)) {
        Add-ToPlan -Id $id -IsAutoDep $false
    }

    # Build final enriched plan with size metadata
    $items = @()
    $totalMB = 0.0
    $fetchCount = 0
    foreach ($entry in $planMap.Values) {
        $t = $entry.Tool
        $skipNet = (-not $FetchLiveMeta) -or ($Action -eq "uninstall") -or ($fetchCount -ge 12)
        $meta = Get-PackageLiveMetadata -ToolObj $t -SkipNetwork:$skipNet
        if (-not $skipNet) { $fetchCount++ }
        $sz = [double]$meta.SizeMB
        if ($Action -ne "uninstall") { $totalMB += $sz }

        $items += [PSCustomObject]@{
            Index         = $t.Index
            Id            = $t.Id
            Name          = $t.Name
            Category      = $t.Category
            CategoryFa    = $t.CategoryFa
            Method        = $t.Method
            Target        = $t.Target
            Installed     = $t.Installed
            CurrentVer    = $t.Version
            LatestVer     = $meta.LatestVersion
            SizeMB        = $sz
            SizeLabel     = (Format-SizeMB $sz)
            SizeSource    = $meta.SizeSource
            IsAutoDep     = $entry.IsAutoDep
        }
    }

    return [PSCustomObject]@{
        Action         = $Action
        Items          = $items
        Count          = $items.Count
        TotalSizeMB    = [math]::Round($totalMB, 2)
        TotalSizeLabel = (Format-SizeMB $totalMB)
    }
}

# ==============================================================================
# LIVE STREAMING PROCESS ENGINE WITH REAL-TIME DOWNLOAD BAR (%, MB, SPEED, ETA)
# ==============================================================================
function Format-TimeSpanShort {
    param([double]$Seconds)
    if ($Seconds -lt 0 -or [double]::IsNaN($Seconds) -or [double]::IsInfinity($Seconds)) { return "--:--" }
    $ts = [TimeSpan]::FromSeconds([math]::Floor($Seconds))
    if ($ts.TotalHours -ge 1) {
        return ("{0:00}:{1:00}:{2:00}" -f [int]$ts.TotalHours, $ts.Minutes, $ts.Seconds)
    }
    return ("{0:00}:{1:00}" -f $ts.Minutes, $ts.Seconds)
}

function Build-ProgressBarText {
    param([double]$Percent, [int]$Width = 30)
    $p = [math]::Max(0.0, [math]::Min(100.0, $Percent))
    $filled = [int][math]::Round(($p / 100.0) * $Width)
    $empty = $Width - $filled
    return ("█" * $filled) + ("░" * $empty)
}

function Draw-LiveTransferCard {
    param(
        [string]$ToolName,
        [string]$Method,
        [string]$Action,
        [string]$Stage,
        [double]$Percent,
        [bool]$Indeterminate,
        [double]$DownloadedMB,
        [double]$TotalMB,
        [double]$SpeedMBs,
        [double]$EtaSec,
        [double]$ElapsedSec,
        [string]$LastLine,
        [int]$BatchIndex,
        [int]$BatchTotal,
        [int]$SpinnerFrame,
        [bool]$FirstDraw
    )

    $e = $script:ESC
    $spinChars = @("⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏")
    $spin = $spinChars[$SpinnerFrame % $spinChars.Count]
    $w = 88

    # Move cursor up 9 lines on redraw to update smoothly in place!
    if (-not $FirstDraw -and $script:AnsiEnabled) {
        [Console]::Write("$e[9A")
    } elseif (-not $FirstDraw) {
        try {
            $curTop = [Console]::CursorTop
            if ($curTop -ge 9) { [Console]::SetCursorPosition(0, $curTop - 9) }
        } catch {}
    }

    $cCyan   = if ($script:AnsiEnabled) { "$e[38;5;39m" } else { "" }
    $cGreen  = if ($script:AnsiEnabled) { "$e[38;5;48m" } else { "" }
    $cYellow = if ($script:AnsiEnabled) { "$e[38;5;220m" } else { "" }
    $cGray   = if ($script:AnsiEnabled) { "$e[38;5;244m" } else { "" }
    $cWhite  = if ($script:AnsiEnabled) { "$e[97m" } else { "" }
    $cBold   = if ($script:AnsiEnabled) { "$e[1m" } else { "" }
    $cReset  = if ($script:AnsiEnabled) { "$e[0m" } else { "" }

    function Pad-Inner([string]$s, [int]$maxLen) {
        $clean = $s -replace '[\r\n\t]+', ' '
        if ($clean.Length -gt $maxLen) { $clean = $clean.Substring(0, $maxLen - 3) + "..." }
        return $clean.PadRight($maxLen)
    }

    # Overall batch line
    $batchPct = if ($BatchTotal -gt 0) { [math]::Round((($BatchIndex - 1 + ($Percent / 100.0)) / $BatchTotal) * 100.0, 1) } else { $Percent }
    $batchBar = Build-ProgressBarText -Percent $batchPct -Width 24
    $headerRight = "Item $BatchIndex / $BatchTotal  ($batchPct%)"

    # Current item bar
    if ($Indeterminate -and $Percent -le 0) {
        $barWidth = 36
        $pos = $SpinnerFrame % ($barWidth - 6)
        $barStr = ("░" * $pos) + ("██████") + ("░" * ($barWidth - 6 - $pos))
        $pctText = "  ...  "
    } else {
        $barStr = Build-ProgressBarText -Percent $Percent -Width 36
        $pctText = ("{0,5:N1}%" -f $Percent)
    }

    $dlStr = if ($DownloadedMB -gt 0 -and $TotalMB -gt 0) {
        "$(Format-SizeMB $DownloadedMB) / $(Format-SizeMB $TotalMB)"
    } elseif ($TotalMB -gt 0) {
        "Est. Total: $(Format-SizeMB $TotalMB)"
    } else {
        "Calculating size..."
    }

    $spdStr = if ($SpeedMBs -gt 0.01) { ("{0:N2} MB/s" -f $SpeedMBs) } else { "-- MB/s" }
    $etaStr = if ($EtaSec -gt 0 -and $Percent -gt 1 -and $Percent -lt 100) { Format-TimeSpanShort $EtaSec } else { "--:--" }
    $elapStr = Format-TimeSpanShort $ElapsedSec

    $line1 = " $spin $($Action.ToUpper()): $ToolName  [$Method]   |   Stage: $Stage"
    $line2 = " Overall Queue : [$batchBar]  $headerRight"
    $line3 = " Download Bar  : [$barStr]  $pctText"
    $line4 = " Size: $dlStr   |   Speed: $spdStr   |   ETA: $etaStr   |   Time: $elapStr"
    $line5 = " Log : $LastLine"

    $topBorder = "╔" + ("═" * $w) + "╗"
    $midBorder = "╠" + ("═" * $w) + "╣"
    $sepBorder = "╟" + ("─" * $w) + "╢"
    $botBorder = "╚" + ("═" * $w) + "╝"

    $out = New-Object System.Text.StringBuilder
    [void]$out.AppendLine("$cCyan$topBorder$cReset")
    [void]$out.AppendLine("$cCyan║$cReset$cBold$cWhite$(Pad-Inner $line1 $w)$cReset$cCyan║$cReset")
    [void]$out.AppendLine("$cCyan$midBorder$cReset")
    [void]$out.AppendLine("$cCyan║$cReset$cGray$(Pad-Inner $line2 $w)$cReset$cCyan║$cReset")
    [void]$out.AppendLine("$cCyan║$cReset$cGreen$(Pad-Inner $line3 $w)$cReset$cCyan║$cReset")
    [void]$out.AppendLine("$cCyan║$cReset$cYellow$(Pad-Inner $line4 $w)$cReset$cCyan║$cReset")
    [void]$out.AppendLine("$cCyan$sepBorder$cReset")
    [void]$out.AppendLine("$cCyan║$cReset$cGray$(Pad-Inner $line5 $w)$cReset$cCyan║$cReset")
    [void]$out.AppendLine("$cCyan$botBorder$cReset")

    [Console]::Write($out.ToString())
}

function Invoke-LiveProcess {
    param(
        [string]$FileName,
        [string]$Arguments,
        [string]$ToolName,
        [string]$Method,
        [string]$Action = "install",
        [double]$KnownSizeMB = 0,
        [switch]$LiveUi,
        [int]$BatchIndex = 1,
        [int]$BatchTotal = 1
    )

    $logLines = New-Object System.Collections.Generic.List[string]
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $FileName
    $psi.Arguments = $Arguments
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding  = [System.Text.Encoding]::UTF8

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $stage = "Connecting..."
    $percent = 0.0
    $indeterminate = $true
    $dlMB = 0.0
    $totalMB = $KnownSizeMB
    $speedMBs = 0.0
    $etaSec = -1.0
    $lastCleanLine = "Launching $FileName..."
    $dlStartSec = -1.0
    $frame = 0
    $firstDraw = $true

    try {
        [void]$proc.Start()
    } catch {
        return [PSCustomObject]@{
            ExitCode = 1
            Log      = "Failed to start $FileName : $($_.Exception.Message)"
        }
    }

    $outBuf = New-Object byte[] 512
    $errBuf = New-Object byte[] 512
    $outTask = $proc.StandardOutput.BaseStream.ReadAsync($outBuf, 0, $outBuf.Length)
    $errTask = $proc.StandardError.BaseStream.ReadAsync($errBuf, 0, $errBuf.Length)
    $partialLine = ""

    function Process-ChunkText {
        param([string]$Text)
        $script:partialLine += $Text
        $segments = $script:partialLine -split '[\r\n]+'
        if ($script:partialLine -notmatch '[\r\n]$') {
            $script:partialLine = $segments[$segments.Count - 1]
            if ($segments.Count -gt 1) {
                $segments = $segments[0..($segments.Count - 2)]
            } else {
                $segments = @()
            }
        } else {
            $script:partialLine = ""
        }

        foreach ($rawSeg in $segments) {
            # Strip ANSI codes & control chars from installer output
            $clean = ($rawSeg -replace '\x1b\[[0-9;?]*[A-Za-z]', '').Trim()
            if (-not $clean) { continue }
            if ($clean -match '^[\-\|\\/\s\.\u2580-\u259F]+$') { continue }

            $script:lastCleanLine = $clean
            if ($logLines.Count -lt 400) { $logLines.Add($clean) }

            # --- Stage detection ---
            if ($clean -match '(?i)Downloading|Fetching') { $script:stage = "Downloading" }
            elseif ($clean -match '(?i)Collecting|Resolving') { $script:stage = "Resolving" }
            elseif ($clean -match '(?i)verified installer hash|Verifying') { $script:stage = "Verified"; $script:percent = [math]::Max($script:percent, 80.0); $script:indeterminate = $false }
            elseif ($clean -match '(?i)Building wheel') { $script:stage = "Building Wheel"; $script:percent = [math]::Max($script:percent, 75.0); $script:indeterminate = $false }
            elseif ($clean -match '(?i)Starting package install|Installing collected|Installing extension|Extracting|added \d+ packages') {
                $script:stage = "Installing"
                $script:percent = [math]::Max($script:percent, 88.0)
                $script:indeterminate = $false
            }
            elseif ($clean -match '(?i)Successfully installed|was successfully installed|already installed') {
                $script:stage = "Completed"
                $script:percent = 100.0
                $script:indeterminate = $false
            }

            # --- Winget / generic size progress: "12.4 MB / 48.2 MB" ---
            if ($clean -match '([\d\.]+)\s*(B|KB|KiB|MB|MiB|GB|GiB)\s*/\s*([\d\.]+)\s*(B|KB|KiB|MB|MiB|GB|GiB)') {
                $dVal = Convert-ToMB ([double]$matches[1]) $matches[2]
                $tVal = Convert-ToMB ([double]$matches[3]) $matches[4]
                if ($tVal -gt 0) {
                    if ($script:dlStartSec -lt 0) { $script:dlStartSec = $sw.Elapsed.TotalSeconds }
                    $script:dlMB = $dVal
                    $script:totalMB = $tVal
                    $script:percent = [math]::Min(99.5, [math]::Round(($dVal / $tVal) * 100.0, 1))
                    $script:indeterminate = $false
                    $script:stage = "Downloading"
                    $dlDt = $sw.Elapsed.TotalSeconds - $script:dlStartSec
                    if ($dlDt -gt 0.4 -and $dVal -gt 0) {
                        $script:speedMBs = $dVal / $dlDt
                        if ($script:speedMBs -gt 0.01) {
                            $script:etaSec = ($tVal - $dVal) / $script:speedMBs
                        }
                    }
                }
            }
            # --- Pip modern progress: "12.3/15.8 MB 3.4 MB/s" ---
            elseif ($clean -match '([\d\.]+)\s*/\s*([\d\.]+)\s*(kB|KB|MB|GB)(?:\s+([\d\.]+)\s*(kB|KB|MB|GB)/s)?') {
                $dVal = Convert-ToMB ([double]$matches[1]) $matches[3]
                $tVal = Convert-ToMB ([double]$matches[2]) $matches[3]
                if ($tVal -gt 0) {
                    $script:dlMB = $dVal
                    $script:totalMB = $tVal
                    $script:percent = [math]::Min(95.0, [math]::Round(($dVal / $tVal) * 90.0, 1))
                    $script:indeterminate = $false
                    $script:stage = "Downloading"
                    if ($matches[4] -and $matches[5]) {
                        $script:speedMBs = Convert-ToMB ([double]$matches[4]) $matches[5]
                        if ($script:speedMBs -gt 0.01) {
                            $script:etaSec = ($tVal - $dVal) / $script:speedMBs
                        }
                    }
                }
            }
            # --- Pip file size header: "Downloading pkg.whl (15.8 MB)" ---
            elseif ($clean -match 'Downloading\s+\S+\s+\(([\d\.]+)\s*(bytes|kB|KB|MB|GB)\)') {
                $tVal = Convert-ToMB ([double]$matches[1]) $matches[2]
                if ($tVal -gt 0) {
                    $script:totalMB = $tVal
                    $script:stage = "Downloading"
                }
            }
            # --- Standalone percentage: "64%" ---
            elseif ($clean -match '(\d{1,3})\s*%') {
                $pVal = [double]$matches[1]
                if ($pVal -ge 0 -and $pVal -le 100) {
                    $script:percent = $pVal
                    $script:indeterminate = $false
                }
            }
        }
    }

    $script:partialLine = ""
    $script:stage = $stage
    $script:percent = $percent
    $script:indeterminate = $indeterminate
    $script:dlMB = $dlMB
    $script:totalMB = $totalMB
    $script:speedMBs = $speedMBs
    $script:etaSec = $etaSec
    $script:lastCleanLine = $lastCleanLine
    $script:dlStartSec = $dlStartSec

    $lastDrawMs = -500

    while ((-not $proc.HasExited) -or ($outTask -and $outTask.IsCompleted) -or ($errTask -and $errTask.IsCompleted)) {
        $hadData = $false

        if ($outTask -and $outTask.IsCompleted) {
            $n = 0
            try { $n = $outTask.Result } catch { $n = 0 }
            if ($n -gt 0) {
                $hadData = $true
                $txt = [System.Text.Encoding]::UTF8.GetString($outBuf, 0, $n)
                Process-ChunkText -Text $txt
                $outTask = $proc.StandardOutput.BaseStream.ReadAsync($outBuf, 0, $outBuf.Length)
            } else {
                $outTask = $null
            }
        }

        if ($errTask -and $errTask.IsCompleted) {
            $n2 = 0
            try { $n2 = $errTask.Result } catch { $n2 = 0 }
            if ($n2 -gt 0) {
                $hadData = $true
                $txt2 = [System.Text.Encoding]::UTF8.GetString($errBuf, 0, $n2)
                Process-ChunkText -Text $txt2
                $errTask = $proc.StandardError.BaseStream.ReadAsync($errBuf, 0, $errBuf.Length)
            } else {
                $errTask = $null
            }
        }

        if ($LiveUi -and (($sw.ElapsedMilliseconds - $lastDrawMs) -ge 120)) {
            Draw-LiveTransferCard -ToolName $ToolName -Method $Method -Action $Action `
                -Stage $script:stage -Percent $script:percent -Indeterminate $script:indeterminate `
                -DownloadedMB $script:dlMB -TotalMB $script:totalMB -SpeedMBs $script:speedMBs `
                -EtaSec $script:etaSec -ElapsedSec $sw.Elapsed.TotalSeconds `
                -LastLine $script:lastCleanLine -BatchIndex $BatchIndex -BatchTotal $BatchTotal `
                -SpinnerFrame $frame -FirstDraw $firstDraw
            $firstDraw = $false
            $frame++
            $lastDrawMs = $sw.ElapsedMilliseconds

            # Also update native PowerShell progress indicator
            $pctInt = [int][math]::Max(0, [math]::Min(100, $script:percent))
            Write-Progress -Activity "$($Action.ToUpper()): $ToolName ($BatchIndex/$BatchTotal)" `
                -Status "$($script:stage) | $(Format-SizeMB $script:dlMB) / $(Format-SizeMB $script:totalMB)" `
                -PercentComplete $pctInt
        }

        if ($proc.HasExited -and ($null -eq $outTask) -and ($null -eq $errTask)) { break }
        if (-not $hadData) { Start-Sleep -Milliseconds 50 }
    }

    if ($script:partialLine) { Process-ChunkText -Text "`n" }
    $proc.WaitForExit()
    $exitCode = $proc.ExitCode
    $sw.Stop()

    if ($LiveUi) {
        $finalStage = if ($exitCode -eq 0) { "DONE (Success)" } else { "FAILED (Exit $exitCode)" }
        $finalPct = if ($exitCode -eq 0) { 100.0 } else { $script:percent }
        $finalDl = if ($exitCode -eq 0 -and $script:totalMB -gt 0) { $script:totalMB } else { $script:dlMB }
        Draw-LiveTransferCard -ToolName $ToolName -Method $Method -Action $Action `
            -Stage $finalStage -Percent $finalPct -Indeterminate $false `
            -DownloadedMB $finalDl -TotalMB $script:totalMB -SpeedMBs $script:speedMBs `
            -EtaSec 0 -ElapsedSec $sw.Elapsed.TotalSeconds `
            -LastLine $script:lastCleanLine -BatchIndex $BatchIndex -BatchTotal $BatchTotal `
            -SpinnerFrame $frame -FirstDraw $firstDraw
        Write-Progress -Activity "Completed" -Completed
    }

    return [PSCustomObject]@{
        ExitCode = $exitCode
        Elapsed  = [math]::Round($sw.Elapsed.TotalSeconds, 1)
        Log      = ($logLines -join "`n")
    }
}

function Invoke-ToolAction {
    param(
        [string]$ToolId,
        [ValidateSet("install", "upgrade", "uninstall")]
        [string]$Action = "install",
        [double]$KnownSizeMB = 0,
        [switch]$LiveUi,
        [int]$BatchIndex = 1,
        [int]$BatchTotal = 1
    )

    $tool = $script:AllTools | Where-Object { $_.id -eq $ToolId } | Select-Object -First 1
    if (-not $tool) {
        return [PSCustomObject]@{ Success = $false; ExitCode = -1; ToolId = $ToolId; Name = $ToolId; Action = $Action; Log = "Tool ID not found: $ToolId" }
    }

    $method = $tool.install_method
    $target = $tool.install_target
    if ($KnownSizeMB -le 0 -and $tool.approx_size_mb) { $KnownSizeMB = [double]$tool.approx_size_mb }

    $fileToRun = ""
    $argsToRun = ""
    $errMsg = ""

    switch ($method) {
        "winget" {
            if (-not $script:HasWinget) {
                $errMsg = "ERROR: 'winget' is not installed. Please install 'App Installer' from Microsoft Store."
            } else {
                $fileToRun = "winget"
                if ($Action -eq "install") {
                    $argsToRun = "install --id `"$target`" --exact --accept-package-agreements --accept-source-agreements"
                } elseif ($Action -eq "upgrade") {
                    $argsToRun = "upgrade --id `"$target`" --exact --accept-package-agreements --accept-source-agreements"
                } else {
                    $argsToRun = "uninstall --id `"$target`" --exact"
                }
            }
        }
        "pip" {
            if (-not $script:HasPython) {
                $errMsg = "ERROR: Python is not installed yet! Install Python 3 first."
            } else {
                $fileToRun = $script:PythonBin
                $prefix = if ($script:PythonBin -eq "py") { "-3 -m pip" } else { "-m pip" }
                if ($Action -eq "uninstall") {
                    $argsToRun = "$prefix uninstall -y $target"
                } else {
                    $argsToRun = "$prefix install --upgrade --progress-bar ascii $target"
                }
            }
        }
        "python_ensurepip" {
            if (-not $script:HasPython) {
                $errMsg = "ERROR: Python is not installed yet!"
            } else {
                $fileToRun = $script:PythonBin
                $argsToRun = if ($script:PythonBin -eq "py") { "-3 -m ensurepip --upgrade" } else { "-m ensurepip --upgrade" }
            }
        }
        "npm" {
            if (-not $script:HasNode) {
                $errMsg = "ERROR: Node.js is not installed yet! Install Node.js first."
            } else {
                $fileToRun = "cmd.exe"
                if ($Action -eq "uninstall") {
                    $argsToRun = "/c npm uninstall -g $target"
                } elseif ($Action -eq "upgrade") {
                    $argsToRun = "/c npm install -g $target@latest"
                } else {
                    $argsToRun = "/c npm install -g $target"
                }
            }
        }
        "composer" {
            if (-not $script:HasComposer) {
                $errMsg = "ERROR: Composer/PHP is not installed yet! Install PHP & Composer first."
            } else {
                $fileToRun = "cmd.exe"
                if ($Action -eq "uninstall") {
                    $argsToRun = "/c composer global remove $target"
                } else {
                    $argsToRun = "/c composer global require $target"
                }
            }
        }
        "vscode_ext" {
            if (-not $script:HasVsCode) {
                $errMsg = "ERROR: VS Code is not installed yet! Install Visual Studio Code first."
            } else {
                $fileToRun = "cmd.exe"
                if ($Action -eq "uninstall") {
                    $argsToRun = "/c `"$($script:VsCodeCmd)`" --uninstall-extension $target"
                } else {
                    $argsToRun = "/c `"$($script:VsCodeCmd)`" --install-extension $target --force"
                }
            }
        }
        default {
            $errMsg = "Unsupported install method: $method"
        }
    }

    if ($errMsg) {
        return [PSCustomObject]@{ Success = $false; ExitCode = 1; ToolId = $ToolId; Name = $tool.name; Action = $Action; Log = $errMsg }
    }

    $procRes = Invoke-LiveProcess -FileName $fileToRun -Arguments $argsToRun `
        -ToolName $tool.name -Method $method -Action $Action `
        -KnownSizeMB $KnownSizeMB -LiveUi:$LiveUi `
        -BatchIndex $BatchIndex -BatchTotal $BatchTotal

    Refresh-EnvPath
    if ($ToolId -in @("python", "nodejs", "vscode", "php", "composer")) {
        Load-PackageCaches
    }

    $ok = ($procRes.ExitCode -eq 0)
    $header = "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] $($Action.ToUpper()) $($tool.name) ($method) -> ExitCode=$($procRes.ExitCode) ($($procRes.Elapsed)s)"
    $fullLog = "$header`n$($procRes.Log)"

    # Append to session log file
    try {
        $logFile = Join-Path $script:LogsDir ("session_" + (Get-Date -Format "yyyyMMdd") + ".log")
        [System.IO.File]::AppendAllText($logFile, "$fullLog`n============================================================`n", [System.Text.Encoding]::UTF8)
    } catch {}

    return [PSCustomObject]@{
        Success  = $ok
        ExitCode = $procRes.ExitCode
        ToolId   = $ToolId
        Name     = $tool.name
        Action   = $Action
        Log      = $fullLog
    }
}

function Invoke-BatchInstall {
    param(
        [string[]]$ToolIds,
        [switch]$LiveUi,
        $PreResolvedPlan = $null
    )

    $plan = if ($PreResolvedPlan) { $PreResolvedPlan } else { Resolve-InstallPlan -ToolIds $ToolIds -Action "install" }
    $items = @($plan.Items)

    $allLogs = New-Object System.Collections.Generic.List[string]
    $installedNow = 0
    $failed = 0
    $idx = 1

    foreach ($item in $items) {
        if ($LiveUi) { Write-Host "" }
        $res = Invoke-ToolAction -ToolId $item.Id -Action "install" `
            -KnownSizeMB $item.SizeMB -LiveUi:$LiveUi `
            -BatchIndex $idx -BatchTotal $items.Count
        $allLogs.Add($res.Log)
        $allLogs.Add("------------------------------------------------------------")
        if ($res.Success) { $installedNow++ } else { $failed++ }
        $idx++
    }

    return [PSCustomObject]@{
        InstalledCount = $installedNow
        SkippedCount   = 0
        FailedCount    = $failed
        Log            = ($allLogs -join "`n")
    }
}

# ==============================================================================
# SYSTEM DOCTOR & DIAGNOSTICS
# ==============================================================================
function Get-SystemDiagnostics {
    Refresh-EnvPath

    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction SilentlyContinue

    $ramTotal = if ($os) { [math]::Round($os.TotalVisibleMemorySize / 1MB, 1) } else { 0 }
    $ramFree = if ($os) { [math]::Round($os.FreePhysicalMemory / 1MB, 1) } else { 0 }
    $ramUsedPct = if ($ramTotal -gt 0) { [math]::Round((($ramTotal - $ramFree) / $ramTotal) * 100) } else { 0 }

    $diskTotal = if ($disk) { [math]::Round($disk.Size / 1GB, 1) } else { 0 }
    $diskFree = if ($disk) { [math]::Round($disk.FreeSpace / 1GB, 1) } else { 0 }
    $diskUsedPct = if ($diskTotal -gt 0) { [math]::Round((($diskTotal - $diskFree) / $diskTotal) * 100) } else { 0 }

    $isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $psVer = $PSVersionTable.PSVersion.ToString()
    $execPolicy = (Get-ExecutionPolicy).ToString()

    $netOk = $false
    $pingMs = -1
    try {
        $swNet = [System.Diagnostics.Stopwatch]::StartNew()
        $tcp = New-Object System.Net.Sockets.TcpClient
        $ar = $tcp.BeginConnect("1.1.1.1", 443, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(1500, $false)) {
            $tcp.EndConnect($ar)
            $netOk = $true
            $pingMs = [int]$swNet.ElapsedMilliseconds
        }
        $tcp.Close()
    } catch {}

    $wingetVer = ""
    $wingetOk = $false
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        $wingetOk = $true
        $wingetVer = (& winget --version 2>$null | Select-Object -First 1)
    }

    $gitInstalled = $null -ne (Get-Command git -ErrorAction SilentlyContinue)
    $gitName = ""
    $gitEmail = ""
    if ($gitInstalled) {
        $gitName = (& git config --global user.name 2>$null)
        $gitEmail = (& git config --global user.email 2>$null)
    }

    $rawPathEntries = ($env:Path -split ';') | Where-Object { $_.Trim() -ne "" }
    $seen = @{}
    $duplicates = 0
    $brokenPaths = @()
    foreach ($p in $rawPathEntries) {
        $clean = $p.Trim().TrimEnd('\').ToLower()
        if ($seen.ContainsKey($clean)) { $duplicates++ }
        else {
            $seen[$clean] = $true
            if (-not (Test-Path $p.Trim())) { $brokenPaths += $p.Trim() }
        }
    }

    $checks = @(
        [PSCustomObject]@{
            Title = "اتصال به اینترنت"; TitleEn = "Internet Connectivity"
            Status = if ($netOk) { "ok" } else { "error" }
            Value = if ($netOk) { "Online (${pingMs}ms)" } else { "Offline" }
            Advice = if ($netOk) { "آماده دانلود و نصب بسته‌ها از مخازن رسمی" } else { "برای نصب ابزارها اتصال اینترنت را بررسی کنید" }
        },
        [PSCustomObject]@{
            Title = "مدیر بسته Winget"; TitleEn = "Winget Package Manager"
            Status = if ($wingetOk) { "ok" } else { "error" }
            Value = if ($wingetOk) { "$wingetVer" } else { "Not Installed" }
            Advice = if ($wingetOk) { "فعال و آماده نصب خودکار نرم‌افزارهای ویندوز" } else { "از Microsoft Store برنامه App Installer را نصب یا آپدیت کنید" }
        },
        [PSCustomObject]@{
            Title = "دسترسی ادمین"; TitleEn = "Administrator Privileges"
            Status = if ($isAdmin) { "ok" } else { "warn" }
            Value = if ($isAdmin) { "Elevated (Admin)" } else { "Standard User" }
            Advice = if ($isAdmin) { "امکان نصب بدون محدودیت تمام ابزارهای سیستمی" } else { "برای Docker یا MySQL بهتر است با Run as Administrator اجرا کنید" }
        },
        [PSCustomObject]@{
            Title = "هویت Git"; TitleEn = "Git Global Identity"
            Status = if (-not $gitInstalled) { "warn" } elseif ($gitName -and $gitEmail) { "ok" } else { "warn" }
            Value = if (-not $gitInstalled) { "Git not installed" } elseif ($gitName -and $gitEmail) { "$gitName <$gitEmail>" } else { "Not Configured" }
            Advice = if (-not $gitInstalled) { "ابتدا Git را نصب کنید" } elseif ($gitName -and $gitEmail) { "هویت کامیت‌ها به درستی ثبت شده است" } else { "از منوی Dev Quick Tools [T] هویت گیت را تنظیم کنید" }
        },
        [PSCustomObject]@{
            Title = "سلامت متغیر PATH"; TitleEn = "Windows PATH Hygiene"
            Status = if ($brokenPaths.Count -eq 0 -and $duplicates -le 2) { "ok" } else { "warn" }
            Value = "$($rawPathEntries.Count) entries ($($brokenPaths.Count) broken, $duplicates dup)"
            Advice = if ($brokenPaths.Count -eq 0) { "تمام مسیرهای PATH معتبر هستند" } else { "برخی مسیرهای حذف‌شده هنوز در PATH باقی مانده‌اند" }
        },
        [PSCustomObject]@{
            Title = "سیاست اجرای PowerShell"; TitleEn = "PowerShell Execution Policy"
            Status = if ($execPolicy -eq "Restricted") { "warn" } else { "ok" }
            Value = "$execPolicy (PS v$psVer)"
            Advice = if ($execPolicy -eq "Restricted") { "برای فعال‌سازی venv پایتون بهتر است RemoteSigned باشد" } else { "اجرای اسکریپت‌های توسعه بدون مانع انجام می‌شود" }
        },
        [PSCustomObject]@{
            Title = "فضای آزاد درایو C:"; TitleEn = "System Drive (C:) Space"
            Status = if ($diskFree -ge 15) { "ok" } elseif ($diskFree -ge 6) { "warn" } else { "error" }
            Value = "$diskFree GB free / $diskTotal GB"
            Advice = if ($diskFree -ge 15) { "فضای کافی برای نصب SDKها و کتابخانه‌ها وجود دارد" } else { "فضای درایو C کم است؛ پیش از نصب ابزارهای سنگین فضا خالی کنید" }
        }
    )

    return [PSCustomObject]@{
        ComputerName = $env:COMPUTERNAME
        UserName     = $env:USERNAME
        OsName       = if ($os) { $os.Caption.Trim() } else { "Windows" }
        OsBuild      = if ($os) { $os.BuildNumber } else { "-" }
        CpuName      = if ($cpu) { $cpu.Name.Trim() } else { "Unknown CPU" }
        CpuCores     = if ($cpu) { $cpu.NumberOfLogicalProcessors } else { 0 }
        RamTotalGb   = $ramTotal
        RamFreeGb    = $ramFree
        RamUsedPct   = $ramUsedPct
        DiskTotalGb  = $diskTotal
        DiskFreeGb   = $diskFree
        DiskUsedPct  = $diskUsedPct
        PsVersion    = $psVer
        IsAdmin      = $isAdmin
        WingetOk     = $wingetOk
        ScanTime     = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        Checks       = $checks
        BrokenPaths  = @($brokenPaths | Select-Object -First 8)
    }
}

# ==============================================================================
# SMART PROJECT AUTO-SCANNER (Detects requirements from any project folder)
# ==============================================================================
function Scan-ProjectFolder {
    param([string]$FolderPath)

    $cleanPath = if ($FolderPath) { $FolderPath.Trim().Trim('"') } else { "" }
    if (-not $cleanPath -or -not (Test-Path -Path $cleanPath -PathType Container)) {
        return [PSCustomObject]@{ Success = $false; Error = "مسیر پوشه معتبر نیست یا پیدا نشد: $cleanPath" }
    }

    $detectedMap = @{}
    $detectedFiles = New-Object System.Collections.Generic.List[string]

    function Add-Req {
        param([string]$Id, [string]$Reason)
        if (-not $detectedMap.ContainsKey($Id)) { $detectedMap[$Id] = $Reason }
    }

    if (Test-Path (Join-Path $cleanPath ".git")) { $detectedFiles.Add(".git"); Add-Req "git" "Git repository detected" }
    if ((Test-Path (Join-Path $cleanPath "Dockerfile")) -or (Test-Path (Join-Path $cleanPath "docker-compose.yml")) -or (Test-Path (Join-Path $cleanPath "docker-compose.yaml"))) {
        $detectedFiles.Add("Docker"); Add-Req "docker" "Dockerfile / compose detected"
    }

    $pkgJsonPath = Join-Path $cleanPath "package.json"
    if (Test-Path $pkgJsonPath) {
        $detectedFiles.Add("package.json")
        Add-Req "nodejs" "Node.js project (package.json)"
        Add-Req "npm" "Install package.json dependencies"
        try {
            $pkg = [System.IO.File]::ReadAllText($pkgJsonPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
            $depNames = @()
            if ($pkg.dependencies) { $depNames += $pkg.dependencies.PSObject.Properties.Name }
            if ($pkg.devDependencies) { $depNames += $pkg.devDependencies.PSObject.Properties.Name }
            foreach ($d in $depNames) {
                $dl = $d.ToLower()
                if ($dl -eq "typescript") { Add-Req "typescript" "TypeScript in package.json" }
                if ($dl -eq "vite") { Add-Req "vite" "Vite in package.json" }
                if ($dl -eq "tailwindcss") { Add-Req "tailwindcss" "Tailwind CSS in package.json" }
                if ($dl -eq "next") { Add-Req "nextjs_cli" "Next.js in package.json" }
                if ($dl -eq "nuxt") { Add-Req "nuxt_cli" "Nuxt in package.json" }
                if ($dl -eq "vue") { Add-Req "vue_cli" "Vue.js in package.json" }
                if ($dl -like "@angular/*") { Add-Req "angular_cli" "Angular in package.json" }
                if ($dl -like "@nestjs/*") { Add-Req "nestjs_cli" "NestJS in package.json" }
                if ($dl -eq "prisma" -or $dl -eq "@prisma/client") { Add-Req "prisma" "Prisma ORM in package.json" }
                if ($dl -eq "drizzle-orm") { Add-Req "drizzle" "Drizzle ORM in package.json" }
                if ($dl -eq "nodemon") { Add-Req "nodemon" "Nodemon in package.json" }
                if ($dl -eq "eslint") { Add-Req "eslint" "ESLint in package.json" }
                if ($dl -eq "prettier") { Add-Req "prettier" "Prettier in package.json" }
                if ($dl -eq "vitest") { Add-Req "vitest" "Vitest in package.json" }
                if ($dl -eq "jest") { Add-Req "jest" "Jest in package.json" }
                if ($dl -eq "expo") { Add-Req "expo_cli" "Expo / React Native in package.json" }
            }
        } catch {}
    }
    if (Test-Path (Join-Path $cleanPath "pnpm-lock.yaml")) { $detectedFiles.Add("pnpm-lock.yaml"); Add-Req "pnpm" "pnpm lockfile found" }
    if (Test-Path (Join-Path $cleanPath "yarn.lock")) { $detectedFiles.Add("yarn.lock"); Add-Req "yarn" "Yarn lockfile found" }
    if (Test-Path (Join-Path $cleanPath "bun.lockb")) { $detectedFiles.Add("bun.lockb"); Add-Req "bun" "Bun lockfile found" }

    $reqTxtPath = Join-Path $cleanPath "requirements.txt"
    $pyprojPath = Join-Path $cleanPath "pyproject.toml"
    $pyContent = ""
    if (Test-Path $reqTxtPath) {
        $detectedFiles.Add("requirements.txt")
        Add-Req "python" "Python project (requirements.txt)"
        Add-Req "pip" "Python package installer"
        $pyContent += "`n" + ([System.IO.File]::ReadAllText($reqTxtPath, [System.Text.Encoding]::UTF8))
    }
    if (Test-Path $pyprojPath) {
        $detectedFiles.Add("pyproject.toml")
        Add-Req "python" "Python project (pyproject.toml)"
        $pyContent += "`n" + ([System.IO.File]::ReadAllText($pyprojPath, [System.Text.Encoding]::UTF8))
    }
    if ($pyContent) {
        $lowerPy = $pyContent.ToLower()
        foreach ($t in ($script:AllTools | Where-Object { $_.check_type -eq "pip" })) {
            $pk = $t.package_name.ToLower()
            if ($lowerPy -match "(^|[^a-z0-9_-])$([regex]::Escape($pk))([^a-z0-9_-]|$)") {
                Add-Req $t.id "Found '$pk' in Python requirements"
            }
        }
    }

    $compPath = Join-Path $cleanPath "composer.json"
    if (Test-Path $compPath) {
        $detectedFiles.Add("composer.json")
        Add-Req "php" "PHP project (composer.json)"
        Add-Req "composer" "PHP Composer"
        $compText = ([System.IO.File]::ReadAllText($compPath, [System.Text.Encoding]::UTF8)).ToLower()
        if ($compText -match "laravel/framework") { Add-Req "laravel" "Laravel framework detected" }
    }

    if (Test-Path (Join-Path $cleanPath "go.mod")) { $detectedFiles.Add("go.mod"); Add-Req "go" "Go project (go.mod)" }
    if (Test-Path (Join-Path $cleanPath "Cargo.toml")) { $detectedFiles.Add("Cargo.toml"); Add-Req "rust" "Rust project (Cargo.toml)" }
    if (Test-Path (Join-Path $cleanPath "pubspec.yaml")) { $detectedFiles.Add("pubspec.yaml"); Add-Req "flutter" "Flutter/Dart project"; Add-Req "dart" "Dart SDK" }

    $rootFiles = Get-ChildItem -Path $cleanPath -File -ErrorAction SilentlyContinue
    if ($rootFiles | Where-Object { $_.Extension -eq ".py" }) { Add-Req "python" "Python .py source files" }
    if ($rootFiles | Where-Object { $_.Extension -eq ".php" }) { Add-Req "php" "PHP .php source files" }
    if ($rootFiles | Where-Object { $_.Extension -in @(".csproj", ".sln", ".cs") }) { $detectedFiles.Add(".NET/C#"); Add-Req "dotnet8" "C# / .NET project"; Add-Req "visualstudio" "Visual Studio solution" }
    if ($rootFiles | Where-Object { $_.Extension -in @(".java", ".kt") } -or (Test-Path (Join-Path $cleanPath "pom.xml"))) { Add-Req "java" "Java/Kotlin project" }
    if ($rootFiles | Where-Object { $_.Extension -in @(".c", ".cpp") }) { Add-Req "gcc" "C/C++ source files" }
    if ($rootFiles | Where-Object { $_.Extension -eq ".sql" }) { $detectedFiles.Add("SQL"); Add-Req "mysql" "SQL database schema file" }

    $scan = Run-FullScan
    $reqList = @()
    foreach ($kv in $detectedMap.GetEnumerator()) {
        $t = $scan | Where-Object { $_.Id -eq $kv.Key } | Select-Object -First 1
        if ($t) {
            $reqList += [PSCustomObject]@{
                Id           = $t.Id
                Name         = $t.Name
                Category     = $t.Category
                CategoryFa   = $t.CategoryFa
                Installed    = $t.Installed
                Version      = $t.Version
                Method       = $t.Method
                ApproxSizeMB = $t.ApproxSizeMB
                SizeLabel    = $t.SizeLabel
                Reason       = $kv.Value
            }
        }
    }
    $reqList = @($reqList | Sort-Object Installed, Name)
    $missingItems = @($reqList | Where-Object { -not $_.Installed })
    $missingMB = ($missingItems | Measure-Object -Property ApproxSizeMB -Sum).Sum
    if (-not $missingMB) { $missingMB = 0 }

    return [PSCustomObject]@{
        Success       = $true
        ProjectName   = (Split-Path -Leaf $cleanPath)
        ProjectPath   = $cleanPath
        DetectedFiles = @($detectedFiles)
        Requirements  = $reqList
        TotalCount    = $reqList.Count
        MissingCount  = $missingItems.Count
        MissingSizeMB = [math]::Round($missingMB, 1)
    }
}

# ==============================================================================
# PORTABLE SETUP SCRIPT & STANDALONE HTML REPORT EXPORTERS
# ==============================================================================
function Generate-PortableSetupScript {
    param([string[]]$ToolIds)

    $selected = @()
    foreach ($id in ($ToolIds | Select-Object -Unique)) {
        $t = $script:AllTools | Where-Object { $_.id -eq $id } | Select-Object -First 1
        if ($t) { $selected += $t }
    }

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("# ==============================================================================")
    [void]$sb.AppendLine("# Portable Developer Setup Script (Generated by DevEnvChecker Pro v4.0)")
    [void]$sb.AppendLine("# Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm') | Tools: $($selected.Count)")
    [void]$sb.AppendLine("# Run: powershell -ExecutionPolicy Bypass -File .\My_DevSetup_Portable.ps1")
    [void]$sb.AppendLine("# ==============================================================================")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine('$ErrorActionPreference = "Continue"')
    [void]$sb.AppendLine('$confirm = Read-Host "Install $($selected.Count) developer tools on this PC? (Y/N)"')
    [void]$sb.AppendLine('if ($confirm -notin @("Y","y")) { Write-Host "Cancelled." -ForegroundColor Yellow; exit 0 }')
    [void]$sb.AppendLine("")

    $wingetTools = @($selected | Where-Object { $_.install_method -eq "winget" })
    $pipTools    = @($selected | Where-Object { $_.install_method -eq "pip" })
    $npmTools    = @($selected | Where-Object { $_.install_method -eq "npm" })
    $compTools   = @($selected | Where-Object { $_.install_method -eq "composer" })
    $extTools    = @($selected | Where-Object { $_.install_method -eq "vscode_ext" })

    if ($wingetTools.Count -gt 0) {
        [void]$sb.AppendLine("# --- 1. System Software & Runtimes (Winget) ---")
        foreach ($w in $wingetTools) {
            [void]$sb.AppendLine("Write-Host 'Installing $($w.name)...' -ForegroundColor Cyan")
            [void]$sb.AppendLine("winget install --id $($w.install_target) --exact --accept-package-agreements --accept-source-agreements")
        }
        [void]$sb.AppendLine("")
        [void]$sb.AppendLine('$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")')
        [void]$sb.AppendLine("")
    }
    if ($pipTools.Count -gt 0) {
        [void]$sb.AppendLine("# --- 2. Python Libraries (pip) ---")
        $allPip = ($pipTools | ForEach-Object { $_.install_target }) -join " "
        [void]$sb.AppendLine("python -m pip install --upgrade $allPip")
        [void]$sb.AppendLine("")
    }
    if ($npmTools.Count -gt 0) {
        [void]$sb.AppendLine("# --- 3. Node.js Global Packages (npm) ---")
        $allNpm = ($npmTools | ForEach-Object { $_.install_target }) -join " "
        [void]$sb.AppendLine("npm install -g $allNpm")
        [void]$sb.AppendLine("")
    }
    if ($compTools.Count -gt 0) {
        [void]$sb.AppendLine("# --- 4. PHP Global Packages (Composer) ---")
        foreach ($c in $compTools) { [void]$sb.AppendLine("composer global require $($c.install_target)") }
        [void]$sb.AppendLine("")
    }
    if ($extTools.Count -gt 0) {
        [void]$sb.AppendLine("# --- 5. VS Code Extensions ---")
        foreach ($e in $extTools) { [void]$sb.AppendLine("code --install-extension $($e.install_target)") }
        [void]$sb.AppendLine("")
    }
    [void]$sb.AppendLine('Write-Host "`nAll done! Restart your terminal so PATH updates take effect." -ForegroundColor Green')
    [void]$sb.AppendLine('Read-Host "Press Enter to exit"')

    $content = $sb.ToString()
    [System.IO.File]::WriteAllText($script:PortableScriptPath, $content, [System.Text.UTF8Encoding]::new($true))

    return [PSCustomObject]@{
        Success  = $true
        Path     = $script:PortableScriptPath
        Filename = (Split-Path -Leaf $script:PortableScriptPath)
        Count    = $selected.Count
        Content  = $content
    }
}

function Export-StandaloneHtmlReport {
    param($ScanResults, $Diagnostics = $null)

    if (-not $ScanResults) { $ScanResults = Run-FullScan }
    if (-not $Diagnostics) { $Diagnostics = Get-SystemDiagnostics }

    $total = $ScanResults.Count
    $installedCount = ($ScanResults | Where-Object { $_.Installed }).Count
    $missingCount = $total - $installedCount
    $pct = if ($total -gt 0) { [math]::Round(($installedCount / $total) * 100) } else { 0 }

    $jsonTools = ConvertTo-Json -InputObject @($ScanResults) -Depth 4 -Compress
    $jsonDiag  = ConvertTo-Json -InputObject $Diagnostics -Depth 5 -Compress

    $html = @"
<!DOCTYPE html>
<html lang="fa" dir="rtl">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>گزارش جامع محیط برنامه‌نویسی | DevEnvChecker Pro v4.0</title>
  <style>
    :root { --bg:#090e1a; --surface:#111827; --card:#1a2234; --border:#2a364f; --text:#f8fafc; --muted:#94a3b8; --green:#10b981; --green-bg:rgba(16,185,129,.14); --red:#f43f5e; --red-bg:rgba(244,63,94,.14); --accent:#38bdf8; }
    * { box-sizing:border-box; margin:0; padding:0; }
    body { font-family:'Vazirmatn','Segoe UI',Tahoma,sans-serif; background:var(--bg); color:var(--text); line-height:1.7; padding:28px 18px 60px; }
    .container { max-width:1240px; margin:0 auto; }
    .header { display:flex; flex-wrap:wrap; justify-content:space-between; align-items:center; gap:20px; background:var(--surface); border:1px solid var(--border); border-radius:20px; padding:24px 28px; margin-bottom:20px; }
    .header h1 { font-size:1.5rem; font-weight:800; }
    .header p { color:var(--muted); font-size:0.88rem; margin-top:4px; }
    .stats { display:flex; gap:12px; flex-wrap:wrap; }
    .stat-box { background:var(--card); border:1px solid var(--border); border-radius:14px; padding:12px 20px; min-width:115px; text-align:center; }
    .stat-num { font-size:1.45rem; font-weight:800; }
    .stat-lbl { font-size:0.78rem; color:var(--muted); }
    .green { color:var(--green); } .red { color:var(--red); } .accent { color:var(--accent); }
    .diag-strip { display:grid; grid-template-columns:repeat(auto-fit,minmax(220px,1fr)); gap:12px; margin-bottom:20px; }
    .diag-card { background:var(--surface); border:1px solid var(--border); border-radius:14px; padding:14px 16px; }
    .diag-title { font-size:0.78rem; color:var(--muted); }
    .diag-val { font-size:0.95rem; font-weight:700; margin-top:2px; direction:ltr; text-align:right; }
    .progress-wrap { background:var(--surface); border:1px solid var(--border); border-radius:14px; padding:14px 20px; margin-bottom:20px; }
    .progress-top { display:flex; justify-content:space-between; font-size:0.9rem; margin-bottom:8px; }
    .track { height:10px; background:#0f172a; border-radius:999px; overflow:hidden; }
    .fill { height:100%; width:${pct}%; background:linear-gradient(90deg,#38bdf8,#10b981); border-radius:999px; }
    .controls { display:flex; flex-wrap:wrap; gap:10px; align-items:center; justify-content:space-between; margin-bottom:16px; }
    .tabs { display:flex; flex-wrap:wrap; gap:8px; }
    .tab-btn { background:var(--surface); color:var(--muted); border:1px solid var(--border); padding:7px 13px; border-radius:10px; cursor:pointer; font-family:inherit; font-size:0.82rem; }
    .tab-btn.active { background:var(--accent); color:#090e1a; border-color:var(--accent); font-weight:700; }
    .search-box { background:var(--surface); border:1px solid var(--border); color:var(--text); padding:9px 14px; border-radius:10px; min-width:260px; font-family:inherit; outline:none; }
    .grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(300px,1fr)); gap:14px; }
    .card { background:var(--surface); border:1px solid var(--border); border-radius:16px; padding:16px; display:flex; flex-direction:column; justify-content:space-between; gap:10px; }
    .card-top { display:flex; justify-content:space-between; align-items:flex-start; gap:10px; }
    .tool-name { font-size:1rem; font-weight:700; direction:ltr; text-align:right; }
    .tool-cat { font-size:0.75rem; color:var(--accent); margin-top:2px; }
    .badge { padding:3px 10px; border-radius:999px; font-size:0.74rem; font-weight:700; white-space:nowrap; }
    .badge-ok { background:var(--green-bg); color:var(--green); }
    .badge-miss { background:var(--red-bg); color:var(--red); }
    .desc { font-size:0.83rem; color:var(--muted); }
    .meta { display:flex; justify-content:space-between; align-items:center; border-top:1px solid var(--border); padding-top:8px; font-size:0.76rem; color:var(--muted); }
    .ver { direction:ltr; font-family:Consolas,monospace; background:#0b1222; padding:2px 8px; border-radius:6px; color:#cbd5e1; max-width:190px; overflow:hidden; text-overflow:ellipsis; white-space:nowrap; }
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <div>
        <h1>گزارش جامع وضعیت محیط برنامه‌نویسی (v4.0)</h1>
        <p id="sysSubtitle"></p>
      </div>
      <div class="stats">
        <div class="stat-box"><div class="stat-num accent">${total}</div><div class="stat-lbl">کل ابزارها</div></div>
        <div class="stat-box"><div class="stat-num green">${installedCount}</div><div class="stat-lbl">نصب شده</div></div>
        <div class="stat-box"><div class="stat-num red">${missingCount}</div><div class="stat-lbl">نصب نشده</div></div>
      </div>
    </div>
    <div class="diag-strip" id="diagStrip"></div>
    <div class="progress-wrap">
      <div class="progress-top"><span>درصد آمادگی کل ۲۰۰ ابزار و کتابخانه</span><strong>${pct}%</strong></div>
      <div class="track"><div class="fill"></div></div>
    </div>
    <div class="controls">
      <div class="tabs" id="statusTabs">
        <button class="tab-btn active" data-s="all">همه (${total})</button>
        <button class="tab-btn" data-s="ok">نصب شده (${installedCount})</button>
        <button class="tab-btn" data-s="miss">نصب نشده (${missingCount})</button>
      </div>
      <input type="text" id="q" class="search-box" placeholder="جستجوی ابزار، زبان، فریمورک یا کتابخانه..." />
    </div>
    <div class="tabs" id="catTabs" style="margin-bottom:18px;"></div>
    <div class="grid" id="grid"></div>
  </div>
  <script>
    const TOOLS = ${jsonTools};
    const DIAG = ${jsonDiag};
    document.getElementById('sysSubtitle').textContent = 'سیستم: ' + DIAG.ComputerName + ' | تاریخ اسکن: ' + DIAG.ScanTime + ' | ' + DIAG.OsName;
    document.getElementById('diagStrip').innerHTML =
      '<div class="diag-card"><div class="diag-title">پردازنده (CPU)</div><div class="diag-val">' + DIAG.CpuName + '</div></div>' +
      '<div class="diag-card"><div class="diag-title">حافظه رم (RAM)</div><div class="diag-val">' + DIAG.RamFreeGb + ' GB آزاد از ' + DIAG.RamTotalGb + ' GB</div></div>' +
      '<div class="diag-card"><div class="diag-title">درایو سیستم (C:)</div><div class="diag-val">' + DIAG.DiskFreeGb + ' GB آزاد از ' + DIAG.DiskTotalGb + ' GB</div></div>' +
      '<div class="diag-card"><div class="diag-title">پاورشل / سطح دسترسی</div><div class="diag-val">PS ' + DIAG.PsVersion + ' | ' + (DIAG.IsAdmin ? 'Admin' : 'Standard') + '</div></div>';

    let st = 'all', cat = 'all', q = '';
    const cats = ['all', ...new Set(TOOLS.map(x => x.CategoryFa))];
    const catTabs = document.getElementById('catTabs');
    cats.forEach(c => {
      const b = document.createElement('button');
      b.className = 'tab-btn' + (c === 'all' ? ' active' : '');
      b.textContent = c === 'all' ? 'همه دسته‌ها' : c;
      b.onclick = () => { cat = c; catTabs.querySelectorAll('.tab-btn').forEach(x => x.classList.remove('active')); b.classList.add('active'); render(); };
      catTabs.appendChild(b);
    });
    document.querySelectorAll('#statusTabs .tab-btn').forEach(b => {
      b.onclick = () => { st = b.dataset.s; document.querySelectorAll('#statusTabs .tab-btn').forEach(x => x.classList.remove('active')); b.classList.add('active'); render(); };
    });
    document.getElementById('q').addEventListener('input', e => { q = e.target.value.trim().toLowerCase(); render(); });
    function render() {
      const list = TOOLS.filter(i => {
        if (st === 'ok' && !i.Installed) return false;
        if (st === 'miss' && i.Installed) return false;
        if (cat !== 'all' && i.CategoryFa !== cat) return false;
        if (q && !(i.Name + ' ' + i.Category + ' ' + i.CategoryFa + ' ' + i.Description).toLowerCase().includes(q)) return false;
        return true;
      });
      document.getElementById('grid').innerHTML = list.map(i =>
        '<div class="card"><div class="card-top"><div><div class="tool-name">#' + i.Index + ' ' + i.Name + '</div><div class="tool-cat">' + i.CategoryFa + '</div></div>' +
        (i.Installed ? '<span class="badge badge-ok">نصب شده</span>' : '<span class="badge badge-miss">نصب نشده</span>') +
        '</div><div class="desc">' + (i.Description || '') + '</div><div class="meta"><span>حجم تقریبی: ' + (i.SizeLabel || '-') + '</span><span class="ver">' + (i.Installed ? i.Version : i.Method) + '</span></div></div>'
      ).join('');
    }
    render();
  </script>
</body>
</html>
"@

    [System.IO.File]::WriteAllText($script:ReportPath, $html, [System.Text.UTF8Encoding]::new($true))
    return $script:ReportPath
}
