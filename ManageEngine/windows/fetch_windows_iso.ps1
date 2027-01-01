[CmdletBinding()]
param(
    [string]$Url = 'https://download.microsoft.com/download/6/2/A/62A76ABB-9990-4EFC-A4FE-C7D698DAEB96/9600.17050.WINBLUE_REFRESH.140317-1640_X64FRE_SERVER_EVAL_EN-US-IR3_SSS_X64FREE_EN-US_DV9.ISO',
    [string]$Proxy = '',
    [string]$OutFile = ''
)

$ErrorActionPreference = 'Stop'
$size = 4542291968
$sha256 = '6612B5B1F53E845AACDF96E974BB119A3D9B4DCB5B82E65804AB7E534DC7B4D5'
$RepoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if (-not $OutFile) {
    $OutFile = Join-Path $RepoRoot '_lab-assets\ManageEngine\windows\iso\Windows_Server_2012_R2_EVAL_EN-US.ISO'
}

if (Test-Path -LiteralPath $OutFile) {
    $existing = Get-Item -LiteralPath $OutFile
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $OutFile).Hash
    if ($existing.Length -eq $size -and $hash -eq $sha256) {
        Write-Host "[+] Windows Server 2012 R2 Evaluation ISO already present and verified: $OutFile"
        exit 0
    }
    Write-Host '[*] Existing ISO is incomplete or has a different hash; downloading a new copy.'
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
    '--retry', '10', '--retry-all-errors', '--retry-delay', '5',
    '--speed-time', '120', '--speed-limit', '1000', '--continue-at', '-',
    '-A', 'Mozilla/5.0',
    '--output', $partFile, $Url
)
if ($Proxy) {
    $curlArgs = @('--proxy', $Proxy) + $curlArgs
}

Write-Host '[*] Downloading official Windows Server 2012 R2 Evaluation ISO (about 4.5 GB)...'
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
Write-Host "[+] Windows Server 2012 R2 Evaluation ISO verified: $OutFile" -ForegroundColor Green
