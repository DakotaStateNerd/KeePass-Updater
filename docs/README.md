# KeePass Updater

A PowerShell script to automatically download and update KeePass2 to the latest version directly from the official KeePass website, bypassing WinGet's slower update cycle.

## Features

- **SourceForge downloads**: Downloads directly from SourceForge (bypassing WinGet's delays)
- **Setup.exe installation**: Uses the official KeePass Setup.exe installer
- **Fresh installations**: Can install KeePass if not already present on the system
- **Installer validation**: Verifies downloaded files are valid Setup.exe or MSI packages
- **Version comparison**: Automatically detects if an update is available
- **Silent installation**: Installs in the background with minimal user interaction
- **Logging**: All operations are logged to a file for troubleshooting
- **Graceful process handling**: Closes KeePass before installation
- **Admin privilege check**: Requires administrator rights for installation
- **Detailed error reporting**: Provides helpful information for installation error codes

## Requirements

- Windows 10 or later
- PowerShell 5.0 or later
- Administrator privileges (required for installation)
- Internet connection
- KeePass 2.x (optional - script can perform fresh installations)

## Installation

1. Copy `Update-KeePass.ps1` to your desired location
2. Update your PowerShell execution policy if needed:
   ```powershell
   Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
   ```

## Usage

### Basic Usage
```powershell
.\Update-KeePass.ps1
```

### Parameters

#### `-InstallPath`
Specifies the KeePass installation directory. If not provided, the script attempts to find it from the Windows Registry or defaults to `C:\Program Files\KeePass Password Safe 2`.

```powershell
.\Update-KeePass.ps1 -InstallPath "C:\Custom\Path\KeePass"
```

#### `-DownloadPath`
Specifies where the Setup.exe installer will be downloaded. Defaults to Windows temp directory (`$env:TEMP`).

```powershell
.\Update-KeePass.ps1 -DownloadPath "C:\Downloads"
```

#### `-Force`
Forces the installation even if the installed version matches the latest version. Useful for repairs or clean installs.

```powershell
.\Update-KeePass.ps1 -Force
```

#### `-PassiveModeInstall`
Uses passive installation mode instead of silent mode. Shows progress dialog but doesn't require user input.

```powershell
.\Update-KeePass.ps1 -PassiveModeInstall
```

## Integration with KeePass Check for Updates

To automatically run this script when KeePass detects an update:

1. Open KeePass and go to **Tools** → **Options** → **Integration**
2. Under the "Run at startup" or "Plugins" section, you can optionally use Task Scheduler to trigger the update

### Using Windows Task Scheduler (Recommended)

1. Open Task Scheduler
2. Create a new task:
   - **Name**: KeePass Auto-Update
   - **Trigger**: Set to your preferred schedule (e.g., daily at 2 AM)
   - **Action**: `powershell.exe`
   - **Arguments**: `-NoProfile -ExecutionPolicy Bypass -File "path\to\Update-KeePass.ps1"`

## Logging

The script creates a log file at: `$DownloadPath\KeePass-Update.log`

An installation log may be created during installation (for MSI files): `$DownloadPath\KeePass-Install-Log.txt`

You can view these logs to troubleshoot any issues.

## How It Works

1. **Version Detection**: Retrieves the installed KeePass version from the executable
2. **Latest Version Check**: Fetches the latest version from the KeePass download page
3. **Comparison**: Compares versions to determine if an update is needed
4. **Download**: Downloads the Setup.exe from SourceForge (direct from official source)
5. **Validation**: Verifies the downloaded file is a valid Setup.exe (or MSI):
   - Checks for PE (Portable Executable) signature for .exe files
   - Checks for OLE compound document signature for .msi files
   - Verifies minimum file size (2MB+)
   - Rejects corrupted or incomplete downloads
6. **Installation**: Closes KeePass (if running) and runs Setup.exe silently
7. **Cleanup**: Removes the temporary installer file

## SourceForge Downloads

The script now downloads KeePass **Setup.exe** directly from SourceForge using the **direct file URL**:
```
https://sourceforge.net/projects/keepass/files/KeePass%202.x/{version}/KeePass-{version}-Setup.exe
```

**Note**: We do NOT use the `/download` endpoint (which causes redirect issues). The direct file URL works reliably with proper mirror support.

This provides faster updates than WinGet's package cycle without requiring SourceForge account authentication.

## MSI File Validation & Redirect Detection

To prevent installation issues and detect SourceForge redirect pages, the script validates:

- **Binary signature**: 
  - Setup.exe: PE executable format with signature `4D 5A` ("MZ")
  - MSI files: OLE compound documents with signature `D0 CF 11 E0` (for backward compatibility)
- **File size**: 
  - Rejects files under 50KB (likely HTML redirect pages)
  - Rejects files under 2MB (incomplete downloads)
  - KeePass Setup.exe is typically 4-8MB
- **Content detection**: 
  - Scans for HTML, JavaScript, or "SourceForge" markers
  - Automatically removes invalid files before installation

This catches cases where SourceForge returns:
- HTML redirect pages with meta refresh tags
- JavaScript loaders
- Session/authentication pages (when cf_clearance cookies missing)

## Automatic Retry Logic

The download function automatically retries up to 3 times (configurable):
- Waits 5 seconds between retries
- Validates the file before returning
- Rejects corrupted/incomplete downloads

## Troubleshooting

### "Requires administrator privileges" error
Run PowerShell as Administrator before executing the script.

### Download and Installation Issues

**Error**: "Installation failed with exit code: X"

**Common cause**: SourceForge returning an HTML redirect page instead of the actual Setup.exe/MSI file, or corrupted download.

The script now detects this and automatically:
1. **Identifies HTML/redirect content** - Checks file signatures and content
2. **Rejects invalid files** - Won't attempt to install redirects or corrupted downloads
3. **Retries automatically** - Attempts up to 3 times with 5-second delays between attempts
4. **Logs details** - Records exactly what went wrong

**If you still encounter this error:**
- Check internet connection stability
- Run `ipconfig /flushdns` to clear DNS cache
- Try running with `-Force` flag to re-download from scratch
- Check `KeePass-Update.log` for validation details
- Review the installation logs for more information

**Why this happens**: SourceForge serves redirect pages when:
- Sessions timeout or authentication is required
- Network conditions trigger fallback redirects
- Cookie/clearance headers are missing

The script mitigates this by using the direct file URL and implementing robust validation.

### "Downloaded file failed installer validation"
This means the download didn't result in a valid Setup.exe or MSI file:
- The file was HTML/JavaScript (redirect page)
- The download was incomplete or corrupted  
- The file size was suspiciously small
- The file signature (magic bytes) was invalid

The script automatically cleans up and logs the issue. Try again - temporary network issues are common.

### "Could not determine installed KeePass version"
Ensure KeePass is properly installed at the specified path. Verify that `KeePass.exe` exists in the installation directory.

### "Could not determine latest KeePass version from online source"
This typically indicates a network issue or that the KeePass website structure has changed. Check your internet connection.

## Version History

### v1.0
- Initial release
- Support for silent and passive installation modes
- Comprehensive logging
- Version detection and comparison

## License

This script is provided as-is under the same license as KeePass.

## Support

For KeePass issues, visit: https://keepass.info/

For this script, check the logs or verify your setup meets the requirements above.
