[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Command = 'status',
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Python = Join-Path $RepositoryRoot 'venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $Python)) {
    $Python = 'python'
}

if ($Command -in @('import', 'import-ova')) {
    $ImportScript = Join-Path $PSScriptRoot 'import-ova.ps1'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ImportScript @Rest
    exit $LASTEXITCODE
}

& $Python (Join-Path $PSScriptRoot 'lab_ctl.py') $Command @Rest
exit $LASTEXITCODE
