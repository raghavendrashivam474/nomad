#requires -Version 5.1
<#
============================================================================
Nomad Local Build Server - Windows Launcher
Sprint MS-AL13.1 / Deliverable D5
----------------------------------------------------------------------------
Idempotent, safe to re-run:
  1. Ensures Python virtual environment at cloud-build-api\.venv
  2. Ensures auth token in cloud-build-api\.env.local (untracked by git)
  3. Ensures Windows Firewall rule scoped to TCP <Port> / Private profile
  4. Starts uvicorn bound to 0.0.0.0:<Port> (LAN-accessible, NOT public)
  5. Verifies /health on loopback AND on the Windows LAN IP
  6. Verifies authentication: 401 without token, 4xx/202 with token

Security:
  - Server stays on your private LAN. No port forwarding. No public exposure.
  - Binding 0.0.0.0 means "listen on all local interfaces".
    Clients must use the Windows host LAN IP (e.g. http://172.16.36.230:8000),
    never 0.0.0.0.
  - .env.local is git-ignored; the token is never committed.

Usage:
  powershell -ExecutionPolicy Bypass -File start_local_build_server.ps1 [-Port 8000] [-NoFirewall] [-RunTests]
============================================================================
#>
[CmdletBinding()]
param(
    [int]$Port = 8000,
    [string]$BindHost = '0.0.0.0',
    [switch]$NoFirewall,
    [switch]$RunTests
)

$ErrorActionPreference = 'Stop'

# ---- 1. Locate repository paths -------------------------------------------
$scriptDir = $PSScriptRoot
$repoRoot  = (Resolve-Path (Join-Path $scriptDir '..\..')).Path
$apiDir    = Join-Path $repoRoot 'cloud-build-api'
if (-not (Test-Path (Join-Path $apiDir 'src\main.py'))) {
    throw "cloud-build-api not found at $apiDir - run from the Nomad repository."
}

Write-Host 'Nomad Local Build Server launcher' -ForegroundColor Cyan
Write-Host "Repo: $repoRoot"
Write-Host "Port: $Port   Bind: $BindHost (all local interfaces)"
Write-Host ''

# ---- 2. Python + virtual environment --------------------------------------
$venvPy = Join-Path $apiDir '.venv\Scripts\python.exe'
if (-not (Test-Path $venvPy)) {
    Write-Host '[1/6] Creating Python virtual environment...' -ForegroundColor Yellow
    $candidates = @()
    $c = Get-Command python -ErrorAction SilentlyContinue
    if ($c) { $candidates += @{ Exe = $c.Source; Pre = @() } }
    $c = Get-Command py -ErrorAction SilentlyContinue
    if ($c) { $candidates += @{ Exe = $c.Source; Pre = @('-3') } }
    if ($candidates.Count -eq 0) { throw 'Python 3 not found on PATH. Install Python 3.10+ first.' }
    foreach ($cand in $candidates) {
        Push-Location $apiDir
        $ErrorActionPreference = 'Continue'
        & $cand.Exe @($cand.Pre) -m venv .venv *> $null
        $ErrorActionPreference = 'Stop'
        Pop-Location
        if (Test-Path $venvPy) { break }
    }
    if (-not (Test-Path $venvPy)) {
        throw 'Could not create virtual environment (WindowsApps python stub or missing Python 3).'
    }
} else {
    Write-Host '[1/6] Virtual environment: present' -ForegroundColor Green
}

Write-Host '[2/6] Installing server dependencies (idempotent)...' -ForegroundColor Yellow
& $venvPy -m pip install -r (Join-Path $apiDir 'requirements.txt') --quiet --disable-pip-version-check
if ($LASTEXITCODE -ne 0) { throw 'pip install failed.' }

# ---- 3. Auth token (.env.local, untracked) --------------------------------
$gitignore = Join-Path $apiDir '.gitignore'
$gi = if (Test-Path $gitignore) { (Get-Content $gitignore) -join "`n" } else { '' }
foreach ($entry in @('.env.local', '.venv')) {
    if ($gi -notlike "*$entry*") { Add-Content -Path $gitignore -Value $entry }
}

$tokenFile = Join-Path $apiDir '.env.local'
$tokenValue = $null
$tokenIsNew = $false
if (Test-Path $tokenFile) {
    $line = Get-Content $tokenFile | Where-Object { $_ -like 'NOMAD_AUTH_TOKEN=*' } | Select-Object -First 1
    if ($line) { $tokenValue = ($line -replace '^NOMAD_AUTH_TOKEN=', '').Trim() }
}
if (-not $tokenValue) {
    $alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'.ToCharArray()
    $tokenValue = -join (1..48 | ForEach-Object { $alphabet | Get-Random })
    Set-Content -Path $tokenFile -Value "NOMAD_AUTH_TOKEN=$tokenValue" -Encoding ASCII
    $tokenIsNew = $true
    Write-Host '[3/6] Auth token: GENERATED (shown once in summary)' -ForegroundColor Yellow
} else {
    Write-Host '[3/6] Auth token: existing (.env.local)' -ForegroundColor Green
}

# ---- 4. LAN IP + firewall (scoped, never disabled) ------------------------
$lanIp = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.AddressState -eq 'Preferred' } |
    Select-Object -ExpandProperty IPAddress -First 1

