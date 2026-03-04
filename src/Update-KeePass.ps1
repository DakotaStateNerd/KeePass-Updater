<#
.SYNOPSIS
    Updates KeePass to the latest version available from the official KeePass website.

.DESCRIPTION
    This script downloads and installs the latest version of KeePass2, bypassing WinGet's 
    slower update cycle. It compares the installed version with the latest available version,
    downloads the MSI installer, and performs the update.

.PARAMETER InstallPath
    The path where KeePass is installed. Defaults to C:\Program Files\KeePass Password Safe 2

.PARAMETER DownloadPath
    The directory where the installer will be downloaded. Defaults to $env:TEMP

.PARAMETER Force
    If specified, downloads and installs even if the installed version matches the latest version.

.PARAMETER PassiveModeInstall
    If specified, uses passive installation mode (/passive) instead of silent mode (/quiet).
    Shows progress but does not prompt for user input.

.EXAMPLE
    .\Update-KeePass.ps1

.EXAMPLE
    .\Update-KeePass.ps1 -Force -PassiveModeInstall

.NOTES
    Requires admin privileges to update the KeePass installation.
    KeePass should be closed before running this script.

#>

[CmdletBinding()]
param(
    [string]$InstallPath = (Get-Item 'HKLM:\Software\Wow6432Node\KeePass' -ErrorAction SilentlyContinue | 
        Get-ItemProperty -Name Path -ErrorAction SilentlyContinue).Path,
    
    [string]$DownloadPath = $env:TEMP,
    
    [switch]$Force,
    
    [switch]$PassiveModeInstall
)

# Set strict error handling
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Default path if registry lookup fails
if ([string]::IsNullOrEmpty($InstallPath)) {
    $InstallPath = 'C:\Program Files\KeePass Password Safe 2'
}

# Logging setup
$logPath = Join-Path -Path $DownloadPath -ChildPath 'KeePass-Update.log'

function Write-Log {
    param(
        [string]$Message,
        [ValidateSet('Info', 'Warning', 'Error')]
        [string]$Level = 'Info'
    )
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $logMessage = "[$timestamp] [$Level] $Message"
    
    Add-Content -Path $logPath -Value $logMessage -ErrorAction SilentlyContinue
    
    switch ($Level) {
        'Info' { Write-Host $Message -ForegroundColor Green }
        'Warning' { Write-Host $Message -ForegroundColor Yellow }
        'Error' { Write-Host $Message -ForegroundColor Red }
    }
}

function Get-InstalledKeePassVersion {
    param([string]$Path)
    
    try {
        if (-not (Test-Path -Path $Path)) {
            Write-Log "KeePass installation not found at: $Path" -Level Warning
            return $null
        }
        
        $exePath = Join-Path -Path $Path -ChildPath 'KeePass.exe'
        
        if (-not (Test-Path -Path $exePath)) {
            Write-Log "KeePass.exe not found at: $exePath" -Level Warning
            return $null
        }
        
        $fileVersion = (Get-Item -Path $exePath).VersionInfo.ProductVersion
        Write-Log "Installed KeePass version: $fileVersion"
        
        return $fileVersion
    }
    catch {
        Write-Log "Error getting installed version: $_" -Level Error
        return $null
    }
}

function Get-LatestKeePassVersion {
    try {
        Write-Log "Fetching latest KeePass version from official source..."
        
        # Get the download page content
        $response = Invoke-WebRequest -Uri 'https://keepass.info/download.html' -ErrorAction Stop
        
        # Parse version from the page - looking for pattern like "2.61" in the MSI download link
        if ($response.Content -match 'KeePass-2\.(\d+)\.msi') {
            $version = "2.$($matches[1])"
            Write-Log "Latest KeePass version available: $version"
            return $version
        }
        
        Write-Log "Could not parse version from KeePass download page" -Level Warning
        return $null
    }
    catch {
        Write-Log "Error fetching latest version: $_" -Level Error
        return $null
    }
}

