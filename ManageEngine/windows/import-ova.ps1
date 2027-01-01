[CmdletBinding()]
param(
    [string]$OvaPath = '',
    [string]$DriveFileId = '',
    [string]$VmDir = '',
    [string]$OvfTool = 'C:\Program Files (x86)\VMware\VMware Workstation\OVFTool\ovftool.exe',
    [switch]$Force,
    [switch]$NoStart,
    [switch]$SkipVerify
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$ManifestPath = Join-Path $PSScriptRoot 'ova-manifest.json'
$Manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

$Python = Join-Path $RepoRoot 'venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $Python)) {
    $Python = (Get-Command python -ErrorAction Stop).Source
}

$OvaDir = Join-Path $RepoRoot '_lab-assets\ManageEngine\windows\ova'
if (-not $OvaPath) {
    $OvaPath = Join-Path $OvaDir $Manifest.file_name
}
if (-not $DriveFileId) {
    $DriveFileId = [string]$Manifest.drive_file_id
}

$VmBase = Join-Path $RepoRoot '_lab-assets\ManageEngine\windows\vm'
if (-not $VmDir) {
    $VmDir = Join-Path $VmBase 'ManageEngine-Win2012R2'
}
$Vmx = Join-Path $VmDir 'ManageEngine-Win2012R2.vmx'

function Get-Sha256([string]$Path) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash
}

function Test-Ova($Path) {
    if (-not (Test-Path -LiteralPath $Path)) {
        return $false
    }
    if ($SkipVerify) {
        return $true
    }
    $file = Get-Item -LiteralPath $Path
    if ($file.Length -ne [int64]$Manifest.size_bytes) {
        Write-Host "[-] Size mismatch: $($file.Length), expected $($Manifest.size_bytes)" -ForegroundColor Red
        return $false
    }
    $hash = Get-Sha256 $Path
    if ($hash -ne ([string]$Manifest.sha256).ToUpperInvariant()) {
        Write-Host "[-] SHA-256 mismatch: $hash" -ForegroundColor Red
        return $false
    }
    return $true
}

if (-not (Test-Path -LiteralPath $OvfTool)) {
    Write-Host "[-] ovftool.exe not found: $OvfTool" -ForegroundColor Red
    Write-Host '    Install VMware Workstation (it bundles OVFTool) or pass -OvfTool <path>.'
    exit 1
}

if (-not (Test-Ova $OvaPath)) {
    if (Test-Path -LiteralPath $OvaPath) {
        Write-Host '[-] Existing OVA failed verification; refusing to import it.' -ForegroundColor Red
        exit 1
    }
    if (-not $DriveFileId) {
        Write-Host '[-] OVA is not present and no Google Drive file id is configured.' -ForegroundColor Red
        Write-Host "    Put the OVA at $OvaPath or pass -DriveFileId <id>."
        exit 1
    }
    Write-Host "[*] Downloading OVA from Google Drive id $DriveFileId ..."
    New-Item -ItemType Directory -Path (Split-Path -Parent $OvaPath) -Force | Out-Null
    $part = "$OvaPath.part"
    & $Python -m gdown $DriveFileId -O $part --continue --retries 10
    if ($LASTEXITCODE -ne 0) {
        Write-Host '[-] gdown failed. Ensure gdown is installed:' -ForegroundColor Red
        Write-Host "    $Python -m pip install -r `"$RepoRoot\ManageEngine\windows\requirements.txt`""
        Write-Host '    Also ensure the Drive file is shared with anyone holding the link.'
        exit 1
    }
    if (-not (Test-Ova $part)) {
        Write-Host "[-] Downloaded OVA failed verification; kept $part for inspection." -ForegroundColor Red
        exit 1
    }
    Move-Item -LiteralPath $part -Destination $OvaPath -Force
}

if (Test-Path -LiteralPath $Vmx) {
    if (-not $Force) {
        Write-Host "[+] Lab VM already imported: $Vmx"
        if (-not $NoStart) {
            & $Python (Join-Path $PSScriptRoot 'lab_ctl.py') --vmx $Vmx start
        }
        exit $LASTEXITCODE
    }

    $resolvedBase = (Resolve-Path -LiteralPath $VmBase).Path
    $resolvedVm = (Resolve-Path -LiteralPath $VmDir).Path
    if (-not $resolvedVm.StartsWith($resolvedBase, [StringComparison]::OrdinalIgnoreCase)) {
        Write-Host "[-] Refusing to remove a VM outside $resolvedBase" -ForegroundColor Red
        exit 1
    }
    $running = & $Python (Join-Path $PSScriptRoot 'lab_ctl.py') --vmx $Vmx status 2>&1 | Select-String 'VM running: yes'
    if ($running) {
        Write-Host '[-] The existing lab VM is still running. Stop it before using -Force.' -ForegroundColor Red
        exit 1
    }
    Write-Host "[*] Removing previous imported VM at $resolvedVm"
    Remove-Item -LiteralPath $resolvedVm -Recurse -Force
}

New-Item -ItemType Directory -Path $VmDir -Force | Out-Null
Write-Host "[*] Importing $OvaPath"
& $OvfTool --sourceType=OVA --targetType=VMX --name=ManageEngine-Win2012R2 --overwrite $OvaPath $Vmx
if ($LASTEXITCODE -ne 0) {
    Write-Host '[-] ovftool import failed.' -ForegroundColor Red
    exit $LASTEXITCODE
}

# The OVF import generates a new MAC. The lab controller finds the guest via
# DHCP by MAC, so pin the same MAC as the documented lab VM.
$lines = Get-Content -LiteralPath $Vmx -Encoding UTF8
$out = New-Object System.Collections.Generic.List[string]
$hasMac = $false
foreach ($line in $lines) {
    if ($line -match '^ethernet0\.addressType\s*=') {
        $out.Add('ethernet0.addressType = "static"')
    } elseif ($line -match '^ethernet0\.address\s*=') {
        $out.Add("ethernet0.address = `"$($Manifest.mac)`"")
        $hasMac = $true
    } elseif ($line -match '^ethernet0\.connectionType\s*=') {
        $out.Add('ethernet0.connectionType = "nat"')
    } elseif ($line -match '^ethernet0\.startConnected\s*=') {
        $out.Add('ethernet0.startConnected = "TRUE"')
    } elseif ($line -match '^RemoteDisplay\.vnc\.') {
        # OVA intentionally ships without a VNC listener.
    } elseif ($line -match '^sata0:[01]\.') {
        # ISO/autounattend CD-ROMs are not part of the portable lab image.
    } else {
        $out.Add($line)
    }
}
if (-not $hasMac) {
    $addrIndex = $out.IndexOf('ethernet0.addressType = "static"')
    if ($addrIndex -ge 0) {
        $out.Insert($addrIndex + 1, "ethernet0.address = `"$($Manifest.mac)`"")
    }
}
[System.IO.File]::WriteAllLines($Vmx, $out, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "[+] Imported VM: $Vmx"
if ($NoStart) {
    exit 0
}
Write-Host '[*] Starting the imported lab VM ...'
& $Python (Join-Path $PSScriptRoot 'lab_ctl.py') --vmx $Vmx start
exit $LASTEXITCODE