$fwNote = 'skipped (-NoFirewall)'
if (-not $NoFirewall) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $ruleName = "Nomad Local Build Server (TCP $Port)"
    if (-not $isAdmin) {
        $fwNote = 'NOT set (no admin rights) - tablet connections may be blocked; re-run elevated'
    } elseif (Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue) {
        $fwNote = "rule already present: '$ruleName'"
    } else {
        New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Action Allow -Protocol TCP -LocalPort $Port -Profile Private | Out-Null
        $fwNote = "rule created: Inbound TCP $Port, Private profile only"
    }
}
Write-Host "[4/6] Firewall: $fwNote" -ForegroundColor Yellow

if ($lanIp) {
    $alias = (Get-NetIPAddress -IPAddress $lanIp -ErrorAction SilentlyContinue | Select-Object -First 1).InterfaceAlias
    $cat = (Get-NetConnectionProfile -InterfaceAlias $alias -ErrorAction SilentlyContinue | Select-Object -First 1).NetworkCategory
    if ($cat -and "$cat" -ne 'Private') {
        Write-Host "      WARNING: network '$alias' has category $cat." -ForegroundColor Red
        Write-Host '      The firewall rule is scoped to Private. Set this Wi-Fi to Private in'
        Write-Host '      Windows Settings > Network & internet > Wi-Fi > Network profile type.'
    }
}

# ---- 5. Start uvicorn (only if not already listening) ---------------------
$listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1

if ($listener) {
    Write-Host "[5/6] Port $Port already listening (PID $($listener.OwningProcess)) - not starting a second server." -ForegroundColor Green
} else {
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        Push-Location $apiDir
        & $venvPy -c 'import src.main' *> $null
        $importMode = 'package'
        if ($LASTEXITCODE -ne 0) {
            & $venvPy -c "import sys; sys.path.insert(0, 'src'); import main" *> $null
            $importMode = 'appdir'
            if ($LASTEXITCODE -ne 0) { $importMode = 'none' }
        }
    } finally {
        Pop-Location
        $ErrorActionPreference = $prevEap
    }
    if ($importMode -eq 'none') { throw 'Could not import the FastAPI app (src/main.py). Run: cloud-build-api\.venv\Scripts\python.exe -c "import src.main" to see the error.' }

    if ($importMode -eq 'appdir') { $uvicornTarget = 'main:app';   $uvicornExtra = '--app-dir src' }
    else                          { $uvicornTarget = 'src.main:app'; $uvicornExtra = '' }

    $childCmd = @"
`$env:NOMAD_AUTH_TOKEN = ((Get-Content -LiteralPath '$tokenFile' |
    Where-Object { `$_ -like 'NOMAD_AUTH_TOKEN=*' } | Select-Object -First 1) -replace '^NOMAD_AUTH_TOKEN=','').Trim()
Set-Location -LiteralPath '$apiDir'
Write-Host 'Nomad Local Build Server - uvicorn on $BindHost`:$Port (Ctrl+C to stop)'
& '$venvPy' -m uvicorn $uvicornTarget $uvicornExtra --host $BindHost --port $Port
"@

    Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoExit', '-ExecutionPolicy', 'Bypass', '-Command', $childCmd)
    Write-Host "[5/6] Server launched in a new console window (uvicorn $uvicornTarget --host $BindHost --port $Port)" -ForegroundColor Yellow
}

