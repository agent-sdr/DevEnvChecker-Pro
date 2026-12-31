# ==============================================================================
# DevEnvChecker Pro v4.0 - Local HTTP GUI Server (No Admin Required)
# Pure .NET TcpListener on 127.0.0.1
# ==============================================================================

$ErrorActionPreference = "SilentlyContinue"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path -Parent $ScriptDir
$WebIndexPath = Join-Path $ProjectRoot "web\index.html"

. (Join-Path $ScriptDir "Core.ps1")
Initialize-DevChecker

if (-not (Test-Path $WebIndexPath)) {
    Write-Host "ERROR: web\index.html not found!" -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit 1
}

function Find-FreePort {
    param([int]$StartPort = 18765, [int]$EndPort = 18799)
    for ($p = $StartPort; $p -le $EndPort; $p++) {
        try {
            $test = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $p)
            $test.Start()
            $test.Stop()
            return $p
        } catch {}
    }
    return 18765
}

function Send-HttpResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        [int]$StatusCode = 200,
        [string]$StatusText = "OK",
        [string]$ContentType = "application/json; charset=utf-8",
        [byte[]]$BodyBytes
    )
    if (-not $BodyBytes) { $BodyBytes = [byte[]]@() }
    $headerStr = "HTTP/1.1 $StatusCode $StatusText`r`n" +
                 "Content-Type: $ContentType`r`n" +
                 "Content-Length: $($BodyBytes.Length)`r`n" +
                 "Cache-Control: no-store, no-cache, must-revalidate`r`n" +
                 "Connection: close`r`n`r`n"
    $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($headerStr)
    $Stream.Write($headerBytes, 0, $headerBytes.Length)
    if ($BodyBytes.Length -gt 0) {
        $Stream.Write($BodyBytes, 0, $BodyBytes.Length)
    }
    $Stream.Flush()
}

function Send-Json {
    param([System.Net.Sockets.NetworkStream]$Stream, $Data, [int]$StatusCode = 200)
    $json = ConvertTo-Json -InputObject $Data -Depth 7 -Compress
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $stText = if ($StatusCode -eq 200) { "OK" } elseif ($StatusCode -eq 400) { "Bad Request" } else { "Error" }
    Send-HttpResponse -Stream $Stream -StatusCode $StatusCode -StatusText $stText -ContentType "application/json; charset=utf-8" -BodyBytes $bytes
}

function Read-HttpRequest {
    param([System.Net.Sockets.NetworkStream]$Stream)
    $Stream.ReadTimeout = 5000
    $ms = New-Object System.IO.MemoryStream
    $buf = New-Object byte[] 8192
    $headerEndIndex = -1

    while ($true) {
        $read = $Stream.Read($buf, 0, $buf.Length)
        if ($read -le 0) { break }
        $ms.Write($buf, 0, $read)
        $arr = $ms.ToArray()
        for ($i = 0; $i -le ($arr.Length - 4); $i++) {
            if ($arr[$i] -eq 13 -and $arr[$i+1] -eq 10 -and $arr[$i+2] -eq 13 -and $arr[$i+3] -eq 10) {
                $headerEndIndex = $i
                break
            }
        }
        if ($headerEndIndex -ge 0) { break }
        if ($ms.Length -gt 65536) { break }
    }
    if ($headerEndIndex -lt 0) { return $null }

    $allBytes = $ms.ToArray()
    $headerText = [System.Text.Encoding]::ASCII.GetString($allBytes, 0, $headerEndIndex)
    $lines = $headerText -split "`r`n"
    $reqParts = $lines[0] -split ' '
    $method = if ($reqParts.Count -ge 1) { $reqParts[0].ToUpper() } else { "GET" }
    $rawPath = if ($reqParts.Count -ge 2) { $reqParts[1] } else { "/" }
    $pathOnly = ($rawPath -split '\?')[0]

    $contentLength = 0
    $hostHeader = ""
    $originHeader = ""
    foreach ($ln in $lines[1..($lines.Count - 1)]) {
        if ($ln -match '^(?i)Content-Length:\s*(\d+)') { $contentLength = [int]$matches[1] }
        elseif ($ln -match '^(?i)Host:\s*(.+)$') { $hostHeader = $matches[1].Trim() }
        elseif ($ln -match '^(?i)Origin:\s*(.+)$') { $originHeader = $matches[1].Trim() }
    }

    $bodyStart = $headerEndIndex + 4
    $bodyStream = New-Object System.IO.MemoryStream
    if ($allBytes.Length -gt $bodyStart) {
        $bodyStream.Write($allBytes, $bodyStart, $allBytes.Length - $bodyStart)
    }
    while ($bodyStream.Length -lt $contentLength) {
        $remaining = $contentLength - $bodyStream.Length
        $toRead = [Math]::Min($buf.Length, $remaining)
        $r = $Stream.Read($buf, 0, $toRead)
        if ($r -le 0) { break }
        $bodyStream.Write($buf, 0, $r)
    }

    $bodyStr = ""
    if ($bodyStream.Length -gt 0) {
        $bodyStr = [System.Text.Encoding]::UTF8.GetString($bodyStream.ToArray())
    }
    return [PSCustomObject]@{ Method = $method; Path = $pathOnly; Body = $bodyStr; Host = $hostHeader; Origin = $originHeader }
}

