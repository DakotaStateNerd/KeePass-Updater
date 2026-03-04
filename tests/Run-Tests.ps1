<#
.SYNOPSIS
    Quick test runner for KeePass Updater Pester tests.

.DESCRIPTION
    Runs Pester tests with various preset configurations for quick validation
    and detailed diagnostics.

.PARAMETER Mode
    Specifies which tests to run:
    - All: Run all tests (integration + unit)
    - Unit: Run only unit tests with mocks (fast)
    - Integration: Run only integration tests
    - Quick: Run unit tests with minimal output

.PARAMETER OutputFormat
    Specifies the output verbosity level.

.PARAMETER ExportResults
    If specified, exports test results to XML file (for CI/CD integration).

.EXAMPLE
    .\Run-Tests.ps1 -Mode All

.EXAMPLE
    .\Run-Tests.ps1 -Mode Unit

.EXAMPLE
    .\Run-Tests.ps1 -Mode Quick -ExportResults

.NOTES
    Requires Pester 5.0 or later
#>

[CmdletBinding()]
param(
    [ValidateSet('All', 'Unit', 'Integration', 'Quick')]
    [string]$Mode = 'All',
    
    [ValidateSet('None', 'Quick', 'Normal', 'Detailed')]
    [string]$OutputFormat = 'Normal',
    
    [switch]$ExportResults
)

$testPath = $PSScriptRoot

# Check if Pester is installed
$pesterModule = Get-Module -Name Pester -ListAvailable | Sort-Object Version -Descending | Select-Object -First 1

if ($null -eq $pesterModule) {
    Write-Host "Pester module not found. Installing..." -ForegroundColor Yellow
    Install-Module -Name Pester -Force -SkipPublisherCheck
    Import-Module Pester -Force
}
else {
    Import-Module Pester -Force
    Write-Host "Using Pester version: $($pesterModule.Version)" -ForegroundColor Green
}

# Determine which test files to run
$testFiles = @()
switch ($Mode) {
    'All' {
        $testFiles = @(
            (Join-Path -Path $testPath -ChildPath 'Update-KeePass.Tests.ps1'),
            (Join-Path -Path $testPath -ChildPath 'Update-KeePass.Mocks.Tests.ps1')
        )
        Write-Host "Running all tests (Integration + Unit)..." -ForegroundColor Cyan
    }
    'Unit' {
        $testFiles = @(Join-Path -Path $testPath -ChildPath 'Update-KeePass.Mocks.Tests.ps1')
        Write-Host "Running unit tests only..." -ForegroundColor Cyan
    }
    'Integration' {
        $testFiles = @(Join-Path -Path $testPath -ChildPath 'Update-KeePass.Tests.ps1')
        Write-Host "Running integration tests only..." -ForegroundColor Cyan
    }
    'Quick' {
        $testFiles = @(Join-Path -Path $testPath -ChildPath 'Update-KeePass.Mocks.Tests.ps1')
        $OutputFormat = 'Quick'
        Write-Host "Running quick tests (Unit only, minimal output)..." -ForegroundColor Cyan
    }
}

# Prepare Invoke-Pester parameters
$pesterParams = @{
    Path   = $testFiles
    Output = $OutputFormat
}

# Add export results if requested
if ($ExportResults) {
    $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $outputPath = Join-Path -Path $testPath -ChildPath "TestResults_$timestamp.xml"
    $pesterParams.Add('OutputPath', $outputPath)
    $pesterParams.Add('OutputFormat', 'JUnit')
    Write-Host "Test results will be exported to: $outputPath" -ForegroundColor Yellow
}

# Run Pester tests
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "KeePass Updater - Pester Test Runner" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$testResults = Invoke-Pester @pesterParams -PassThru

# Display summary
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Test Summary" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$testResults | Select-Object -Property @(
    @{Name = 'Total'; Expression = { $_.Tests.Count } },
    @{Name = 'Passed'; Expression = { ($_.Tests | Where-Object Result -eq 'Passed').Count } },
    @{Name = 'Failed'; Expression = { ($_.Tests | Where-Object Result -eq 'Failed').Count } },
    @{Name = 'Skipped'; Expression = { ($_.Tests | Where-Object Result -eq 'Skipped').Count } },
    @{Name = 'Duration'; Expression = { "{0:F2}s" -f $_.Duration.TotalSeconds } }
) | Format-Table -AutoSize

# Display failed tests if any
$failedTests = $testResults.Tests | Where-Object Result -eq 'Failed'
if ($failedTests.Count -gt 0) {
    Write-Host "Failed Tests:" -ForegroundColor Red
    $failedTests | Format-Table -Property Name, FailureMessage -AutoSize
}

# Display skipped tests if any
$skippedTests = $testResults.Tests | Where-Object Result -eq 'Skipped'
if ($skippedTests.Count -gt 0) {
    Write-Host "Skipped Tests ($($skippedTests.Count)):" -ForegroundColor Yellow
    Write-Host "Note: Tests are typically skipped when:" -ForegroundColor Yellow
    Write-Host "  - KeePass is not installed (for version detection tests)" -ForegroundColor Yellow
    Write-Host "  - Not running with admin privileges (for privilege tests)" -ForegroundColor Yellow
    Write-Host "  - Internet is not available (for online fetch tests)" -ForegroundColor Yellow
}

Write-Host "`n========================================`n" -ForegroundColor Cyan

# Exit with appropriate code
if ($testResults.FailedCount -gt 0) {
    exit 1
}
else {
    exit 0
}