function Get-KeePassDownloadUrl {
    param([string]$Version)
    
    try {
        # SourceForge /download endpoint works with curl/wget which follow redirects automatically
        # According to SourceForge documentation: https://sourceforge.net/blog/download-ninja/
        $downloadUrl = "https://sourceforge.net/projects/keepass/files/KeePass%202.x/$Version/KeePass-$Version-Setup.exe/download"
        
        Write-Log "Download URL: $downloadUrl"
        Write-Log "Note: curl.exe will automatically follow redirects to the actual mirror"
        
        return $downloadUrl
    }
    catch {
        Write-Log "Error constructing download URL: $_" -Level Error
        return $null
    }
}

function Test-ValidInstallerFile {
    param([string]$FilePath)
    
    <#
    Validates KeePass installer files (Setup.exe or MSI)
    - .exe files are PE (Portable Executable) format starting with "MZ"
    - .msi files are OLE compound documents starting with D0 CF 11 E0
    Also detects and rejects HTML redirect pages
    #>
    
    try {
        if (-not (Test-Path -Path $FilePath)) {
            return $false
        }
        
        $fileItem = Get-Item -Path $FilePath
        $fileSizeMB = $fileItem.Length / 1MB
        
        # Check if file is suspiciously small (likely HTML redirect page)
        if ($fileItem.Length -lt 50KB) {
            Write-Log "File size suspiciously small ($([Math]::Round($fileSizeMB, 2)) MB). Likely a redirect page." -Level Warning
            
            # Try to read first few bytes as text to detect HTML
            try {
                $fileBytes = [System.IO.File]::ReadAllBytes($FilePath)
                $fileHeader = [System.Text.Encoding]::ASCII.GetString($fileBytes[0..99])
                
                if ($fileHeader -match '<html|<!DOCTYPE|<meta|<script|<body|SourceForge|cf_clearance') {
                    Write-Log "File contains HTML/JavaScript content. This is likely a SourceForge redirect page." -Level Error
                    Write-Log "File header: $($fileHeader.Substring(0, [Math]::Min(200, $fileHeader.Length)))..." -Level Warning
                    return $false
                }
            }
            catch {
                # If we can't read as text, continue to binary check
            }
            
            return $false
        }
        
        # Check minimum file size (reject obviously corrupted files, but allow compact installers)
        if ($fileItem.Length -lt 500KB) {
            Write-Log "File size too small ($([Math]::Round($fileSizeMB, 2)) MB). Likely not a valid KeePass installer." -Level Warning
            return $false
        }
        
        # Read first 4 bytes to check file signature
        $bytes = [byte[]]::new(4)
        $fileStream = [System.IO.File]::OpenRead($FilePath)
        $fileStream.Read($bytes, 0, 4) | Out-Null
        $fileStream.Close()
        
        # Check for PE (Portable Executable) signature: 4D 5A ("MZ")
        if ($bytes[0] -eq 0x4D -and $bytes[1] -eq 0x5A) {
            Write-Log "Setup.exe file signature validated successfully (PE executable)"
            return $true
        }
        
        # Check for OLE compound document signature: D0 CF 11 E0 (for MSI files)
        if ($bytes[0] -eq 0xD0 -and $bytes[1] -eq 0xCF -and $bytes[2] -eq 0x11 -and $bytes[3] -eq 0xE0) {
            Write-Log "MSI file signature validated successfully (OLE compound document)"
            return $true
        }
        
        # Neither valid signature found
        Write-Log "Invalid installer file signature. File is not a valid executable or MSI." -Level Warning
        Write-Log "File signature bytes: $(("{0:X2}" -f $bytes[0]) + ' ' + ("{0:X2}" -f $bytes[1]) + ' ' + ("{0:X2}" -f $bytes[2]) + ' ' + ("{0:X2}" -f $bytes[3]))" -Level Warning
        
        # Extra check for common non-binary signatures
        $sigString = [System.Text.Encoding]::ASCII.GetString($bytes)
        if ($sigString -match '[<#%]') {
            Write-Log "File appears to be text-based (HTML, JavaScript, or script)." -Level Error
        }
        
        return $false
    }
    catch {
        Write-Log "Error validating installer file: $_" -Level Error
        return $false
    }
}