$Port = Find-FreePort
$Url = "http://127.0.0.1:$Port/"
$Listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $Port)
$Listener.Start()

Clear-Host
Write-Host "╔════════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║   DevEnvChecker Pro v4.0  |  Interactive Web Dashboard Server          ║" -ForegroundColor White
Write-Host "╠════════════════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
Write-Host "║   URL   : $Url                                         ║" -ForegroundColor Green
Write-Host "║   Note  : Keep this window open for live download progress & installs  ║" -ForegroundColor Yellow
Write-Host "╚════════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

Start-Process $Url

$KeepRunning = $true
$CachedTools = $null
$CachedDiag  = $null

try {
    while ($KeepRunning) {
        if (-not $Listener.Pending()) {
            Start-Sleep -Milliseconds 40
            continue
        }

        $client = $Listener.AcceptTcpClient()
        try {
            $stream = $client.GetStream()
            $req = Read-HttpRequest -Stream $stream
            if (-not $req) { continue }

            # Localhost CSRF & DNS-Rebinding Guard
            $allowedHosts = @("127.0.0.1:$Port", "localhost:$Port")
            $allowedOrigins = @("http://127.0.0.1:$Port", "http://localhost:$Port")
            if ($req.Host -and ($allowedHosts -notcontains $req.Host.ToLower())) {
                $forb = [System.Text.Encoding]::UTF8.GetBytes('{"error":"Forbidden Host"}')
                Send-HttpResponse -Stream $stream -StatusCode 403 -StatusText "Forbidden" -ContentType "application/json; charset=utf-8" -BodyBytes $forb
                continue
            }
            if ($req.Origin -and ($allowedOrigins -notcontains $req.Origin.ToLower())) {
                $forb = [System.Text.Encoding]::UTF8.GetBytes('{"error":"Forbidden Origin"}')
                Send-HttpResponse -Stream $stream -StatusCode 403 -StatusText "Forbidden" -ContentType "application/json; charset=utf-8" -BodyBytes $forb
                continue
            }

            $route = "$($req.Method) $($req.Path)"

            switch ($route) {
                "GET /" {
                    $htmlBytes = [System.IO.File]::ReadAllBytes($WebIndexPath)
                    Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" -ContentType "text/html; charset=utf-8" -BodyBytes $htmlBytes
                }
                "GET /api/init" {
                    Write-Host "  [SCAN] Running full scan (200+ tools) & System Doctor..." -ForegroundColor Cyan
                    $CachedTools = Run-FullScan
                    $CachedDiag  = Get-SystemDiagnostics
                    Send-Json -Stream $stream -Data ([PSCustomObject]@{
                        version     = $script:Config.version
                        tools       = @($CachedTools)
                        presets     = @($script:Presets)
                        diagnostics = $CachedDiag
                    })
                    Write-Host "  [OK]   Dashboard loaded ($($CachedTools.Count) tools)." -ForegroundColor Green
                }
                "GET /api/scan" {
                    Write-Host "  [SCAN] Rescanning system..." -ForegroundColor Cyan
                    $CachedTools = Run-FullScan
                    Send-Json -Stream $stream -Data ([PSCustomObject]@{ tools = @($CachedTools) })
                }
                "GET /api/diagnostics" {
                    $CachedDiag = Get-SystemDiagnostics
                    Send-Json -Stream $stream -Data ([PSCustomObject]@{ diagnostics = $CachedDiag })
                }
                "POST /api/plan" {
                    $data = $req.Body | ConvertFrom-Json
                    $ids = @($data.ids)
                    $act = if ($data.action) { $data.action } else { "install" }
                    if (-not $CachedTools) { $CachedTools = Run-FullScan }
                    Write-Host "  [PLAN] Calculating live sizes & dependencies for $($ids.Count) item(s)..." -ForegroundColor Yellow
                    $plan = Resolve-InstallPlan -ToolIds $ids -CurrentScan $CachedTools -Action $act -FetchLiveMeta
                    Send-Json -Stream $stream -Data $plan
                }
                "POST /api/action" {
                    $data = $req.Body | ConvertFrom-Json
                    $act = if ($data.action) { $data.action } else { "install" }
                    $sz = if ($data.sizeMB) { [double]$data.sizeMB } else { 0 }
                    Write-Host ""
                    $res = Invoke-ToolAction -ToolId $data.id -Action $act -KnownSizeMB $sz -LiveUi
                    $CachedTools = Run-FullScan
                    Send-Json -Stream $stream -Data ([PSCustomObject]@{
                        result = $res
                        tools  = @($CachedTools)
                    })
                }
                "POST /api/batch-install" {
                    $data = $req.Body | ConvertFrom-Json
                    $ids = @($data.ids)
                    Write-Host "`n  [BATCH] Starting confirmed batch install ($($ids.Count) items)..." -ForegroundColor Cyan
                    $res = Invoke-BatchInstall -ToolIds $ids -LiveUi
                    $CachedTools = Run-FullScan
                    Send-Json -Stream $stream -Data ([PSCustomObject]@{
                        result = $res
                        tools  = @($CachedTools)
                    })
                }
                "POST /api/scan-project" {
                    $data = $req.Body | ConvertFrom-Json
                    Write-Host "  [PROJ] Scanning project folder: $($data.path)" -ForegroundColor Cyan
                    $res = Scan-ProjectFolder -FolderPath $data.path
                    Send-Json -Stream $stream -Data $res
                }
                "POST /api/export-html" {
                    if (-not $CachedTools) { $CachedTools = Run-FullScan }
                    if (-not $CachedDiag)  { $CachedDiag = Get-SystemDiagnostics }
                    $path = Export-StandaloneHtmlReport -ScanResults $CachedTools -Diagnostics $CachedDiag
                    Start-Process $path
                    Send-Json -Stream $stream -Data ([PSCustomObject]@{ success = $true; path = $path })
                }
                "POST /api/export-script" {
                    $data = $req.Body | ConvertFrom-Json
                    $res = Generate-PortableSetupScript -ToolIds @($data.ids)
                    Send-Json -Stream $stream -Data $res
                }
                "POST /api/shutdown" {
                    Send-Json -Stream $stream -Data ([PSCustomObject]@{ ok = $true })
                    Write-Host "`n  [EXIT] Shutdown requested from dashboard." -ForegroundColor Yellow
                    $KeepRunning = $false
                }
                default {
                    $notFound = [System.Text.Encoding]::UTF8.GetBytes('{"error":"Not Found"}')
                    Send-HttpResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -ContentType "application/json; charset=utf-8" -BodyBytes $notFound
                }
            }
        } catch {} finally {
            if ($client) { $client.Close() }
        }
    }
} finally {
    $Listener.Stop()
}
