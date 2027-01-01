[CmdletBinding()]
param(
    [string]$Url = 'https://web.archive.org/web/20231108134739id_/https://archives.manageengine.com/applications_manager/12900/ManageEngine_ApplicationsManager_64bit.bin',
    [string]$Proxy = '',
    [string]$OutFile = ''
)

$ErrorActionPreference = 'Stop'
$size = 102640606
$sha256 = 'FA6069CAF8856EF187816791C99FBE4CA2ED60B761BE3D1BD2B5A90E77535086'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutFile) {
    $OutFile = Join-Path $root 'vendor\ManageEngine_ApplicationsManager_64bit.bin'
}

if (Test-Path -LiteralPath $OutFile) {
    $existing = Get-Item -LiteralPath $OutFile
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $OutFile).Hash
    if ($existing.Length -eq $size -and $hash -eq $sha256) {
        Write-Host "[+] Installer already present and verified: $OutFile"
        exit 0
    }
    Write-Host '[*] Existing file is incomplete or has a different hash; downloading a new copy.'
}

New-Item -ItemType Directory -Path (Split-Path -Parent $OutFile) -Force | Out-Null
$partFile = "$OutFile.part"
if (Test-Path -LiteralPath $partFile) {
    if ((Get-Item -LiteralPath $partFile).Length -ge $size) {
        Remove-Item -LiteralPath $partFile -Force
    }
}
$curlArgs = @(
    '--fail', '--location', '--retry', '20', '--retry-all-errors', '--retry-delay', '5',
    '--speed-time', '90', '--speed-limit', '1000', '--continue-at', '-',
    '--output', $partFile, $Url
)
if ($Proxy) {
    $curlArgs = @('--proxy', $Proxy) + $curlArgs
}

Write-Host "[*] Downloading ManageEngine Applications Manager 12.9 build 12900..."
Write-Host "[*] Source: $Url"
if ($Proxy) {
    Write-Host "[*] Proxy:  $Proxy"
}
& curl.exe @curlArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host '[-] Download failed. Wayback may return 429 for the current VPN exit IP.' -ForegroundColor Yellow
    Write-Host '    If Cloudflare WARP is installed, try a per-request SOCKS proxy:' -ForegroundColor Yellow
    Write-Host "      & 'C:\Program Files\Cloudflare\Cloudflare WARP\warp-cli.exe' mode proxy"
    Write-Host "      & 'C:\Program Files\Cloudflare\Cloudflare WARP\warp-cli.exe' connect"
    Write-Host '      .\ManageEngine\linux\fetch_installer.ps1 -Proxy socks5h://127.0.0.1:40000'
    exit $LASTEXITCODE
}

$file = Get-Item -LiteralPath $partFile
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $partFile).Hash
if ($file.Length -ne $size -or $hash -ne $sha256) {
    Write-Host '[-] Verification failed.' -ForegroundColor Red
    Write-Host "    size: $($file.Length) (expected $size)"
    Write-Host "    sha256: $hash (expected $sha256)"
    exit 1
}
Move-Item -LiteralPath $partFile -Destination $OutFile -Force
Write-Host "[+] Installer verified: $OutFile" -ForegroundColor Green
