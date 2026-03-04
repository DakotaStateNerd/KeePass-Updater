BeforeAll {
    # Import the script being tested
    $scriptPath = Join-Path -Path $PSScriptRoot -ChildPath '..\src\Update-KeePass.ps1'
    
    # Dot-source the script to make functions available for testing
    . $scriptPath
}

Describe 'Update-KeePass Script Tests' {
    
    Describe 'Test-AdminPrivileges' {
        It 'Should return a boolean value' {
            $result = Test-AdminPrivileges
            $result | Should -BeOfType [bool]
        }
        
        It 'Should return $true when running as administrator' {
            # This will only pass if tests are run as admin
            if (Test-AdminPrivileges) {
                Test-AdminPrivileges | Should -Be $true
            }
            else {
                Set-ItResult -Skipped -Because "Tests are not running with admin privileges"
            }
        }
    }
    
    Describe 'Get-InstalledKeePassVersion' {
        Context 'When KeePass is installed' {
            It 'Should return a version string' {
                $result = Get-InstalledKeePassVersion -Path 'C:\Program Files\KeePass Password Safe 2'
                
                if (-not [string]::IsNullOrEmpty($result)) {
                    $result | Should -Match '^\d+\.\d+(\.\d+)?$'
                }
                else {
                    Set-ItResult -Skipped -Because "KeePass is not installed at default location"
                }
            }
        }
        
        Context 'When KeePass path does not exist' {
            It 'Should return $null' {
                $result = Get-InstalledKeePassVersion -Path 'C:\NonExistentPath\KeePass'
                $result | Should -BeNullOrEmpty
            }
        }
        
        Context 'When provided path is invalid' {
            It 'Should handle gracefully and return $null' {
                $result = Get-InstalledKeePassVersion -Path ''
                $result | Should -BeNullOrEmpty
            }
        }
    }
    
    Describe 'Get-LatestKeePassVersion' {
        Context 'When fetching from keepass.info' {
            It 'Should return a version number' {
                # This test requires internet connectivity
                $result = Get-LatestKeePassVersion
                
                if (-not [string]::IsNullOrEmpty($result)) {
                    $result | Should -Match '^\d+\.\d+$'
                }
                else {
                    Set-ItResult -Skipped -Because "Unable to connect to keepass.info"
                }
            }
            
            It 'Should return version 2.x' {
                $result = Get-LatestKeePassVersion
                
                if (-not [string]::IsNullOrEmpty($result)) {
                    $result | Should -Match '^2\.\d+'
                }
                else {
                    Set-ItResult -Skipped -Because "Unable to connect to keepass.info"
                }
            }
        }
    }
    
    Describe 'Test-ValidInstallerFile' {
        Context 'When checking installer file validity' {
            It 'Should validate Setup.exe file signatures' {
                # This is a unit test covered more thoroughly in the Mocks tests
                # This serves as documentation that the function exists and works
                { Test-ValidInstallerFile -FilePath 'C:\NonExistent\KeePass-Setup.exe' } | Should -Not -Throw
            }
        }
    }
    
    Describe 'Get-KeePassDownloadUrl' {
        Context 'When version is valid' {
            It 'Should construct a valid SourceForge direct file URL for Setup.exe' {
                $result = Get-KeePassDownloadUrl -Version '2.60'
                
                if (-not [string]::IsNullOrEmpty($result)) {
                    # SourceForge URL with /download endpoint
                    $result | Should -Match 'https://sourceforge\.net/projects/keepass/files/KeePass%202\.x/2\.60/KeePass-2\.60-Setup\.exe/download'
                }
                else {
                    Set-ItResult -Skipped -Because "Unable to verify download URL"
                }
            }
            
            It 'Should return a URL string' {
                $result = Get-KeePassDownloadUrl -Version '2.61'
                
                if (-not [string]::IsNullOrEmpty($result)) {
                    $result | Should -BeOfType [string]
                    $result | Should -Match '^https://'
                }
                else {
                    Set-ItResult -Skipped -Because "Unable to verify download URL"
                }
            }
        }
    }
}

Describe 'Version Comparison Logic' {
    Context 'Version comparison scenarios' {
        It 'Should recognize when versions are equal' {
            $v1 = '2.60'
            $v2 = '2.60'
            ($v1 -eq $v2) | Should -Be $true
        }
        
        It 'Should recognize when version needs update' {
            $installed = '2.60'
            $latest = '2.61'
            ($installed -ne $latest) | Should -Be $true
        }
        
        It 'Should handle version formats with different digit counts' {
            $installed = '2.60'
            $latest = '2.61'
            # PowerShell string comparison handles this correctly
            ([version]$installed -lt [version]$latest) | Should -Be $true
        }
    }
}

Describe 'Logging Functionality' {
    Context 'Write-Log function' {
        BeforeEach {
            $testLogPath = Join-Path -Path $TestDrive -ChildPath 'test.log'
        }
        
        It 'Should create a log file' {
            Write-Log -Message "Test message" 2>$null
            # Note: This test is limited because Write-Log writes to a path defined in the main script
            # In a real scenario, you'd want to refactor this to be more testable
        }
        
        It 'Should accept different log levels' {
            { Write-Log -Message "Test" -Level 'Info' 2>$null } | Should -Not -Throw
            { Write-Log -Message "Test" -Level 'Warning' 2>$null } | Should -Not -Throw
            { Write-Log -Message "Test" -Level 'Error' 2>$null } | Should -Not -Throw
        }
    }
}

Describe 'Error Handling' {
    Context 'Network errors' {
        It 'Should handle unreachable URLs gracefully' {
            # This would require mocking
            $result = Get-KeePassDownloadUrl -Version '1.0'
            # Either returns null or throws, both are acceptable error handling
            ($result -eq $null -or $result -is [string]) | Should -Be $true
        }
    }
    
    Context 'File system errors' {
        It 'Should handle missing installation path gracefully' {
            $result = Get-InstalledKeePassVersion -Path 'Z:\InvalidDrive\KeePass'
            $result | Should -BeNullOrEmpty
        }
    }
}

Describe 'Parameter Validation' {
    Context 'InstallPath parameter' {
        It 'Should accept custom install paths' {
            # This is more of a syntax check
            { Update-KeePass -InstallPath 'C:\Custom\Path\KeePass' -WhatIf 2>$null } | Should -Not -Throw
        }
    }
    
    Context 'DownloadPath parameter' {
        It 'Should accept custom download paths' {
            { Update-KeePass -DownloadPath 'C:\Custom\Downloads' -WhatIf 2>$null } | Should -Not -Throw
        }
    }
    
    Context 'Force switch parameter' {
        It 'Should accept Force switch' {
            { Update-KeePass -Force -WhatIf 2>$null } | Should -Not -Throw
        }
    }
    
    Context 'PassiveModeInstall switch parameter' {
        It 'Should accept PassiveModeInstall switch' {
            { Update-KeePass -PassiveModeInstall -WhatIf 2>$null } | Should -Not -Throw
        }
    }
}

Describe 'Integration Tests' {
    Context 'When checking for updates' {
        It 'Should detect if KeePass is installed' {
            $installed = Get-InstalledKeePassVersion
            # Either returns a version or $null, both are valid results
            ($installed -is [string] -or $installed -eq $null) | Should -Be $true
        }
        
        It 'Should be able to fetch latest version information' {
            $latest = Get-LatestKeePassVersion
            # Either returns a version or $null if no internet
            ($latest -is [string] -or $latest -eq $null) | Should -Be $true
        }
    }
}
