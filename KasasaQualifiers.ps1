
# Set file location and name
$fileLocation = "C:\KFCU_SSIS\Live\KasasaQualifiersForMarketing"
$fileName = "KasasaQualifiersForMarketing.py"

Set-Location -Path $fileLocation

# Resolve script path
$pythonScriptPath = Join-Path $fileLocation $fileName
if (-Not (Test-Path $pythonScriptPath)) {
    Write-Output "Python script not found at $pythonScriptPath"
    exit 1
}

# Resolve virtual environment path (.venv only)
$pythonExe = Join-Path $fileLocation ".venv\Scripts\python.exe"
if (-Not (Test-Path $pythonExe)) {
    Write-Output "No .venv python.exe found at $pythonExe"
    exit 1
}

$maxRetries = 3
$retryCount = 0
$success = $false


while ($retryCount -lt $maxRetries -and -not $success) {
    $process = Start-Process -FilePath $pythonExe -ArgumentList @($pythonScriptPath) -NoNewWindow -PassThru -Wait
    if ($process.ExitCode -eq 0) {
        Write-Output "Python script completed successfully"
        $success = $true
    } elseif ($process.ExitCode -eq 2) {
        Write-Output "Python script failed with a non-retryable error (exit code 2). Aborting retries."
        break
    } else {
        Write-Output "Python script failed with exit code $($process.ExitCode). Retrying ($($retryCount + 1)/$maxRetries)..."
        $retryCount++
        Start-Sleep -Seconds 10
    }
}

if (-not $success) {
    Write-Output "Python script failed after $maxRetries attempts."
    exit 1
} else {
    exit 0
}