function Download-KeePassInstaller {
    param(
        [string]$Url,
        [string]$DestinationPath,
        [int]$MaxRetries = 3
    )
    
    try {
        # Extract version from URL to use as filename (e.g., "2.61" from the URL)
        if ($Url -match 'KeePass%202\.x/([\d.]+)/') {
            $version = $matches[1]
            $fileName = "KeePass-$version-Setup.exe"
        }
        else {
            $fileName = Split-Path -Path $Url -Leaf
        }
        
        $installerPath = Join-Path -Path $DestinationPath -ChildPath $fileName
        
        Write-Log "Downloading KeePass installer to: $installerPath"
        
        $retryCount = 0
        $downloaded = $false
        
        while (-not $downloaded -and $retryCount -lt $MaxRetries) {
            try {
                # Try using curl.exe (available on Windows 10+) which handles SourceForge redirects properly
                # curl with -L follows redirects, -o specifies output file
                $curlPath = (Get-Command curl.exe -ErrorAction SilentlyContinue).Source
                
                if ($curlPath) {
                    Write-Log "Using curl.exe for download (handles SourceForge redirects properly)"
                    & curl.exe -L -o $installerPath $Url --max-time 300 --progress-bar
                    
                    if ($LASTEXITCODE -eq 0 -and (Test-Path $installerPath)) {
                        $downloaded = $true
                    }
                    else {
                        throw "curl.exe failed with exit code $LASTEXITCODE"
                    }
                }
                else {
                    # Fallback to Invoke-WebRequest if curl not available
                    Write-Log "curl.exe not found, using Invoke-WebRequest"
                    $webRequestParams = @{
                        Uri = $Url
                        OutFile = $installerPath
                        MaximumRedirection = 10
                        UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
                        ErrorAction = 'Stop'
                    }
                    
                    Invoke-WebRequest @webRequestParams
                    $downloaded = $true
                }
            }
            catch {
                $retryCount++
                if ($retryCount -lt $MaxRetries) {
                    Write-Log "Download attempt $retryCount failed. Retrying in 5 seconds..." -Level Warning
                    Start-Sleep -Seconds 5
                }
                else {
                    throw $_
                }
            }
        }
        
        if (Test-Path -Path $installerPath) {
            $fileItem = Get-Item -Path $installerPath
            $fileSize = $fileItem.Length / 1MB
            Write-Log "Downloaded successfully. File size: $([Math]::Round($fileSize, 2)) MB"
            
            # Validate the downloaded file is actually a valid installer (Setup.exe or MSI)
            if (Test-ValidInstallerFile -FilePath $installerPath) {
                return $installerPath
            }
            else {
                Write-Log "Downloaded file failed validation. It may be corrupted or a redirect page (likely HTML)." -Level Error
                
                # Log the actual file content type for debugging
                if ($fileSize -lt 1) {
                    $fileContent = Get-Content -Path $installerPath -Raw -ErrorAction SilentlyContinue
                    if ($fileContent -match '<html|<!DOCTYPE|<meta|<script') {
                        Write-Log "File appears to be HTML/redirect content instead of binary" -Level Error
                    }
                }
                
                Remove-Item -Path $installerPath -Force -ErrorAction SilentlyContinue
                return $null
            }
        }
    }
    catch {
        Write-Log "Error downloading installer: $_" -Level Error
        return $null
    }
}