# ---- 6. Verification -------------------------------------------------------
Write-Host '[6/6] Verifying...' -ForegroundColor Yellow
$base = "http://127.0.0.1:$Port"
$healthy = $false
$deadline = (Get-Date).AddSeconds(25)
while (-not $healthy -and (Get-Date) -lt $deadline) {
    try { $null = Invoke-WebRequest "$base/health" -TimeoutSec 2 -UseBasicParsing; $healthy = $true }
    catch { Start-Sleep -Milliseconds 600 }
}

if (-not $healthy) {
    Write-Host "Server did not become healthy within 25s." -ForegroundColor Red
    if ($listener) { Write-Host "Port $Port is owned by PID $($listener.OwningProcess) but /health fails - another service may hold the port. Retry with -Port 8001." }
    else { Write-Host 'Check the uvicorn console window for a traceback (likely an import error).' }
    return
}

$h = Invoke-WebRequest "$base/health" -TimeoutSec 5 -UseBasicParsing
Write-Host "  Loopback health : $($h.StatusCode) $($h.Content)" -ForegroundColor Green

if ($lanIp) {
    try {
        $hLan = Invoke-WebRequest "http://${lanIp}:$Port/health" -TimeoutSec 5 -UseBasicParsing
        Write-Host "  LAN health      : http://${lanIp}:$Port/health -> $($hLan.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Host '  LAN health      : FAILED even from Windows itself - server bound to loopback only?' -ForegroundColor Red
    }
}

function Get-HttpStatus {
    param([string]$Uri, [string]$Method = 'GET', [hashtable]$Headers = @{})
    try {
        if ($Method -eq 'POST') {
            $r = Invoke-WebRequest -Uri $Uri -Method $Method -ContentType 'application/json' -Body '{}' -Headers $Headers -TimeoutSec 5 -UseBasicParsing
        } else {
            $r = Invoke-WebRequest -Uri $Uri -Method $Method -Headers $Headers -TimeoutSec 5 -UseBasicParsing
        }
        return [int]$r.StatusCode
    } catch {
        if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
        return 0
    }
}

$probeId = 'bld_probe_nonexistent_0000'
$gNo  = Get-HttpStatus "$base/api/v1/builds/$probeId"
$gYes = Get-HttpStatus "$base/api/v1/builds/$probeId" -Headers @{ Authorization = "Bearer $tokenValue" }

Write-Host "  GET  builds/<bogus>  no token : HTTP $gNo   (expect 401 = auth enforced)"
Write-Host "  GET  builds/<bogus>  w/ token : HTTP $gYes  (expect 404 = token accepted, no build record created)"
if ($gNo -eq 401 -and $gYes -eq 404) {
    Write-Host '  => Authentication verified: token accepted by server.' -ForegroundColor Green
} elseif ($gNo -eq 401 -and $gYes -eq 401) {
    Write-Host '  => TOKEN REJECTED - delete cloud-build-api\.env.local and re-run.' -ForegroundColor Red
}

if ($RunTests) {
    Push-Location $apiDir
    & $venvPy -m pytest tests -q
    Pop-Location
}

# ---- Summary ---------------------------------------------------------------
Write-Host ''
Write-Host '===================== LOCAL SERVER READY =====================' -ForegroundColor Cyan
if ($lanIp) {
    Write-Host 'Enter in Nomad Mobile (Local Windows Server) when configured:'
    Write-Host "  Server URL : http://${lanIp}:$Port" -ForegroundColor White
    Write-Host '               (the tablet LAN IP - NEVER 0.0.0.0 - same Wi-Fi network as this PC)'
}
if ($tokenIsNew) {
    Write-Host "  Auth token : $tokenValue" -ForegroundColor White
    Write-Host '               (shown once - stored untracked in cloud-build-api\.env.local)'
} else {
    $masked = $tokenValue.Substring(0, 4) + ('*' * 8) + " (length $($tokenValue.Length))"
    Write-Host "  Auth token : $masked - reveal: Get-Content cloud-build-api\.env.local"
}
Write-Host ''
Write-Host "Tablet proof: open http://${lanIp}:$Port/health in the tablet browser - expect JSON."
Write-Host 'If the tablet fails but Windows LAN health passed: check the Wi-Fi network category'
Write-Host '(Private vs Public) against the firewall rule profile.'
Write-Host "Stop server: close the uvicorn window, or run:"
Write-Host "  Get-NetTCPConnection -LocalPort $Port -State Listen | ForEach-Object { Stop-Process -Id `$_.OwningProcess }"
Write-Host '===============================================================' -ForegroundColor Cyan
