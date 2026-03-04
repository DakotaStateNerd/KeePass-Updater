# Simple test script to install KeePass manually
# Run this as administrator to test installation

param(
    [string]$InstallerPath = "C:\Users\David\AppData\Local\Temp\KeePass-2.61-Setup.exe"
)

Write-Host "Testing KeePass installation..." -ForegroundColor Green
Write-Host "Installer path: $InstallerPath" -ForegroundColor Yellow

if (-not (Test-Path $InstallerPath)) {
    Write-Host "Installer not found at: $InstallerPath" -ForegroundColor Red
    exit 1
}

# Check file size
$fileSize = (Get-Item $InstallerPath).Length / 1MB
Write-Host "File size: $([Math]::Round($fileSize, 2)) MB" -ForegroundColor Yellow

# Try different silent install parameters
$silentParams = @('/S', '/VERYSILENT', '/SILENT', '/QUIET')

foreach ($param in $silentParams) {
    Write-Host "Trying parameter: $param" -ForegroundColor Cyan

    try {
        & $InstallerPath $param
        $exitCode = $LASTEXITCODE
        Write-Host "Exit code: $exitCode" -ForegroundColor Yellow

        if ($exitCode -eq 0) {
            Write-Host "SUCCESS with parameter: $param" -ForegroundColor Green
            exit 0
        }
    }
    catch {
        Write-Host "Error with $param : $_" -ForegroundColor Red
    }
}

Write-Host "All silent parameters failed. Trying interactive install..." -ForegroundColor Yellow
& $InstallerPath
$exitCode = $LASTEXITCODE
Write-Host "Interactive install exit code: $exitCode" -ForegroundColor Yellow

if ($exitCode -eq 0) {
    Write-Host "Interactive install succeeded!" -ForegroundColor Green
} else {
    Write-Host "Interactive install also failed!" -ForegroundColor Red
}