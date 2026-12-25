# Copyright (C) 2025-2026 Andy Lievertz
# This module is free software, released under the GNU General Public License,
# version 2 only (GPL-2.0-only). It comes with no warranty, to the extent permitted
# by law; see sections 11 and 12 of the licence:
# https://www.gnu.org/licenses/old-licenses/gpl-2.0.html
# SPDX-License-Identifier: GPL-2.0-only

# PRIVATE FUNCTIONS
# Get-OZOADConnectionParameter function
Function Get-OZOADConnectionParameter {
    <#
        .SYNOPSIS
        Builds the connection parameters for ActiveDirectory cmdlets.
        .DESCRIPTION
        The Get-OZOADConnectionParameter function returns a hashtable of the Server and Credential parameters that were provided, for splatting into ActiveDirectory cmdlets. This function isn't exported.
        .PARAMETER Server
        Specifies the domain or domain controller to connect to.
        .PARAMETER Credential
        Specifies the credential to connect with.
        .INPUTS
        None
        .OUTPUTS
        System.Collections.Hashtable. The function returns a hashtable that holds only the parameters that were provided.
    #>
    # Parameters
    [CmdletBinding()] Param (
        [Parameter(Mandatory=$false)][AllowEmptyString()][AllowNull()][String]$Server,
        [Parameter(Mandatory=$false)][AllowNull()][PSCredential]$Credential
    )
    # Create a hashtable to hold the connection parameters
    [Hashtable] $connectionParameters = @{}
    # Determine if Server is provided
    If ([String]::IsNullOrEmpty($Server) -eq $false) {
        # Server is provided; add it to the hashtable
        $connectionParameters.Server = $Server
    }
    # Determine if Credential is provided
    If ($null -ne $Credential) {
        # Credential is provided; add it to the hashtable
        $connectionParameters.Credential = $Credential
    }
    # Return the hashtable
    return $connectionParameters
}

