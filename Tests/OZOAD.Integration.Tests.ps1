# OZOAD INTEGRATION TESTS
# Live tests against a real AD domain, such as the OZO AD Lab. Run them with the runner, which fails on any skipped test:
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-IntegrationTests.ps1 -Server dc.contoso.com
#   pwsh -NoProfile -File .\Tests\Invoke-IntegrationTests.ps1 -Server dc.contoso.com
# Invoke-Pester without a Server value in the container data skips every test.
# Run on a domain-joined machine with RSAT, as a Domain Admin. The tests create, then remove, an OU tree named
# "OZOAD Integration Test", a test user and group, and two stand-in BitLocker recovery objects on this computer's
# AD object. NEVER run them against a production domain.
# They expect the OZO AD Lab's layout: an OU=Workstations OU at the domain root, a disabled Guest account, an
# Administrator account, a computer object for this computer, and a domain controller with no BitLocker recovery
# information. One test signs in once with a wrong password for the test user (not enough to lock it out).

# Parameters
Param (
    [Parameter(Mandatory=$false)][String]$Server
)

BeforeDiscovery {
    # Skip everything unless a domain controller was given
    $skipIntegration = [String]::IsNullOrEmpty($Server)
}

Describe "OZOAD against a live domain" -Tag "Integration" -Skip:$skipIntegration {
    BeforeAll {
        # Import the module under test from this repo; the real ActiveDirectory module satisfies RequiredModules
        Remove-Module -Name OZOAD -Force -ErrorAction SilentlyContinue
        Import-Module -Name (Join-Path (Split-Path -Path $PSScriptRoot -Parent) "OZOAD\OZOAD.psd1") -Force -ErrorAction Stop
        # Domain facts
        $domainDN  = (Get-ADDomain -Server $Server).DistinguishedName
        $testOU    = ("OU=OZOAD Integration Test," + $domainDN)
        $testSam   = "ozoadtest"
        $testGroup = "OZOAD Integration Test Delegates"
        $thisComputer = Get-ADComputer -Identity $env:COMPUTERNAME -Server $Server
        # Remove leftovers from an earlier failed run
        Function Remove-OZOTestObject {
            If ($null -ne (Get-ADOrganizationalUnit -LDAPFilter "(ou=OZOAD Integration Test)" -SearchBase $domainDN -SearchScope OneLevel -Server $Server)) {
                Get-ADObject -Filter * -SearchBase $testOU -Server $Server | Set-ADObject -ProtectedFromAccidentalDeletion $false -Server $Server
                Remove-ADOrganizationalUnit -Identity $testOU -Recursive -Confirm:$false -Server $Server
            }
            Get-ADUser  -Filter "SamAccountName -eq '$testSam'" -Server $Server | Remove-ADUser  -Confirm:$false -Server $Server
            Get-ADGroup -Filter "Name -eq '$testGroup'"         -Server $Server | Remove-ADGroup -Confirm:$false -Server $Server
            Get-ADObject -Filter 'objectClass -eq "msFVE-RecoveryInformation"' -SearchBase $thisComputer.DistinguishedName -SearchScope OneLevel -Properties "msFVE-RecoveryPassword" -Server $Server |
                Where-Object { $_."msFVE-RecoveryPassword" -like "000000-*" } | Remove-ADObject -Confirm:$false -Server $Server
        }
        Remove-OZOTestObject
        # Create an unprotected OU tree: the test OU, two children and a grandchild
        New-ADOrganizationalUnit -Name "OZOAD Integration Test" -Path $domainDN -ProtectedFromAccidentalDeletion $false -Server $Server
        New-ADOrganizationalUnit -Name "Child A" -Path $testOU -ProtectedFromAccidentalDeletion $false -Server $Server
        New-ADOrganizationalUnit -Name "Child B" -Path $testOU -ProtectedFromAccidentalDeletion $false -Server $Server
        New-ADOrganizationalUnit -Name "Grandchild" -Path ("OU=Child A," + $testOU) -ProtectedFromAccidentalDeletion $false -Server $Server
        # Create an ordinary user with a random password, for permission tests
        $testPassword = ConvertTo-SecureString -String ("Oz!1" + [Guid]::NewGuid().ToString("N")) -AsPlainText -Force
        New-ADUser -Name "OZOAD Integration Test" -SamAccountName $testSam -Path $testOU -AccountPassword $testPassword -Enabled $true -Server $Server
        $testCredential = [PSCredential]::new(((Get-ADDomain -Server $Server).NetBIOSName + "\" + $testSam), $testPassword)
        # Create a group for the delegation example
        New-ADGroup -Name $testGroup -GroupScope Global -Path $testOU -Server $Server
        # Create two stand-in BitLocker recovery objects on this computer, two seconds apart so whenCreated differs
        $recoveryIds = @([Guid]::NewGuid(), [Guid]::NewGuid())
        ForEach ($index in 0,1) {
            New-ADObject -Type "msFVE-RecoveryInformation" -Path $thisComputer.DistinguishedName -Server $Server `
                -Name ((Get-Date).ToString("yyyy-MM-ddTHH:mm:ss") + "-00:00{" + $recoveryIds[$index].ToString().ToUpper() + "}") `
                -OtherAttributes @{
                    "msFVE-RecoveryPassword" = ("000000-" + ("{0:D6}" -f $index) + "-000000-000000-000000-000000-000000-000000")
                    "msFVE-RecoveryGuid"     = $recoveryIds[$index].ToByteArray()
                    "msFVE-VolumeGuid"       = [Guid]::NewGuid().ToByteArray()
                }
            If ($index -eq 0) { Start-Sleep -Seconds 2 }
        }
    }
    AfterAll {
        # Remove everything the tests created
        Remove-OZOTestObject
        Remove-Module -Name OZOAD -Force -ErrorAction SilentlyContinue
    }

    Context "Get-OZOADComputer" {
        It "returns every computer as separate objects" {
            (Get-OZOADComputer -Server $Server | Measure-Object).Count | Should -Be @(Get-ADComputer -Filter * -Server $Server).Count
        }
        It "reads each line of a file, ignoring blanks, spaces and case-only duplicates" {
            $path = Join-Path $TestDrive "computers.txt"
            Set-Content -LiteralPath $path -Value @($thisComputer.Name, "", ("  " + $thisComputer.Name.ToLower() + "  "), (Get-ADDomainController -Server $Server).Name)
            $results = @(Get-OZOADComputer -ComputerFile $path -ComputerProperties "Name","OperatingSystem" -Server $Server)
            $results.Count | Should -Be 2
            $results[0].PSObject.Properties.Name | Should -Be @("Name","OperatingSystem")
        }
        It "stops with the real AD not-found error by default" {
            $caught = $null
            Try { $null = Get-OZOADComputer -ComputerList "OZOAD-NO-SUCH-PC" -Server $Server } Catch { $caught = $_ }
            $caught | Should -Not -BeNullOrEmpty
            $caught.Exception.GetType().Name | Should -Be "ADIdentityNotFoundException"
        }
        It "continues past a missing computer with -ContinueOnError" {
            $output = @(Get-OZOADComputer -ComputerList "OZOAD-NO-SUCH-PC",$thisComputer.Name -ContinueOnError -Server $Server 2>&1)
            @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count | Should -Be 1
            @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }).Name | Should -Be $thisComputer.Name
        }
        It "limits the search with -SearchBase" {
            $workstations = ("OU=Workstations," + $domainDN)
            $expected = @(Get-ADComputer -Filter * -SearchBase $workstations -Server $Server).Count
            @(Get-OZOADComputer -SearchBase $workstations -Server $Server).Count | Should -Be $expected
        }
        It "accepts AD computer objects from the pipeline" {
            (Get-ADComputer -Identity $thisComputer.Name -Server $Server | Get-OZOADComputer -Server $Server).Name | Should -Be $thisComputer.Name
        }
        It "works through the v1.0.0 alias" {
            (Get-OZOADComputers -ComputerList $thisComputer.Name -Server $Server).Name | Should -Be $thisComputer.Name
        }
    }

    Context "Get-OZOADUser" {
        It "returns every user as separate objects" {
            (Get-OZOADUser -Server $Server | Measure-Object).Count | Should -Be @(Get-ADUser -Filter * -Server $Server).Count
        }
        It "lets the domain controller filter disabled users with -Enabled" {
            @(Get-OZOADUser -Enabled -Server $Server).Count | Should -Be @(Get-ADUser -Filter 'Enabled -eq $true' -Server $Server).Count
        }
        It "drops a disabled user from a list with -Enabled" {
            @(Get-OZOADUser -UserList "Guest",$testSam -Enabled -Server $Server).SamAccountName | Should -Be $testSam
        }
        It "exports one CSV row per user" {
            $path = Join-Path $TestDrive "users.csv"
            Get-OZOADUser -UserList "Administrator",$testSam -UserProperties "SamAccountName","Enabled" -Server $Server | Export-Csv -LiteralPath $path -NoTypeInformation
            $rows = @(Import-Csv -LiteralPath $path)
            $rows.SamAccountName | Should -Be @("Administrator",$testSam)
        }
        It "queries with an alternate credential, and fails with a wrong one" {
            # The right credential works; a wrong password for the same account must fail, which shows the credential is used
            (Get-OZOADUser -UserList $testSam -Server $Server -Credential $testCredential).SamAccountName | Should -Be $testSam
            $wrongCredential = [PSCredential]::new($testCredential.UserName, (ConvertTo-SecureString -String ("Wrong!1" + [Guid]::NewGuid().ToString("N")) -AsPlainText -Force))
            { Get-OZOADUser -UserList $testSam -Server $Server -Credential $wrongCredential } | Should -Throw
        }
        It "queries the domain controller given in -Server" {
            # A server that can't exist must fail; if -Server were ignored, the query would reach this computer's own domain and succeed
            { Get-OZOADUser -UserList $testSam -Server "ozoad-no-such-dc.invalid" } | Should -Throw
        }
        It "works through the v1.0.0 alias" {
            (Get-OZOADUsers -UserList $testSam -UserProperties "SamAccountName" -Server $Server).SamAccountName | Should -Be $testSam
        }
    }

    Context "Names are looked up literally, never as LDAP filters (security review S5)" {
        # Each name goes to -Identity as one literal name; a wildcard or a filter fragment such as ")(" must raise an error, never return every object; AD's not-found error is expected (terminating, or non-terminating with -ContinueOnError)
        It "stops with an error, and returns no computers, for the computer name <_>" -ForEach @("*", "*)(objectClass=*", "OZOAD-NO-SUCH-PC)(cn=*") {
            $name = $_
            $caught = $null
            $output = $null
            Try { $output = @(Get-OZOADComputer -ComputerList $name -ComputerProperties "Name" -Server $Server) } Catch { $caught = $_ }
            # Describe the error raised, if any, so the first lab run shows which exception each name produces
            $errorText = $(If ($null -ne $caught) { "error: " + $caught.Exception.GetType().FullName + ": " + $caught.Exception.Message } Else { "no error was raised" })
            Write-Host ("    Name '" + $name + "' gave " + $errorText)
            @($output | Where-Object { $null -ne $_ }).Count | Should -Be 0 -Because ("a name must never match other computers; " + $errorText)
            $caught | Should -Not -BeNullOrEmpty -Because "a name that matches nothing must raise an error"
            $caught.Exception.GetType().Name | Should -Not -Be "ADMultipleMatchingIdentitiesException" -Because ("the name must not match several objects; " + $errorText)
        }
        It "returns only the real computer when <_> is listed with it and -ContinueOnError is used" -ForEach @("*", "*)(objectClass=*") {
            $output = @(Get-OZOADComputer -ComputerList $_,$thisComputer.Name -ComputerProperties "Name" -ContinueOnError -Server $Server -ErrorAction Continue 2>&1)
            @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count | Should -Be 1
            @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }).Name | Should -Be $thisComputer.Name
        }
        It "stops with an error, and returns no users, for the user name <_>" -ForEach @("*", "*)(objectClass=*", "ozoad-no-such-user)(cn=*") {
            $name = $_
            $caught = $null
            $output = $null
            Try { $output = @(Get-OZOADUser -UserList $name -UserProperties "SamAccountName" -Server $Server) } Catch { $caught = $_ }
            # Describe the error raised, if any, so the first lab run shows which exception each name produces
            $errorText = $(If ($null -ne $caught) { "error: " + $caught.Exception.GetType().FullName + ": " + $caught.Exception.Message } Else { "no error was raised" })
            Write-Host ("    Name '" + $name + "' gave " + $errorText)
            @($output | Where-Object { $null -ne $_ }).Count | Should -Be 0 -Because ("a name must never match other users; " + $errorText)
            $caught | Should -Not -BeNullOrEmpty -Because "a name that matches nothing must raise an error"
            $caught.Exception.GetType().Name | Should -Not -Be "ADMultipleMatchingIdentitiesException" -Because ("the name must not match several objects; " + $errorText)
        }
        It "returns only the real user when <_> is listed with it and -ContinueOnError is used" -ForEach @("*", "*)(objectClass=*") {
            $output = @(Get-OZOADUser -UserList $_,$testSam -UserProperties "SamAccountName" -ContinueOnError -Server $Server -ErrorAction Continue 2>&1)
            @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count | Should -Be 1
            @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }).SamAccountName | Should -Be $testSam
        }
        It "stops with an error, and returns no recovery passwords, for the computer name <_>" -ForEach @("*", "*)(objectClass=*") {
            $name = $_
            $caught = $null
            $output = $null
            Try { $output = @(Get-OZOADBitLockerRecovery -ComputerName $name -Server $Server -WarningAction SilentlyContinue) } Catch { $caught = $_ }
            # Describe the error raised, if any, so the first lab run shows which exception each name produces
            $errorText = $(If ($null -ne $caught) { "error: " + $caught.Exception.GetType().FullName + ": " + $caught.Exception.Message } Else { "no error was raised" })
            Write-Host ("    Name '" + $name + "' gave " + $errorText)
            @($output | Where-Object { $null -ne $_ }).Count | Should -Be 0 -Because ("a name must never reach other computers' recovery passwords; " + $errorText)
            $caught | Should -Not -BeNullOrEmpty -Because "a name that matches nothing must raise an error"
            $caught.Exception.GetType().Name | Should -Not -Be "ADMultipleMatchingIdentitiesException" -Because ("the name must not match several objects; " + $errorText)
        }
    }

    Context "Get-OZOADBitLockerRecovery" {
        It "returns the recovery objects newest first, with the password ID from CN" {
            $results = @(Get-OZOADBitLockerRecovery -ComputerName $thisComputer.Name -Server $Server | Where-Object { $_.Password -like "000000-*" })
            $results.Count | Should -Be 2
            $results[0].PasswordID | Should -Be $recoveryIds[1].ToString().ToUpper()
            $results[1].PasswordID | Should -Be $recoveryIds[0].ToString().ToUpper()
            $results[0].ComputerName | Should -Be $thisComputer.Name
        }
        It "accepts AD computer objects, selected objects and names from the pipeline" {
            $fromObject   = @(Get-ADComputer -Identity $thisComputer.Name -Server $Server | Get-OZOADBitLockerRecovery -Server $Server | Where-Object { $_.Password -like "000000-*" })
            $fromSelected = @(Get-ADComputer -Identity $thisComputer.Name -Server $Server | Select-Object Name | Get-OZOADBitLockerRecovery -Server $Server | Where-Object { $_.Password -like "000000-*" })
            $fromName     = @($thisComputer.Name | Get-OZOADBitLockerRecovery -Server $Server | Where-Object { $_.Password -like "000000-*" })
            $fromObject.Count | Should -Be 2
            $fromSelected.Count | Should -Be 2
            $fromName.Count | Should -Be 2
        }
        It "warns when the caller can't read the recovery passwords" {
            $results = @(Get-OZOADBitLockerRecovery -ComputerName $thisComputer.Name -Server $Server -Credential $testCredential -WarningVariable warnings -WarningAction SilentlyContinue)
            Write-Host ("    Ordinary user saw " + $results.Count + " recovery object(s); warning: " + ($warnings -join " / "))
            @($results | Where-Object { -not [String]::IsNullOrEmpty($_.Password) }).Count | Should -Be 0
            $warnings.Count | Should -BeGreaterThan 0
        }
        It "warns when a computer has no recovery information" {
            $dcName = (Get-ADDomainController -Server $Server).Name
            $null = Get-OZOADBitLockerRecovery -ComputerName $dcName -Server $Server -WarningVariable warnings -WarningAction SilentlyContinue
            "$warnings" | Should -Match "No BitLocker recovery information"
        }
    }

    Context "New-OZOADExtendedRightsMap and New-OZOADGuidMap" {
        It "maps Reset Password to its well-known rights GUID" {
            $map = New-OZOADExtendedRightsMap -Server $Server -WarningVariable warnings -WarningAction SilentlyContinue
            Write-Host ("    Extended rights mapped: " + $map.Count + "; duplicate-name warning: " + $(If ($warnings) { $warnings -join " / " } Else { "none" }))
            $map["Reset Password"] | Should -Be ([Guid]"00299570-246d-11d0-a768-00aa006e0529")
        }
        It "maps the user class to its well-known schemaIDGUID" {
            $map = New-OZOADGuidMap -Server $Server
            Write-Host ("    Schema GUIDs mapped: " + $map.Count)
            $map["user"] | Should -Be ([Guid]"bf967aba-0de6-11d0-a285-00aa003049e2")
            $map.Count | Should -Be @(Get-ADObject -SearchBase (Get-ADRootDSE -Server $Server).SchemaNamingContext -LDAPFilter "(schemaidguid=*)" -Server $Server).Count
        }
        It "builds the delegation rule shown in the New-OZOADExtendedRightsMap documentation" {
            $erMap   = New-OZOADExtendedRightsMap -Server $Server -WarningAction SilentlyContinue
            $guidMap = New-OZOADGuidMap -Server $Server
            $group   = Get-ADGroup -Identity $testGroup -Server $Server
            $acl     = Get-Acl -Path ("AD:\" + $testOU)
            $rule    = [System.DirectoryServices.ActiveDirectoryAccessRule]::new(
                [System.Security.Principal.SecurityIdentifier]$group.SID,
                [System.DirectoryServices.ActiveDirectoryRights]::ExtendedRight,
                [System.Security.AccessControl.AccessControlType]::Allow,
                $erMap["Reset Password"],
                [System.DirectoryServices.ActiveDirectorySecurityInheritance]::Descendents,
                $guidMap["user"]
            )
            $acl.AddAccessRule($rule)
            Set-Acl -Path ("AD:\" + $testOU) -AclObject $acl
            $applied = (Get-Acl -Path ("AD:\" + $testOU)).Access | Where-Object { $_.ObjectType -eq $erMap["Reset Password"] -and $_.InheritedObjectType -eq $guidMap["user"] }
            @($applied).Count | Should -Be 1
        }
    }

    Context "Set-OZOADPad" {
        It "changes nothing with -WhatIf" {
            Set-OZOADPad -OrganizationalUnitDN $testOU -Server $Server -WhatIf
            @(Get-ADOrganizationalUnit -Filter * -SearchBase $testOU -Properties ProtectedFromAccidentalDeletion -Server $Server | Where-Object ProtectedFromAccidentalDeletion).Count | Should -Be 0
        }
        It "reports Failed for each OU when the caller lacks permission, and changes nothing" {
            $output = @(Set-OZOADPad -OrganizationalUnitDN $testOU -Server $Server -Credential $testCredential -PassThru 2>&1)
            $results = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
            $results.Status | Sort-Object -Unique | Should -Be "Failed"
            $results.Count | Should -Be 4
            @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count | Should -Be 4
            @(Get-ADOrganizationalUnit -Filter * -SearchBase $testOU -Properties ProtectedFromAccidentalDeletion -Server $Server | Where-Object ProtectedFromAccidentalDeletion).Count | Should -Be 0
        }
        It "protects the OU and all child OUs, reporting each with -PassThru" {
            $results = @(Set-OZOADPad -OrganizationalUnitDN $testOU -Server $Server -PassThru)
            $results.Count | Should -Be 4
            $results.Status | Sort-Object -Unique | Should -Be "Changed"
            @(Get-ADOrganizationalUnit -Filter * -SearchBase $testOU -Properties ProtectedFromAccidentalDeletion -Server $Server | Where-Object ProtectedFromAccidentalDeletion).Count | Should -Be 4
        }
        It "reports AlreadySet on a second run" {
            (Set-OZOADPad -OrganizationalUnitDN $testOU -Server $Server -PassThru).Status | Sort-Object -Unique | Should -Be "AlreadySet"
        }
        It "unprotects only the subtree it is given with -Disable" {
            Set-OZOADPad -OrganizationalUnitDN ("OU=Child A," + $testOU) -Server $Server -Disable
            $protected = @(Get-ADOrganizationalUnit -Filter * -SearchBase $testOU -Properties ProtectedFromAccidentalDeletion -Server $Server | Where-Object ProtectedFromAccidentalDeletion)
            $protected.Name | Sort-Object | Should -Be @("Child B","OZOAD Integration Test")
        }
        It "accepts OU objects from the pipeline" {
            Get-ADOrganizationalUnit -Identity $testOU -Server $Server | Set-OZOADPad -Server $Server -Disable
            @(Get-ADOrganizationalUnit -Filter * -SearchBase $testOU -Properties ProtectedFromAccidentalDeletion -Server $Server | Where-Object ProtectedFromAccidentalDeletion).Count | Should -Be 0
        }
        It "accepts distinguished names and selected objects from the pipeline" {
            $testOU | Set-OZOADPad -Server $Server
            Get-ADOrganizationalUnit -Identity $testOU -Server $Server | Select-Object DistinguishedName | Set-OZOADPad -Server $Server -Disable
            @(Get-ADOrganizationalUnit -Filter * -SearchBase $testOU -Properties ProtectedFromAccidentalDeletion -Server $Server | Where-Object ProtectedFromAccidentalDeletion).Count | Should -Be 0
        }
        It "stops with an error for a DN that doesn't exist" {
            { Set-OZOADPad -OrganizationalUnitDN ("OU=No Such OU," + $domainDN) -Server $Server } | Should -Throw
        }
    }
}
