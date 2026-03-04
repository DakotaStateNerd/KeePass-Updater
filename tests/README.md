# KeePass Updater - Pester Tests

This directory contains comprehensive Pester tests for the `Update-KeePass.ps1` script. The tests verify functionality, error handling, and proper behavior in various scenarios.

## Prerequisites

- PowerShell 5.0 or later (or PowerShell 7.0+ recommended)
- Pester 5.0 or later

### Installing Pester

```powershell
# Install Pester if not already installed
Install-Module -Name Pester -Force -SkipPublisherCheck

# Verify installation
Get-Module -Name Pester -ListAvailable
```

## Test Files

### `Update-KeePass.Tests.ps1`
Integration and functional tests that verify real-world behavior:

- **Test-AdminPrivileges**: Validates admin privilege detection
- **Get-InstalledKeePassVersion**: Tests version detection logic
- **Get-LatestKeePassVersion**: Tests fetching latest version from keepass.info
- **Get-KeePassDownloadUrl**: Tests URL construction and verification
- **Version Comparison Logic**: Tests version comparison scenarios
- **Logging Functionality**: Tests logging behavior
- **Error Handling**: Tests graceful error recovery
- **Parameter Validation**: Tests script parameters
- **Integration Tests**: Tests complete workflows

### `Update-KeePass.Mocks.Tests.ps1`
Unit tests using Pester mocks for isolated testing:

- **Mocked function tests**: Tests individual functions without dependencies
- **Network error scenarios**: Simulates network failures
- **File system scenarios**: Simulates file operations
- **Installation process**: Tests MSI installation flow
- **Process management**: Tests KeePass termination logic
- **Error recovery**: Tests graceful degradation
- **File cleanup**: Tests temporary file removal

## Running the Tests

### Run All Tests
```powershell
cd c:\Users\David\Documents\PowerShell\Workspaces\KeePass-Updater
Invoke-Pester .\tests\
```

### Run Specific Test File
```powershell
Invoke-Pester .\tests\Update-KeePass.Tests.ps1
# or
Invoke-Pester .\tests\Update-KeePass.Mocks.Tests.ps1
```

### Run with Detailed Output
```powershell
Invoke-Pester .\tests\ -Output Detailed
```

### Run Specific Test Suite
```powershell
Invoke-Pester .\tests\ -Filter @{Name = 'Get-InstalledKeePassVersion'}
```

### Run with Coverage Analysis
```powershell
$coverage = Invoke-Pester .\tests\ -CodeCoverage .\src\Update-KeePass.ps1 -PassThru
$coverage.CodeCoverage | Where-Object {$_.Count -gt 0}
```

### Run with Test Results Export
```powershell
Invoke-Pester .\tests\ -Output None -OutputPath 'test-results.xml' -OutputFormat 'JUnit'
```

## Test Categories

### Integration Tests (Update-KeePass.Tests.ps1)
These tests require certain conditions:
- **Admin privileges**: Some tests require running as administrator
- **Internet connectivity**: Tests that fetch from keepass.info
- **KeePass installation**: Tests that probe actual KeePass directories

Tests that cannot run due to missing prerequisites are automatically skipped with explanatory messages.

### Unit Tests (Update-KeePass.Mocks.Tests.ps1)
These tests use mocks and don't require:
- Admin privileges
- Internet connectivity
- Actual KeePass installation
- Real file system operations

These are ideal for quick validation without side effects.

## Test Coverage

The test suite covers:

| Feature | Integration | Unit | Status |
|---------|-------------|------|--------|
| Admin privilege detection | ✓ | ✓ | Complete |
| Version detection | ✓ | ✓ | Complete |
| Latest version fetching | ✓ | ✓ | Complete |
| Download URL construction | ✓ | ✓ | Complete |
| File downloads | | ✓ | Complete |
| Installation process | | ✓ | Complete |
| Process management | | ✓ | Complete |
| Error handling | ✓ | ✓ | Complete |
| Parameter validation | ✓ | | Complete |
| Logging | ✓ | | Complete |
| Version comparison | ✓ | | Complete |

## Expected Test Results

### Successful Run (No KeePass Installed)
```
Total:     XX Passed:    XX Skipped:   YY
```

Skipped tests are normal when:
- KeePass is not installed
- Script is not run with admin privileges
- Internet connectivity is not available

### Successful Run (With KeePass Installed & Admin)
```
Total:     XX Passed:    XX Skipped:   0
```

All tests should pass when running with admin privileges and KeePass installed.

## Continuous Integration

### GitHub Actions Example
```yaml
name: Pester Tests

on: [push, pull_request]

jobs:
  test:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v2
      - name: Run Pester Tests
        shell: powershell
        run: |
          Install-Module -Name Pester -Force
          Invoke-Pester .\tests\ -Output Detailed
```

## Troubleshooting

### Tests Won't Run
**Error**: "File cannot be loaded because running scripts is disabled"
```powershell
# Set execution policy for current user
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### Pester Not Found
**Error**: "No match was found for the specified search criteria"
```powershell
# Install Pester explicitly
Install-Module -Name Pester -Force -SkipPublisherCheck
# Restart PowerShell
```

### Tests Fail on Non-Admin Account
Some tests are designed to skip gracefully. To run all tests:
```powershell
# Run as Administrator
Start-Process powershell -Verb RunAs
```

## Writing Additional Tests

To add new tests:

1. Identify the function or feature to test
2. Determine if it requires mocking (unit) or real conditions (integration)
3. Add test block to appropriate file:
   - Use `Update-KeePass.Tests.ps1` for integration tests
   - Use `Update-KeePass.Mocks.Tests.ps1` for unit tests

### Test Template
```powershell
Describe 'Feature Name' {
    Context 'Specific scenario' {
        It 'Should do something' {
            $result = Get-InstalledKeePassVersion -Path 'C:\Test'
            $result | Should -Be 'Expected Value'
        }
    }
}
```

## Test Execution Tips

1. **Quick validation**: Run mocked tests only (30-50ms)
   ```powershell
   Invoke-Pester .\tests\Update-KeePass.Mocks.Tests.ps1 -Output Quick
   ```

2. **Full validation**: Run both test suites (several seconds)
   ```powershell
   Invoke-Pester .\tests\ -Output Normal
   ```

3. **Debug failing test**: Run with verbose output
   ```powershell
   Invoke-Pester .\tests\Update-KeePass.Tests.ps1 -Output Detailed -Verbose
   ```

4. **Check what's being tested**:
   ```powershell
   Invoke-Pester .\tests\ -PassThru | Select-Object -ExpandProperty Tests
   ```

## More Information

- [Pester Documentation](https://pester.dev/)
- [Pester v5 Features](https://pester.dev/docs/Pester/Quick-Start)
- [Mock Objects](https://pester.dev/docs/usage/mocking)