# PUBLIC FUNCTIONS
# Get-OZOADBitLockerRecovery function
Function Get-OZOADBitLockerRecovery {
    <#
        .SYNOPSIS
        Gets BitLocker recovery information for an Active Directory computer.
        .DESCRIPTION
        The Get-OZOADBitLockerRecovery function gets the BitLocker recovery information stored in Active Directory for a computer, newest first. You can pipe several computers to it. The function writes a warning when a computer has no recovery information, or when a recovery password can't be read.
        .PARAMETER ComputerName
        Specifies the Active Directory computer to get BitLocker recovery information for. This parameter accepts pipeline input: names, Active Directory computer objects, or objects with a Name property.
        .PARAMETER ContinueOnError
        Indicates that the function writes a non-terminating error for each computer that can't be found and continues with the rest. By default, the first computer that can't be found stops the function.
        .PARAMETER Server
        Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.
        .PARAMETER Credential
        Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.
        .EXAMPLE
        Get-OZOADBitLockerRecovery -ComputerName "DESKTOP-OZO80202"
        This command gets the BitLocker recovery information for the computer DESKTOP-OZO80202.
        .EXAMPLE
        "DESKTOP-OZO80202","DESKTOP-OZO80203" | Get-OZOADBitLockerRecovery -ContinueOnError
        This command gets the BitLocker recovery information for two computers from the pipeline, and writes an error for any computer that can't be found instead of stopping.
        .INPUTS
        System.String. You can pipe computer names, Active Directory computer objects, or objects with a Name property to this function.
        .OUTPUTS
        PSCustomObject. The function returns an object with Created, PasswordID, Password and ComputerName properties for each recovery password.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Get-OZOADBitLockerRecovery.md
        .NOTES
        This function requires the ActiveDirectory module and permission to read the confidential msFVE-RecoveryPassword attribute.
        Recovery passwords are secrets. "Handling the output" in the README explains where they can end up, and how to grant only the right to read them: https://github.com/onezeroone-dev/OZOAD-PowerShell-Module#handling-the-output
    #>
    # Parameters
    [CmdletBinding()] [OutputType([PSCustomObject])] Param (
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Specifies the Active Directory computer to get BitLocker recovery information for. This parameter accepts pipeline input: names, Active Directory computer objects, or objects with a Name property.")][Alias("Name")][String]$ComputerName,
        [Parameter(Mandatory=$false,HelpMessage="Indicates that the function writes a non-terminating error for each computer that can't be found and continues with the rest. By default, the first computer that can't be found stops the function.")][Switch]$ContinueOnError,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.")][PSCredential]$Credential
    )
    Begin {
        # Build the connection parameters once for all pipeline input
        [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    }
    Process {
        # Iterate over ComputerName; it stays a single String, as in v1.0.0, because AD objects would bind their empty ComputerName property to a String[]
        ForEach ($computer in $ComputerName) {
            # Try to get the computer; its recovery objects are stored as its children
            Try {
                $adComputer = (Get-ADComputer -Identity $computer @connectionParameters -ErrorAction Stop)
                # Success
            } Catch {
                # Failure; determine if ContinueOnError is set
                If ($ContinueOnError.IsPresent -eq $true) {
                    # ContinueOnError is set; report the error and move on to the next computer
                    $PSCmdlet.WriteError($_)
                    Continue
                } Else {
                    # ContinueOnError is not set; stop, as v1.0.0 did
                    $PSCmdlet.ThrowTerminatingError($_)
                }
            }
            # Get the recovery objects that are direct children of the computer, newest first
            [Array] $recoveryObjects = @(Get-ADObject -Filter 'objectClass -eq "msFVE-RecoveryInformation"' -SearchBase $adComputer.DistinguishedName -SearchScope OneLevel -Properties "CN","whenCreated","msFVE-RecoveryPassword" @connectionParameters | Sort-Object -Property whenCreated -Descending)
            # Determine if no recovery objects were found
            If ($recoveryObjects.Count -eq 0) {
                # No recovery objects were found; warn so an empty result isn't mistaken for success, and mention permission because ordinary users can't see them at all
                Write-Warning -Message ("No BitLocker recovery information was found for " + $computer + ". If you expected some, check that you have permission to read BitLocker recovery information.")
                Continue
            }
            # Determine if any recovery password is unreadable
            If (@($recoveryObjects | Where-Object { [String]::IsNullOrEmpty($_."msFVE-RecoveryPassword") }).Count -gt 0) {
                # At least one password is empty; warn, because the usual cause is a missing right to read the confidential attribute
                Write-Warning -Message ("One or more BitLocker recovery passwords for " + $computer + " could not be read. Check that you have permission to read the msFVE-RecoveryPassword attribute.")
            }
            # Iterate over the recovery objects
            ForEach ($recoveryObject in $recoveryObjects) {
                # Return the recovery information; CN has the format "<timestamp>{<password ID>}" and the password ID matches the one shown on the BitLocker recovery screen
                [PSCustomObject]@{
                    Created      = $recoveryObject.whenCreated
                    PasswordID   = [Regex]::Match($recoveryObject.CN, '(?<=\{).+?(?=\})').Value
                    Password     = $recoveryObject."msFVE-RecoveryPassword"
                    ComputerName = $adComputer.Name
                }
            }
        }
    }
}

# Get-OZOADComputer function
Function Get-OZOADComputer {
    <#
        .SYNOPSIS
        Gets Active Directory computers with the properties you specify.
        .DESCRIPTION
        The Get-OZOADComputer function gets Active Directory computers by name, from a list, a file or the pipeline, or gets all computers, and returns the properties you specify. Before version 1.1.0, this function was named Get-OZOADComputers; that name still works as an alias and behaves the same.
        .PARAMETER ComputerList
        Specifies one or more computers to get. This parameter accepts pipeline input and can be combined with ComputerFile. If you omit both ComputerList and ComputerFile, the function gets all computers.
        .PARAMETER ComputerFile
        Specifies a file that lists the computers to get, one per line. Blank lines and surrounding spaces are ignored. This parameter can be combined with ComputerList. If you omit both ComputerList and ComputerFile, the function gets all computers.
        .PARAMETER ComputerProperties
        Specifies one or more properties to return for each computer. By default, the function returns all properties. Include Name to identify each computer in the output.
        .PARAMETER Enabled
        Indicates that the function returns only enabled computers.
        .PARAMETER SearchBase
        Specifies the distinguished name of the container to search when the function gets all computers. This parameter is ignored when you use ComputerList or ComputerFile.
        .PARAMETER ContinueOnError
        Indicates that the function writes a non-terminating error for each computer that can't be found and continues with the rest. By default, the first computer that can't be found stops the function.
        .PARAMETER Server
        Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.
        .PARAMETER Credential
        Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.
        .EXAMPLE
        Get-OZOADComputer -ComputerList "DESKTOP-OZO80202","DESKTOP-OZO80203" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" | Format-Table
        This command gets two computers and shows their name, creation time and primary group in a table.
        .EXAMPLE
        Get-OZOADComputer -ComputerFile "$HOME\computers.txt" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" -ContinueOnError | Export-Csv -Path "$HOME\ozoADComputers.csv"
        This command gets the computers listed in a file, skipping any that can't be found, and exports the requested properties to a CSV file.
        .EXAMPLE
        Get-OZOADComputer -Enabled -SearchBase "OU=Workstations,DC=contoso,DC=com" -ComputerProperties "Name","OperatingSystem"
        This command gets every enabled computer in the Workstations OU and returns its name and operating system.
        .INPUTS
        System.String. You can pipe computer names to this function.
        .OUTPUTS
        Microsoft.ActiveDirectory.Management.ADComputer. When all properties are requested, the function returns the computer objects.
        .OUTPUTS
        PSCustomObject. When you use ComputerProperties to request specific properties, the function returns objects with only those properties.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Get-OZOADComputer.md
        .NOTES
        This function requires the ActiveDirectory module. Computers are identified by name, distinguished name, GUID or SID. Duplicate names (ignoring case) are queried once.
        With no properties named, the results can include LAPS passwords and other secrets. See "Handling the output" in the README before you export them: https://github.com/onezeroone-dev/OZOAD-PowerShell-Module#handling-the-output
    #>
    # Parameters
    [CmdletBinding()] [Alias("Get-OZOADComputers")] [OutputType("Microsoft.ActiveDirectory.Management.ADComputer",[PSCustomObject])] Param (
        [Parameter(Mandatory=$false,ValueFromPipeline=$true,HelpMessage="Specifies one or more computers to get. This parameter accepts pipeline input and can be combined with ComputerFile. If you omit both ComputerList and ComputerFile, the function gets all computers.")][AllowNull()][AllowEmptyCollection()][String[]]$ComputerList = @(),
        [Parameter(Mandatory=$false,HelpMessage="Specifies a file that lists the computers to get, one per line. Blank lines and surrounding spaces are ignored. This parameter can be combined with ComputerList. If you omit both ComputerList and ComputerFile, the function gets all computers.")][ValidateScript({ [String]::IsNullOrEmpty($_) -or (Test-Path -LiteralPath $_ -PathType Leaf) })][String]$ComputerFile = $null,
        [Parameter(Mandatory=$false,HelpMessage="Specifies one or more properties to return for each computer. By default, the function returns all properties. Include Name to identify each computer in the output.")][String[]]$ComputerProperties = "*",
        [Parameter(Mandatory=$false,HelpMessage="Indicates that the function returns only enabled computers.")][Switch]$Enabled,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the distinguished name of the container to search when the function gets all computers. This parameter is ignored when you use ComputerList or ComputerFile.")][String]$SearchBase,
        [Parameter(Mandatory=$false,HelpMessage="Indicates that the function writes a non-terminating error for each computer that can't be found and continues with the rest. By default, the first computer that can't be found stops the function.")][Switch]$ContinueOnError,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.")][PSCredential]$Credential
    )
    Begin {
        # Create a list to hold the requested computer names, from parameters, the pipeline and the file
        [System.Collections.Generic.List[String]] $requestedNames = @()
        # Build the connection parameters
        [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    }
    Process {
        # Iterate over ComputerList (or the pipeline input); add each computer to the list
        ForEach ($computer in $ComputerList) { $requestedNames.Add($computer) }
    }
    End {
        # Determine if ComputerFile is provided
        If ([String]::IsNullOrEmpty($ComputerFile) -eq $false) {
            # ComputerFile is provided; add each line to the list
            ForEach ($line in @(Get-Content -LiteralPath $ComputerFile -ErrorAction Stop)) { $requestedNames.Add($line) }
        }
        # Note whether every property ("*") is requested
        [Boolean] $allProperties = ($ComputerProperties -contains "*")
        # Determine if any computers were requested, or if input was piped in
        If ($requestedNames.Count -gt 0 -or $PSCmdlet.MyInvocation.ExpectingInput -eq $true) {
            # Computers were requested; create a case-insensitive set to skip duplicates
            [System.Collections.Generic.HashSet[String]] $seenNames = [System.Collections.Generic.HashSet[String]]::new([System.StringComparer]::OrdinalIgnoreCase)
            # Iterate over the requested computers
            ForEach ($requestedName in $requestedNames) {
                # Determine if the entry is blank; skip it
                If ([String]::IsNullOrWhiteSpace($requestedName) -eq $true) { Continue }
                # Remove surrounding spaces
                [String] $computer = $requestedName.Trim()
                # Determine if the computer was already queried; skip it
                If ($seenNames.Add($computer) -eq $false) { Continue }
                # Try to get the computer with the requested properties
                Try {
                    $adComputer = (Get-ADComputer -Identity $computer -Properties $ComputerProperties @connectionParameters -ErrorAction Stop)
                    # Success
                } Catch {
                    # Failure; determine if ContinueOnError is set
                    If ($ContinueOnError.IsPresent -eq $true) {
                        # ContinueOnError is set; report the error and move on to the next computer
                        $PSCmdlet.WriteError($_)
                        Continue
                    } Else {
                        # ContinueOnError is not set; stop, as v1.0.0 did
                        $PSCmdlet.ThrowTerminatingError($_)
                    }
                }
                # Determine if only enabled computers are requested and this one isn't enabled; skip it
                If ($Enabled.IsPresent -eq $true -and $adComputer.Enabled -ne $true) { Continue }
                # Determine if every property is requested; return the computer, or else only the requested properties
                If ($allProperties -eq $true) { $adComputer } Else { $adComputer | Select-Object -Property $ComputerProperties }
            }
            # Determine if the input held no usable computer names
            If ($seenNames.Count -eq 0) {
                # Nothing usable was found; warn rather than silently returning nothing
                Write-Warning -Message "No computer names were found in ComputerList, ComputerFile or the pipeline."
            }
        } Else {
            # No computers were requested; build a query for all computers
            [Hashtable] $queryParameters = @{ Filter = "*"; ResultSetSize = $null; Properties = $ComputerProperties }
            # Determine if only enabled computers are requested; let the domain controller filter out disabled ones
            If ($Enabled.IsPresent -eq $true) { $queryParameters.Filter = 'Enabled -eq $true' }
            # Determine if SearchBase is provided; add it to the query
            If ([String]::IsNullOrEmpty($SearchBase) -eq $false) { $queryParameters.SearchBase = $SearchBase }
            # Determine if every property is requested
            If ($allProperties -eq $true) {
                # Every property is requested; return each computer as it arrives
                Get-ADComputer @queryParameters @connectionParameters
            } Else {
                # Specific properties are requested; return only those
                Get-ADComputer @queryParameters @connectionParameters | Select-Object -Property $ComputerProperties
            }
        }
    }
}

# Get-OZOADUser function
Function Get-OZOADUser {
    <#
        .SYNOPSIS
        Gets Active Directory users with the properties you specify.
        .DESCRIPTION
        The Get-OZOADUser function gets Active Directory users by name, from a list, a file or the pipeline, or gets all users, and returns the properties you specify. Before version 1.1.0, this function was named Get-OZOADUsers; that name still works as an alias and behaves the same.
        .PARAMETER UserList
        Specifies one or more users to get. This parameter accepts pipeline input and can be combined with UserFile. If you omit both UserList and UserFile, the function gets all users.
        .PARAMETER UserFile
        Specifies a file that lists the users to get, one per line. Blank lines and surrounding spaces are ignored. This parameter can be combined with UserList. If you omit both UserList and UserFile, the function gets all users.
        .PARAMETER UserProperties
        Specifies one or more properties to return for each user. By default, the function returns all properties. Include SamAccountName to identify each user in the output.
        .PARAMETER Enabled
        Indicates that the function returns only enabled users.
        .PARAMETER SearchBase
        Specifies the distinguished name of the container to search when the function gets all users. This parameter is ignored when you use UserList or UserFile.
        .PARAMETER ContinueOnError
        Indicates that the function writes a non-terminating error for each user that can't be found and continues with the rest. By default, the first user that can't be found stops the function.
        .PARAMETER Server
        Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.
        .PARAMETER Credential
        Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.
        .EXAMPLE
        Get-OZOADUser -UserList "msantos","gkaplan" -UserProperties "SamAccountName","DisplayName","EmailAddress" | Format-Table
        This command gets two users and shows their account name, display name and email address in a table.
        .EXAMPLE
        Get-OZOADUser -UserFile "$HOME\users.txt" -UserProperties "SamAccountName","DisplayName","EmailAddress" -ContinueOnError | Export-Csv -Path "$HOME\ozoADUsers.csv"
        This command gets the users listed in a file, skipping any that can't be found, and exports the requested properties to a CSV file.
        .EXAMPLE
        Get-OZOADUser -Enabled -SearchBase "OU=People,DC=contoso,DC=com" -UserProperties "SamAccountName","LastLogonDate"
        This command gets every enabled user in the People OU and returns the account name and last logon date.
        .INPUTS
        System.String. You can pipe user names to this function.
        .OUTPUTS
        Microsoft.ActiveDirectory.Management.ADUser. When all properties are requested, the function returns the user objects.
        .OUTPUTS
        PSCustomObject. When you use UserProperties to request specific properties, the function returns objects with only those properties.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Get-OZOADUser.md
        .NOTES
        This function requires the ActiveDirectory module. Users are identified by SamAccountName, distinguished name, GUID or SID; UPN and display name aren't accepted. Duplicate names (ignoring case) are queried once.
        With no properties named, the results can include people's personal data, such as phone numbers and addresses. See "Handling the output" in the README before you export them: https://github.com/onezeroone-dev/OZOAD-PowerShell-Module#handling-the-output
    #>
    # Parameters
    [CmdletBinding()] [Alias("Get-OZOADUsers")] [OutputType("Microsoft.ActiveDirectory.Management.ADUser",[PSCustomObject])] Param (
        [Parameter(Mandatory=$false,ValueFromPipeline=$true,HelpMessage="Specifies one or more users to get. This parameter accepts pipeline input and can be combined with UserFile. If you omit both UserList and UserFile, the function gets all users.")][AllowNull()][AllowEmptyCollection()][String[]]$UserList = @(),
        [Parameter(Mandatory=$false,HelpMessage="Specifies a file that lists the users to get, one per line. Blank lines and surrounding spaces are ignored. This parameter can be combined with UserList. If you omit both UserList and UserFile, the function gets all users.")][ValidateScript({ [String]::IsNullOrEmpty($_) -or (Test-Path -LiteralPath $_ -PathType Leaf) })][String]$UserFile = $null,
        [Parameter(Mandatory=$false,HelpMessage="Specifies one or more properties to return for each user. By default, the function returns all properties. Include SamAccountName to identify each user in the output.")][String[]]$UserProperties = "*",
        [Parameter(Mandatory=$false,HelpMessage="Indicates that the function returns only enabled users.")][Switch]$Enabled,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the distinguished name of the container to search when the function gets all users. This parameter is ignored when you use UserList or UserFile.")][String]$SearchBase,
        [Parameter(Mandatory=$false,HelpMessage="Indicates that the function writes a non-terminating error for each user that can't be found and continues with the rest. By default, the first user that can't be found stops the function.")][Switch]$ContinueOnError,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.")][PSCredential]$Credential
    )
    Begin {
        # Create a list to hold the requested user names, from parameters, the pipeline and the file
        [System.Collections.Generic.List[String]] $requestedNames = @()
        # Build the connection parameters
        [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    }
    Process {
        # Iterate over UserList (or the pipeline input); add each user to the list
        ForEach ($user in $UserList) { $requestedNames.Add($user) }
    }
    End {
        # Determine if UserFile is provided
        If ([String]::IsNullOrEmpty($UserFile) -eq $false) {
            # UserFile is provided; add each line to the list
            ForEach ($line in @(Get-Content -LiteralPath $UserFile -ErrorAction Stop)) { $requestedNames.Add($line) }
        }
        # Note whether every property ("*") is requested
        [Boolean] $allProperties = ($UserProperties -contains "*")
        # Determine if any users were requested, or if input was piped in
        If ($requestedNames.Count -gt 0 -or $PSCmdlet.MyInvocation.ExpectingInput -eq $true) {
            # Users were requested; create a case-insensitive set to skip duplicates
            [System.Collections.Generic.HashSet[String]] $seenNames = [System.Collections.Generic.HashSet[String]]::new([System.StringComparer]::OrdinalIgnoreCase)
            # Iterate over the requested users
            ForEach ($requestedName in $requestedNames) {
                # Determine if the entry is blank; skip it
                If ([String]::IsNullOrWhiteSpace($requestedName) -eq $true) { Continue }
                # Remove surrounding spaces
                [String] $user = $requestedName.Trim()
                # Determine if the user was already queried; skip it
                If ($seenNames.Add($user) -eq $false) { Continue }
                # Try to get the user with the requested properties
                Try {
                    $adUser = (Get-ADUser -Identity $user -Properties $UserProperties @connectionParameters -ErrorAction Stop)
                    # Success
                } Catch {
                    # Failure; determine if ContinueOnError is set
                    If ($ContinueOnError.IsPresent -eq $true) {
                        # ContinueOnError is set; report the error and move on to the next user
                        $PSCmdlet.WriteError($_)
                        Continue
                    } Else {
                        # ContinueOnError is not set; stop, as v1.0.0 did
                        $PSCmdlet.ThrowTerminatingError($_)
                    }
                }
                # Determine if only enabled users are requested and this one isn't enabled; skip it
                If ($Enabled.IsPresent -eq $true -and $adUser.Enabled -ne $true) { Continue }
                # Determine if every property is requested; return the user, or else only the requested properties
                If ($allProperties -eq $true) { $adUser } Else { $adUser | Select-Object -Property $UserProperties }
            }
            # Determine if the input held no usable user names
            If ($seenNames.Count -eq 0) {
                # Nothing usable was found; warn rather than silently returning nothing
                Write-Warning -Message "No user names were found in UserList, UserFile or the pipeline."
            }
        } Else {
            # No users were requested; build a query for all users
            [Hashtable] $queryParameters = @{ Filter = "*"; ResultSetSize = $null; Properties = $UserProperties }
            # Determine if only enabled users are requested; let the domain controller filter out disabled ones
            If ($Enabled.IsPresent -eq $true) { $queryParameters.Filter = 'Enabled -eq $true' }
            # Determine if SearchBase is provided; add it to the query
            If ([String]::IsNullOrEmpty($SearchBase) -eq $false) { $queryParameters.SearchBase = $SearchBase }
            # Determine if every property is requested
            If ($allProperties -eq $true) {
                # Every property is requested; return each user as it arrives
                Get-ADUser @queryParameters @connectionParameters
            } Else {
                # Specific properties are requested; return only those
                Get-ADUser @queryParameters @connectionParameters | Select-Object -Property $UserProperties
            }
        }
    }
}

# New-OZOADExtendedRightsMap function
Function New-OZOADExtendedRightsMap {
    <#
        .SYNOPSIS
        Creates a map of extended right names to their rights GUIDs.
        .DESCRIPTION
        The New-OZOADExtendedRightsMap function returns a hashtable that maps the display name of each extended right in the forest to its rights GUID, for use in Active Directory delegation access rules. Property sets and validated writes are included. The function writes a warning that lists any display names that appear more than once, because only the last GUID for each is kept.
        .PARAMETER Server
        Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.
        .PARAMETER Credential
        Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.
        .EXAMPLE
        [Hashtable]$erMap = (New-OZOADExtendedRightsMap)
        This command creates the extended rights map and saves it in a variable.
        .EXAMPLE
        $erMap = New-OZOADExtendedRightsMap; $erMap["Reset Password"]
        This command creates the map and returns the rights GUID of the Reset Password extended right.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Collections.Hashtable. The function returns a hashtable whose keys are display names and whose values are GUIDs.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/New-OZOADExtendedRightsMap.md
        .NOTES
        This function requires the ActiveDirectory module. Use a value as the ObjectType GUID of an ActiveDirectoryAccessRule with the ExtendedRight right.
    #>
    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions","",Justification="Builds an in-memory hashtable only; nothing in AD is changed.")]
    [CmdletBinding()] [OutputType([Hashtable])] Param (
        [Parameter(Mandatory=$false,HelpMessage="Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.")][PSCredential]$Credential
    )
    # Build the connection parameters
    [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    # Get the RootDSE to find the configuration naming context; stop if the directory can't be reached
    $rootDse = (Get-ADRootDSE @connectionParameters -ErrorAction Stop)
    # Create the map and a list to hold repeated display names
    [Hashtable] $extendedRightsMap = @{}
    [System.Collections.Generic.List[String]] $duplicateNames = @()
    # Set Get-ADObject parameters to find every control access right that has a rights GUID
    [Hashtable] $extendedMapParameters = @{
        SearchBase = $rootDse.ConfigurationNamingContext
        LDAPFilter = "(&(objectclass=controlAccessRight)(rightsguid=*))"
        Properties = @("displayName","rightsGuid")
    }
    # Iterate over the control access rights
    ForEach ($controlAccessRight in @(Get-ADObject @extendedMapParameters @connectionParameters -ErrorAction Stop)) {
        # Determine if the right has no display name; skip it, because it can't be used as a key
        If ([String]::IsNullOrEmpty($controlAccessRight.displayName) -eq $true) { Continue }
        # Determine if the display name is already in the map; note it as repeated
        If ($extendedRightsMap.ContainsKey($controlAccessRight.displayName) -eq $true) { $duplicateNames.Add($controlAccessRight.displayName) }
        # Map the display name to its rights GUID
        $extendedRightsMap[$controlAccessRight.displayName] = [System.Guid]$controlAccessRight.rightsGuid
    }
    # Determine if any display names were repeated
    If ($duplicateNames.Count -gt 0) {
        # Some were repeated; warn, because only the last GUID for each is kept
        Write-Warning -Message ("These extended rights display names appear more than once; only the last GUID found for each is kept: " + (($duplicateNames | Sort-Object -Unique) -join ", "))
    }
    # Return the map
    return $extendedRightsMap
}

# New-OZOADGuidMap function
Function New-OZOADGuidMap {
    <#
        .SYNOPSIS
        Creates a map of schema class and attribute names to their schema GUIDs.
        .DESCRIPTION
        The New-OZOADGuidMap function returns a hashtable that maps the lDAPDisplayName of each class and attribute in the schema to its schemaIDGUID, for use in Active Directory delegation access rules.
        .PARAMETER Server
        Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.
        .PARAMETER Credential
        Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.
        .EXAMPLE
        [Hashtable]$guidMap = (New-OZOADGuidMap)
        This command creates the schema GUID map and saves it in a variable.
        .EXAMPLE
        $guidMap = New-OZOADGuidMap; $guidMap["user"]
        This command creates the map and returns the schemaIDGUID of the user class.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Collections.Hashtable. The function returns a hashtable whose keys are lDAPDisplayName values and whose values are GUIDs.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/New-OZOADGuidMap.md
        .NOTES
        This function requires the ActiveDirectory module. Use a value as the ObjectType (an attribute or child class) or InheritedObjectType GUID of an ActiveDirectoryAccessRule.
    #>
    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions","",Justification="Builds an in-memory hashtable only; nothing in AD is changed.")]
    [CmdletBinding()] [OutputType([Hashtable])] Param (
        [Parameter(Mandatory=$false,HelpMessage="Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.")][PSCredential]$Credential
    )
    # Build the connection parameters
    [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    # Get the RootDSE to find the schema naming context; stop if the directory can't be reached
    $rootDse = (Get-ADRootDSE @connectionParameters -ErrorAction Stop)
    # Create the map
    [Hashtable] $guidMap = @{}
    # Set Get-ADObject parameters to find every schema class and attribute
    [Hashtable] $guidMapParameters = @{
        SearchBase = $rootDse.SchemaNamingContext
        LDAPFilter = "(schemaidguid=*)"
        Properties = @("lDAPDisplayName","schemaIDGUID")
    }
    # Iterate over the schema objects
    ForEach ($schemaObject in @(Get-ADObject @guidMapParameters @connectionParameters -ErrorAction Stop)) {
        # Determine if the object has no lDAPDisplayName; skip it, because it can't be used as a key
        If ([String]::IsNullOrEmpty($schemaObject.lDAPDisplayName) -eq $true) { Continue }
        # Map the lDAPDisplayName to its schemaIDGUID (stored as bytes)
        $guidMap[$schemaObject.lDAPDisplayName] = [System.Guid]$schemaObject.schemaIDGUID
    }
    # Return the map
    return $guidMap
}

# Set-OZOADPad function
Function Set-OZOADPad {
    <#
        .SYNOPSIS
        Sets Protection from Accidental Deletion on an organizational unit and its child OUs.
        .DESCRIPTION
        The Set-OZOADPad function enables Protection from Accidental Deletion for an organizational unit (OU) and all its child OUs, or disables it when you use the Disable parameter. OUs that are already in the requested state aren't changed. If an OU can't be changed, the function writes a non-terminating error and continues with the remaining OUs.
        .PARAMETER OrganizationalUnitDN
        Specifies the distinguished name of the organizational unit, or of the domain root, to process. This parameter accepts pipeline input: distinguished names, Active Directory objects, or objects with a DistinguishedName property.
        .PARAMETER Disable
        Indicates that the function disables Protection from Accidental Deletion for the OU and all its child OUs. By default, the function enables it.
        .PARAMETER PassThru
        Returns an object for each OU, with its DistinguishedName, ProtectedFromAccidentalDeletion and Status (Changed, AlreadySet or Failed). By default, this function doesn't generate any output.
        .PARAMETER Server
        Specifies the domain or domain controller to use. If you omit this parameter, the function uses the current domain.
        .PARAMETER Credential
        Specifies the credential to use. If you omit this parameter, the function uses the current user's credentials.
        .PARAMETER WhatIf
        Shows what would happen if the function runs. The function doesn't run.
        .PARAMETER Confirm
        Prompts you for confirmation before running the function.
        .EXAMPLE
        Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com"
        This command enables Protection from Accidental Deletion for the People OU and every OU below it.
        .EXAMPLE
        Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -Disable -WhatIf
        This command shows which OUs would have their protection disabled, without changing them.
        .EXAMPLE
        Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -PassThru | Where-Object Status -eq "Failed"
        This command enables the protection and returns only the OUs that couldn't be changed.
        .INPUTS
        System.String. You can pipe distinguished names, Active Directory objects, or objects with a DistinguishedName property to this function.
        .OUTPUTS
        None. By default, this function returns no output.
        .OUTPUTS
        PSCustomObject. When you use the PassThru parameter, this function returns an object for each OU.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Set-OZOADPad.md
        .NOTES
        This function requires the ActiveDirectory module and permission to change the permissions (ACL) of each OU, because the protection is stored as a deny-delete permission.
    #>
    # Parameters
    [CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact="Medium")] [OutputType([PSCustomObject])] Param (
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Specifies the distinguished name of the organizational unit, or of the domain root, to process. This parameter accepts pipeline input: distinguished names, Active Directory objects, or objects with a DistinguishedName property.")][Alias("DistinguishedName")][String]$OrganizationalUnitDN,
        [Parameter(Mandatory=$false,HelpMessage="Indicates that the function disables Protection from Accidental Deletion for the OU and all its child OUs. By default, the function enables it.")][Switch]$Disable,
        [Parameter(Mandatory=$false,HelpMessage="Returns an object for each OU, with its DistinguishedName, ProtectedFromAccidentalDeletion and Status (Changed, AlreadySet or Failed). By default, this function doesn't generate any output.")][Switch]$PassThru,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the domain or domain controller to use. If you omit this parameter, the function uses the current domain.")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the credential to use. If you omit this parameter, the function uses the current user's credentials.")][PSCredential]$Credential
    )
    Begin {
        # Build the connection parameters
        [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
        # Set the requested state: protected unless Disable is specified
        [Boolean] $protect = ($Disable.IsPresent -eq $false)
    }
    Process {
        # Get the OU and all child OUs with their current state; stop if the distinguished name can't be found
        [Array] $organizationalUnits = @(Get-ADOrganizationalUnit -Filter * -SearchBase $OrganizationalUnitDN -SearchScope Subtree -Properties ProtectedFromAccidentalDeletion @connectionParameters -ErrorAction Stop)
        # Iterate over the OUs
        ForEach ($organizationalUnit in $organizationalUnits) {
            # Determine if the OU is already in the requested state
            If ($organizationalUnit.ProtectedFromAccidentalDeletion -eq $protect) {
                # OU is already in the requested state; set status
                [String] $status = "AlreadySet"
            # ElseIf determine if ShouldProcess confirms the change
            } ElseIf ($PSCmdlet.ShouldProcess($organizationalUnit.DistinguishedName, ("Set ProtectedFromAccidentalDeletion to " + $protect))) {
                # Change is confirmed; try to set ProtectedFromAccidentalDeletion
                Try {
                    Set-ADOrganizationalUnit -Identity $organizationalUnit.DistinguishedName -ProtectedFromAccidentalDeletion $protect -Confirm:$false @connectionParameters -ErrorAction Stop
                    # Success; set status
                    [String] $status = "Changed"
                } Catch {
                    # Failure; report the error, set status and move on to the next OU
                    $PSCmdlet.WriteError($_)
                    [String] $status = "Failed"
                }
            } Else {
                # Change was declined, or WhatIf is set; report nothing for this OU
                Continue
            }
            # Determine if PassThru is set
            If ($PassThru.IsPresent -eq $true) {
                # PassThru is set; return the result for this OU
                [PSCustomObject]@{
                    DistinguishedName               = $organizationalUnit.DistinguishedName
                    ProtectedFromAccidentalDeletion = If ($status -eq "Failed") { $organizationalUnit.ProtectedFromAccidentalDeletion } Else { $protect }
                    Status                          = $status
                }
            }
        }
    }
}

# Export the public functions and the aliases that keep pre-v1.1.0 names working
Export-ModuleMember -Function Get-OZOADBitLockerRecovery,Get-OZOADComputer,Get-OZOADUser,New-OZOADExtendedRightsMap,New-OZOADGuidMap,Set-OZOADPad -Alias Get-OZOADComputers,Get-OZOADUsers