function Install-KeePassUpdate {
    param(
        [string]$InstallerPath,
        [switch]$PassiveMode
    )
    
    try {
        if (-not (Test-Path -Path $InstallerPath)) {
            Write-Log "Installer not found: $InstallerPath" -Level Error
            return $false
        }
        
        # Check if KeePass is running and prompt to close it
        $keepassProcess = Get-Process -Name 'KeePass' -ErrorAction SilentlyContinue
        if ($keepassProcess) {
            Write-Log "KeePass is currently running. Attempting to close it gracefully..." -Level Warning
            Stop-Process -Name 'KeePass' -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            
            # Check again after attempting to close
            $keepassProcess = Get-Process -Name 'KeePass' -ErrorAction SilentlyContinue
            if ($keepassProcess) {
                Write-Log "Could not close KeePass gracefully. Forcing closure..." -Level Warning
                Stop-Process -Name 'KeePass' -Force -ErrorAction SilentlyContinue
                Start-Sleep -Seconds 2
            }
        }
        
        # Determine installer type and set up appropriate installation arguments
        $installerFileName = Split-Path -Path $InstallerPath -Leaf
        
        if ($installerFileName -match '\.exe$') {
            # Setup.exe (NSIS installer) - try multiple silent install parameters
            Write-Log "Detected Setup.exe installer type"
            
            # Try different silent install parameters for NSIS installers
            # Common parameters: /S, /VERYSILENT, /SILENT, /QUIET
            $silentParams = @('/S', '/VERYSILENT', '/SILENT', '/QUIET')
            
            $installSuccess = $false
            foreach ($param in $silentParams) {
                Write-Log "Trying silent install parameter: $param"
                
                try {
                    # Log the full command being executed
                    $fullCommand = "`"$InstallerPath`" $param"
                    Write-Log "Executing: $fullCommand"
                    
                    # Use call operator (&) for better compatibility with NSIS installers
                    & $InstallerPath $param
                    
                    # Get the exit code from the last external command
                    $exitCode = $LASTEXITCODE
                    Write-Log "Process exit code: $exitCode"
                    
                    if ($exitCode -eq 0) {
                        Write-Log "KeePass installation completed successfully with parameter: $param"
                        $installSuccess = $true
                        break
                    }
                    else {
                        Write-Log "Parameter $param failed with exit code: $exitCode" -Level Warning
                    }
                }
                catch {
                    Write-Log "Error trying parameter $param : $_" -Level Warning
                }
            }
            
            if (-not $installSuccess) {
                Write-Log "All silent install parameters failed. Trying interactive install..." -Level Warning
                # Fall back to interactive install if silent fails
                Write-Log "Executing interactive install: `"$InstallerPath`""
                
                & $InstallerPath
                
                # Get the exit code from the last external command
                $exitCode = $LASTEXITCODE
                Write-Log "Interactive install exit code: $exitCode"
                
                if ($exitCode -eq 0) {
                    Write-Log "Interactive installation completed successfully"
                    $installSuccess = $true
                }
                else {
                    Write-Log "Interactive installation also failed with exit code: $exitCode" -Level Error
                }
            }
            
            if ($installSuccess) {
                return $true
            }
            else {
                Write-Log "All installation attempts failed" -Level Error
                return $false
            }
        }
        else {
            # MSI installer - use msiexec parameters
            Write-Log "Detected MSI installer type"
            
            $installArgs = @(
                '/i',
                $InstallerPath,
                '/norestart',
                '/l*vx',
                (Join-Path -Path $DownloadPath -ChildPath 'KeePass-Install-Log.txt')
            )
            
            if ($PassiveMode) {
                $installArgs += '/passive'
                Write-Log "Starting KeePass installation in passive mode..."
            }
            else {
                $installArgs += '/quiet'
                Write-Log "Starting KeePass installation in silent mode..."
            }
            
            # Execute MSI installer
            $process = Start-Process -FilePath 'msiexec.exe' -ArgumentList $installArgs -NoNewWindow -PassThru -Wait
        }
        
        if ($process.ExitCode -eq 0) {
            Write-Log "KeePass installation completed successfully"
            return $true
        }
        else {
            # Provide detailed error information for common error codes
            # Setup.exe (NSIS) typically uses 0 for success, any other value for failure
            # MSI errors have specific codes documented by Windows
            $errorMessage = switch ($process.ExitCode) {
                1603 { "General installation error" }
                1620 { "Failed to open the installation package. The file may be corrupted or not valid." }
                1622 { "Error opening installation log file" }
                1640 { "Installation language not supported" }
                3010 { "Installation succeeded but requires a system restart" }
                default { "Installation failed. Check logs for details." }
            }
            
            Write-Log "Installation failed with exit code: $($process.ExitCode) - $errorMessage" -Level Error
            Write-Log "Check the detailed installation log: $(Join-Path -Path $DownloadPath -ChildPath 'KeePass-Install-Log.txt')" -Level Error
            return $false
        }
    }
    catch {
        Write-Log "Error during installation: $_" -Level Error
        return $false
    }
}

function Test-AdminPrivileges {
    $currentPrincipal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    return $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Main execution
Write-Log "=== KeePass Update Script Started ==="
Write-Log "Install path: $InstallPath"
Write-Log "Download path: $DownloadPath"

# Check for admin privileges
if (-not (Test-AdminPrivileges)) {
    Write-Log "This script requires administrator privileges. Please run as administrator." -Level Error
    exit 1
}

# Get installed version
$installedVersion = Get-InstalledKeePassVersion -Path $InstallPath

if ([string]::IsNullOrEmpty($installedVersion)) {
    Write-Log "KeePass is not currently installed. Proceeding with fresh installation." -Level Warning
    $installedVersion = "Not installed"
}
else {
    Write-Log "Found installed KeePass version: $installedVersion"
}

# Get latest version
$latestVersion = Get-LatestKeePassVersion

if ([string]::IsNullOrEmpty($latestVersion)) {
    Write-Log "Could not determine latest KeePass version from online source." -Level Error
    exit 1
}

# Compare versions
if ($installedVersion -eq $latestVersion -and -not $Force -and $installedVersion -ne "Not installed") {
    Write-Log "KeePass is already up to date (v$installedVersion). No update needed."
    exit 0
}

if ($installedVersion -ne $latestVersion -and $installedVersion -ne "Not installed") {
    Write-Log "Update available: v$installedVersion → v$latestVersion"
}
elseif ($installedVersion -eq "Not installed") {
    Write-Log "Installing KeePass v$latestVersion"
}
elseif ($Force) {
    Write-Log "Force update requested. Proceeding with reinstall of v$latestVersion"
}

# Get download URL
$downloadUrl = Get-KeePassDownloadUrl -Version $latestVersion

if ([string]::IsNullOrEmpty($downloadUrl)) {
    Write-Log "Could not determine download URL for version $latestVersion" -Level Error
    exit 1
}

        # Download installer (with automatic retries on failure)
        $installerPath = Download-KeePassInstaller -Url $downloadUrl -DestinationPath $DownloadPath -MaxRetries 3

        if ([string]::IsNullOrEmpty($installerPath)) {
            Write-Log "Failed to download KeePass installer" -Level Error
            exit 1
        }

        # Install the update
        $installSuccess = Install-KeePassUpdate -InstallerPath $installerPath

if ($installSuccess) {
    Write-Log "KeePass has been successfully updated to v$latestVersion"
    
    # Clean up installer
    try {
        Remove-Item -Path $installerPath -Force -ErrorAction SilentlyContinue
        Write-Log "Installer file cleaned up"
    }
    catch {
        Write-Log "Could not delete installer file, but update succeeded" -Level Warning
    }
    
    Write-Log "=== KeePass Update Script Completed Successfully ==="
    exit 0
}
else {
    Write-Log "Failed to install KeePass update" -Level Error
    Write-Log "=== KeePass Update Script Failed ==="
    exit 1
}
