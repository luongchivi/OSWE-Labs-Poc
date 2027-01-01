[CmdletBinding()]
param(
    [string]$Url = 'https://web.archive.org/web/20231108135332id_/https://archives.manageengine.com/applications_manager/12900/ManageEngine_ApplicationsManager.exe',
    [string]$Proxy = '',
    [string]$OutFile = ''
)

$ErrorActionPreference = 'Stop'
$size = 83543144
$sha256 = '806635779E5C05B275FC6201968E7E24C522DE24F2123AD5AED4D8AC8C347A39'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutFile) {
    $OutFile = Join-Path $root 'vendor\ManageEngine_ApplicationsManager.exe'
}

if (Test-Path -LiteralPath $OutFile) {
    $existing = Get-Item -LiteralPath $OutFile
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $OutFile).Hash
    if ($existing.Length -eq $size -and $hash -eq $sha256) {
        Write-Host "[+] Windows installer already present and verified: $OutFile"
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
    '--fail', '--location', '--silent', '--show-error',
    '--retry', '30', '--retry-all-errors', '--retry-delay', '5',
    '--speed-time', '90', '--speed-limit', '1000', '--continue-at', '-',
    '-A', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    '--output', $partFile, $Url
)
if ($Proxy) {
    $curlArgs = @('--proxy', $Proxy) + $curlArgs
}

Write-Host '[*] Downloading ManageEngine Applications Manager 12.9 build 12900 for Windows...'
Write-Host "[*] Source: $Url"
& curl.exe @curlArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "[-] curl exited with code $LASTEXITCODE." -ForegroundColor Red
    exit 1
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
Write-Host "[+] Windows installer verified: $OutFile" -ForegroundColor Green
