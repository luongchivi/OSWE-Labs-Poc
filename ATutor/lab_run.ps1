# Cross-platform launcher for the ATutor 2.2.1 OSWE lab (Windows PowerShell).
# Linux/Kali users: run ./lab_run.sh with the same actions.
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('run', 'stop', 'clean', 'reset', 'status', 'logs', 'ports', 'help')]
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
    # Docker writes progress to stderr; merge it into normal output so Windows
    # PowerShell/CMD does not show harmless NativeCommandError noise.
    & docker compose @ComposeArgs 2>&1 | ForEach-Object { Write-Host $_ }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

function Show-Usage {
    @'
Usage: .\lab_run.ps1 [action]

  run      Build (if needed), start the lab, wait until it is ready
  stop     Stop and remove this lab's containers (DB/content volumes are kept)
  clean    Stop and delete this lab's DB/content volumes; next run reseeds ATutor
  status   Show this lab's container status
  logs     Follow the MySQL general query log inside the mysql container
  ports    Check whether local web/phpMyAdmin/Mailpit ports are in use

Optional environment variables before running:
  $env:ATUTOR_WEB_PORT = '8009'   # use 80 if free for URLs without a port
  $env:ATUTOR_PMA_PORT = '8010'
  $env:ATUTOR_MAIL_UI_PORT = '8025'   # Mailpit web UI
  $env:ATUTOR_MAIL_SMTP_PORT = '1025' # Mailpit SMTP port on the host
  $env:ATUTOR_BIND = '127.0.0.1' # 0.0.0.0 allows access from a Kali VM/LAN
'@ | Write-Host
}

$webPort = if ($env:ATUTOR_WEB_PORT) { $env:ATUTOR_WEB_PORT } else { '8009' }
$pmaPort = if ($env:ATUTOR_PMA_PORT) { $env:ATUTOR_PMA_PORT } else { '8010' }
$mailPort = if ($env:ATUTOR_MAIL_UI_PORT) { $env:ATUTOR_MAIL_UI_PORT } else { '8025' }
$smtpPort = if ($env:ATUTOR_MAIL_SMTP_PORT) { $env:ATUTOR_MAIL_SMTP_PORT } else { '1025' }
$webUrl = "http://127.0.0.1:$webPort/"
$pmaUrl = "http://127.0.0.1:$pmaPort/"
$mailUrl = "http://127.0.0.1:$mailPort/"

switch ($Action) {
    'run' {
        Invoke-Compose -ComposeArgs @('up', '-d', '--build')
        Write-Host '[*] Waiting for ATutor...'
        $ready = $false
        for ($i = 0; $i -lt 60; $i++) {
            try {
                $r = Invoke-WebRequest -Uri "${webUrl}login.php" -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
                if ($r.StatusCode -eq 200) { $ready = $true; break }
            } catch { }
            Start-Sleep -Seconds 2
        }
        if ($ready) {
            Write-Host '[+] ATutor is running.' -ForegroundColor Green
            Write-Host "    Web:        $webUrl"
            Write-Host "    phpMyAdmin: $pmaUrl   (root / password)"
            Write-Host "    Mailpit:    $mailUrl   (read Forgot Password / reset mail)"
            Write-Host "    SMTP sink:  mailpit:1025 inside Compose; 127.0.0.1:$smtpPort on the host"
            Write-Host '    Accounts:   teacher / teacher123   (instructor, matches the WEB-300 book)'
            Write-Host '                admin / admin123       (ATutor super administrator)'
            Write-Host '    General query log: .\lab_run.ps1 logs'
            Write-Host '    ATutor source in container: /var/www/html/ATutor'
        } else {
            Write-Host '[!] ATutor did not answer yet. Check: docker compose ps' -ForegroundColor Yellow
            Invoke-Compose -ComposeArgs @('ps')
            exit 1
        }
    }
    'stop' { Invoke-Compose -ComposeArgs @('down') }
    { $_ -in @('clean', 'reset') } {
        Invoke-Compose -ComposeArgs @('down', '-v', '--remove-orphans')
        Write-Host "[+] Lab containers and volumes removed. The next 'run' imports the seeded ATutor DB." -ForegroundColor Green
    }
    'status' { Invoke-Compose -ComposeArgs @('ps') }
    'logs' { Invoke-Compose -ComposeArgs @('exec', '-T', 'mysql', 'tail', '-n', '50', '-f', '/var/lib/mysql/general.log') }
    'ports' {
        foreach ($port in @([int]$webPort, [int]$pmaPort, [int]$mailPort, [int]$smtpPort)) {
            $client = New-Object System.Net.Sockets.TcpClient
            try {
                $iar = $client.BeginConnect('127.0.0.1', $port, $null, $null)
                $ok = $iar.AsyncWaitHandle.WaitOne(300, $false)
                if ($ok -and $client.Connected) { $inUse = $true } else { $inUse = $false }
                $client.Close()
            } catch { $inUse = $false }
            if ($inUse) { Write-Host "[!] 127.0.0.1:$port is already in use." }
            else { Write-Host "[+] 127.0.0.1:$port looks free." }
        }
    }
    default { Show-Usage }
}
