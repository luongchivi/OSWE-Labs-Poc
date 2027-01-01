# First-start driver for ManageEngine Applications Manager 12.9 on Windows.
#
# The 2016 product asks the first terminal for EULA acceptance and a license
# selection. A Windows Service has no stdin, so the service will wait forever at
# "Do you accept the LICENSE AGREEMENT". Run the bundled Tanuki wrapper in
# console mode here, answer each prompt when it appears, and let the product
# persist its licence state. Subsequent Windows Service starts can then use the
# normal service entry point.
$ErrorActionPreference = 'Stop'

$Root = 'C:\Program Files (x86)\ManageEngine\AppManager12'
$Work = Join-Path $Root 'working'
$Wrapper = Join-Path $Work 'wrapper.exe'
$WrapperLog = Join-Path $Root 'logs\wrapper.log'
$DriverLog = 'C:\oswe\me-firststart.log'

function Write-Log([string]$Message) {
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss.fff'), $Message
    Add-Content -LiteralPath $DriverLog -Value $line -Encoding ASCII
}

if (Test-Path -LiteralPath $DriverLog) {
    Remove-Item -LiteralPath $DriverLog -Force
}
Write-Log 'first-start driver launching wrapper in console mode'

$startInfo = New-Object System.Diagnostics.ProcessStartInfo
$startInfo.FileName = $Wrapper
$startInfo.Arguments = '-c conf\wrapper.conf'
$startInfo.WorkingDirectory = $Work
$startInfo.UseShellExecute = $false
$startInfo.CreateNoWindow = $true
$startInfo.RedirectStandardInput = $true
$startInfo.RedirectStandardOutput = $true
$startInfo.RedirectStandardError = $true

$process = New-Object System.Diagnostics.Process
$process.StartInfo = $startInfo
[void]$process.Start()
$process.StandardInput.AutoFlush = $true

# Drain the child pipes so a full pipe buffer cannot block the JVM. The
# prompts themselves are read from the wrapper log file below.
$null = $process.StandardOutput.ReadToEndAsync()
$null = $process.StandardError.ReadToEndAsync()
Write-Log ("wrapper console started, pid={0}" -f $process.Id)

$position = 0L
if (Test-Path -LiteralPath $WrapperLog) {
    $position = (Get-Item -LiteralPath $WrapperLog).Length
}
$buffer = ''
$sawSuccess = $false

while (-not $process.HasExited) {
    try {
        if (Test-Path -LiteralPath $WrapperLog) {
            $stream = [System.IO.File]::Open(
                $WrapperLog,
                [System.IO.FileMode]::Open,
                [System.IO.FileAccess]::Read,
                [System.IO.FileShare]::ReadWrite)
            try {
                $length = $stream.Length
                if ($length -lt $position) {
                    $position = 0L
                    $buffer = ''
                }
                if ($length -gt $position) {
                    $stream.Position = $position
                    $count = [int]($length - $position)
                    $bytes = New-Object byte[] $count
                    $read = $stream.Read($bytes, 0, $count)
                    $position += $read
                    if ($read -gt 0) {
                        $text = [System.Text.Encoding]::UTF8.GetString($bytes, 0, $read)
                        $buffer += $text
                        Add-Content -LiteralPath $DriverLog -Value $text -Encoding UTF8
                        if ($buffer.Length -gt 131072) {
                            $buffer = $buffer.Substring($buffer.Length - 65536)
                        }
                    }
                }
            } finally {
                $stream.Close()
            }
        }

        # Handle prompts in the order they appeared, mirroring the Linux
        # pty_driver.py used by the ManageEngine Linux lab.
        while ($true) {
            $markerEnter = 'Press Enter to continue...'
            $markerAccept = 'Do you accept the LICENSE AGREEMENT'
            $markerOption = 'Choose an Option ::'
            $iEnter = $buffer.IndexOf($markerEnter)
            $iAccept = $buffer.IndexOf($markerAccept)
            $iOption = $buffer.IndexOf($markerOption)
            $first = -1
            foreach ($index in @($iEnter, $iAccept, $iOption)) {
                if ($index -ge 0 -and ($first -lt 0 -or $index -lt $first)) {
                    $first = $index
                }
            }
            if ($first -lt 0) {
                break
            }

            if ($first -eq $iEnter) {
                Write-Log 'answering pager with Enter'
                $process.StandardInput.WriteLine('')
                $buffer = $buffer.Substring($iEnter + $markerEnter.Length)
            } elseif ($first -eq $iAccept) {
                Write-Log 'accepting the LICENSE AGREEMENT'
                $process.StandardInput.WriteLine('y')
                $buffer = $buffer.Substring($iAccept + $markerAccept.Length)
            } else {
                $beforeStart = [Math]::Max(0, $iOption - 800)
                $before = $buffer.Substring($beforeStart, $iOption - $beforeStart)
                if ($before.Contains('Press f to start')) {
                    $answer = 'f'
                } else {
                    $answer = 't'
                }
                Write-Log ("choosing license option '{0}'" -f $answer)
                $process.StandardInput.WriteLine($answer)
                $buffer = $buffer.Substring($iOption + $markerOption.Length)
            }
            Start-Sleep -Milliseconds 300
        }

        if (-not $sawSuccess -and $buffer -match 'Applications Manager started successfully') {
            $sawSuccess = $true
            Write-Log 'server reported startup success; keeping console wrapper alive'
        }
    } catch {
        Write-Log ("driver loop error: {0}" -f $_.Exception.Message)
    }
    Start-Sleep -Milliseconds 500
}

Write-Log ("wrapper exited with code {0}" -f $process.ExitCode)
