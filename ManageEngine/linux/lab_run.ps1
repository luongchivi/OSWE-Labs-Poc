# Launcher for the genuine ManageEngine Applications Manager 12.9 (build
# 12900) OSWE lab. Windows PowerShell version. Linux users: lab_run.sh.
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('run', 'stop', 'clean', 'reset', 'status', 'logs', 'psql', 'ports', 'help')]
    [string]$Action = 'run'
)

$ErrorActionPreference = 'Continue'
Set-Location -LiteralPath $PSScriptRoot

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host '[-] docker was not found in PATH. Install Docker Desktop first.' -ForegroundColor Red
    exit 1
}

function Invoke-Compose {
    param([string[]]$ComposeArgs)
    # Docker writes progress to stderr; merge it into normal output.
    & docker compose @ComposeArgs 2>&1 | ForEach-Object { Write-Host $_ }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

function Show-Usage {
    @'
Usage: .\ManageEngine\linux\lab_run.ps1 [action]

  run      Build the image, install/start the genuine product (first run only)
           and wait for HTTPS 8443 (first install can take several minutes)
  stop     Stop and remove the container; /opt/ME volume is kept
  clean    Stop and delete the /opt/ME volume; next run reinstalls 12.9
  status   Show container status and health
  logs     Follow the container console (installer, license, server output)
  psql     Open the bundled PostgreSQL 9.2.4 client inside the container
  ports    Check whether 8443/9090 are in use

Access after startup:
  https://127.0.0.1:8443/        admin / admin
  http://127.0.0.1:9090/
  PostgreSQL inside container:   127.0.0.1:15432, postgres / appmanager, db amdb

The original ManageEngine installer is proprietary and is not stored in Git.
If vendor\ManageEngine_ApplicationsManager_64bit.bin is missing, run:
  .\ManageEngine\linux\fetch_installer.ps1
'@ | Write-Host
}

$installer = Join-Path $PSScriptRoot 'vendor\ManageEngine_ApplicationsManager_64bit.bin'

switch ($Action) {
    'run' {
        if (-not (Test-Path -LiteralPath $installer)) {
            Write-Host '[-] Original ManageEngine 12.9 installer is missing.' -ForegroundColor Red
            Write-Host '    Run .\ManageEngine\linux\fetch_installer.ps1 first (Wayback may need a VPN/WARP exit IP).'
            exit 1
        }

        Invoke-Compose -ComposeArgs @('up', '-d', '--build', '--remove-orphans')
        Write-Host '[*] Waiting for ManageEngine...'
        Write-Host '    First start installs the genuine 12.9 build 12900 and may take several minutes.'
        $ready = $false
        for ($i = 0; $i -lt 300; $i++) {
            $code = & curl.exe -k -sS -o NUL -w '%{http_code}' --max-time 4 https://127.0.0.1:8443/index.do 2>$null
            if ($LASTEXITCODE -eq 0 -and $code -eq '200') { $ready = $true; break }

            $state = & docker inspect -f '{{.State.Status}}' oswe-manageengine 2>$null
            if ($state -eq 'exited' -or $state -eq 'dead') {
                Write-Host "[!] Container stopped before the web UI became ready ($state)." -ForegroundColor Yellow
                break
            }
            if (($i % 15) -eq 0) {
                Write-Host ("    still waiting... {0:N1} min" -f (($i * 2) / 60.0))
            }
            Start-Sleep -Seconds 2
        }

        if ($ready) {
            Write-Host '[+] Genuine ManageEngine Applications Manager 12.9 is running.' -ForegroundColor Green
            Write-Host '    Web:        https://127.0.0.1:8443/       admin / admin'
            Write-Host '    HTTP:       http://127.0.0.1:9090/'
            Write-Host '    Build:      12900 (genuine installer)'
            Write-Host '    JAR:        /opt/ME/AppManager12/working/WEB-INF/lib/AdventNetAppManagerWebClient.jar'
            Write-Host '    DB access:  .\ManageEngine\linux\lab_run.ps1 psql'
            Write-Host '    Server log: .\ManageEngine\linux\lab_run.ps1 logs'
        } else {
            Write-Host '[!] The web UI did not answer. Check container status and logs.' -ForegroundColor Yellow
            Invoke-Compose -ComposeArgs @('ps')
            Write-Host '    .\ManageEngine\linux\lab_run.ps1 logs'
            exit 1
        }
    }
    'stop' { Invoke-Compose -ComposeArgs @('down') }
    { $_ -in @('clean', 'reset') } {
        Invoke-Compose -ComposeArgs @('down', '-v', '--remove-orphans')
        Write-Host '[+] Installer volume removed. The next run reinstalls the genuine 12.9 product.' -ForegroundColor Green
    }
    'status' { Invoke-Compose -ComposeArgs @('ps') }
    'logs' { Invoke-Compose -ComposeArgs @('logs', '-f', 'manageengine') }
    'psql' {
        & docker compose exec -e PGPASSWORD=appmanager manageengine `
            /opt/ME/AppManager12/working/pgsql/bin/psql `
            -h 127.0.0.1 -p 15432 -U postgres -d amdb
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
    'ports' {
        foreach ($port in @(8443, 9090)) {
            $client = New-Object System.Net.Sockets.TcpClient
            try {
                $iar = $client.BeginConnect('127.0.0.1', $port, $null, $null)
                $ok = $iar.AsyncWaitHandle.WaitOne(300, $false)
                $inUse = $ok -and $client.Connected
                $client.Close()
            } catch { $inUse = $false }
            if ($inUse) { Write-Host "[!] 127.0.0.1:$port is already in use." }
            else { Write-Host "[+] 127.0.0.1:$port looks free." }
        }
    }
    default { Show-Usage }
}
