# PRIVATE FUNCTIONS
# Get-OZOADConnectionParameter function
Function Get-OZOADConnectionParameter {
    <#
        .SYNOPSIS
        See description.
        .DESCRIPTION
        Returns a hashtable of the Server and Credential parameters that were provided, for splatting into ActiveDirectory cmdlets. This function is not exported.
        .PARAMETER Server
        The domain or domain controller to connect to.
        .PARAMETER Credential
        The credential to connect with.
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
        See description.
        .DESCRIPTION
        Returns BitLocker recovery information for an AD computer object, newest first. Accepts several computers from the pipeline. Writes a warning when a computer has no recovery information, or when a recovery password can't be read.
        .PARAMETER ComputerName
        The AD computer to query for BitLocker recovery information. Accepts pipeline input: names, AD computer objects, or objects with a Name property.
        .PARAMETER ContinueOnError
        Write a non-terminating error for each computer that can't be found and continue with the rest. Without this switch, the first computer that can't be found stops the function.
        .PARAMETER Server
        The domain or domain controller to query. When omitted, uses the current domain.
        .PARAMETER Credential
        The credential to query with. When omitted, uses the current user.
        .EXAMPLE
        Get-OZOADBitLockerRecovery -ComputerName "DESKTOP-OZO80202"
        .EXAMPLE
        "DESKTOP-OZO80202","DESKTOP-OZO80203" | Get-OZOADBitLockerRecovery -ContinueOnError
        .OUTPUTS
        PSCustomObject with Created, PasswordID, Password and ComputerName.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Get-OZOADBitLockerRecovery.md
        .NOTES
        This function requires the ActiveDirectory module and permission to read the confidential msFVE-RecoveryPassword attribute.
    #>
    # Parameters
    [CmdletBinding()] [OutputType([PSCustomObject])] Param (
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Computer name")][Alias("Name")][String]$ComputerName,
        [Parameter(Mandatory=$false,HelpMessage="Continue when a computer can't be found")][Switch]$ContinueOnError,
        [Parameter(Mandatory=$false,HelpMessage="Domain or domain controller to query")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Credential to query with")][PSCredential]$Credential
    )
    Begin {
        # Build the connection parameters once for all pipeline input
        [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    }
    Process {
        # ComputerName is a single String, as in v1.0.0: AD objects report every property name, so a String[] parameter
        # would bind their empty ComputerName property instead of falling back to the object's distinguished name
        ForEach ($computer in $ComputerName) {
            # Get the computer; its recovery objects are stored as its children
            Try {
                $adComputer = (Get-ADComputer -Identity $computer @connectionParameters -ErrorAction Stop)
            } Catch {
                # Determine if ContinueOnError is set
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
            # Determine if any recovery objects were found
            If ($recoveryObjects.Count -eq 0) {
                # None were found; warn so an empty result isn't mistaken for success. Ordinary users can't see recovery objects at all, so say so
                Write-Warning -Message ("No BitLocker recovery information was found for " + $computer + ". If you expected some, check that you have permission to read BitLocker recovery information.")
                Continue
            }
            # Determine if any recovery password is unreadable
            If (@($recoveryObjects | Where-Object { [String]::IsNullOrEmpty($_."msFVE-RecoveryPassword") }).Count -gt 0) {
                # At least one password is empty; the usual cause is a missing right to read the confidential attribute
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
        See description.
        .DESCRIPTION
        Returns AD computers including specified properties. Called as Get-OZOADComputers, its name before v1.1.0, it behaves the same.
        .PARAMETER ComputerList
        One or more computers to query. Accepts pipeline input. May be combined with ComputerFile. Returns all computers when ComputerList and ComputerFile are omitted.
        .PARAMETER ComputerFile
        A file containing computers to query (one per line). Blank lines and surrounding spaces are ignored. May be combined with ComputerList. Returns all computers when ComputerList and ComputerFile are omitted.
        .PARAMETER ComputerProperties
        One or more properties to return. When omitted, returns all properties. Include Name to identify each computer in the output.
        .PARAMETER Enabled
        Return only enabled computers.
        .PARAMETER SearchBase
        The distinguished name of the container to search when returning all computers. Ignored when ComputerList or ComputerFile is provided.
        .PARAMETER ContinueOnError
        Write a non-terminating error for each computer that can't be found and continue with the rest. Without this switch, the first computer that can't be found stops the function.
        .PARAMETER Server
        The domain or domain controller to query. When omitted, uses the current domain.
        .PARAMETER Credential
        The credential to query with. When omitted, uses the current user.
        .EXAMPLE
        Get-OZOADComputer -ComputerList "DESKTOP-OZO80202","DESKTOP-OZO80203" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" | Format-Table
        .EXAMPLE
        Get-OZOADComputer -ComputerFile "C:\Temp\computers.txt" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" -ContinueOnError | Export-Csv -Path "C:\Temp\ozoADComputers.csv"
        .EXAMPLE
        Get-OZOADComputer -Enabled -SearchBase "OU=Workstations,DC=contoso,DC=com" -ComputerProperties "Name","OperatingSystem"
        .OUTPUTS
        Microsoft.ActiveDirectory.Management.ADComputer when all properties are requested; otherwise PSCustomObject with the requested properties.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Get-OZOADComputer.md
        .NOTES
        This function requires the ActiveDirectory module. Computers are identified by name, distinguished name, GUID or SID.
    #>
    # Parameters
    [CmdletBinding()] [Alias("Get-OZOADComputers")] [OutputType("Microsoft.ActiveDirectory.Management.ADComputer",[PSCustomObject])] Param (
        [Parameter(Mandatory=$false,ValueFromPipeline=$true,HelpMessage="List of computers")][AllowNull()][AllowEmptyCollection()][String[]]$ComputerList = @(),
        [Parameter(Mandatory=$false,HelpMessage="File containing computers")][ValidateScript({ [String]::IsNullOrEmpty($_) -or (Test-Path -LiteralPath $_ -PathType Leaf) })][String]$ComputerFile = $null,
        [Parameter(Mandatory=$false,HelpMessage="List of properties to obtain for each computer")][String[]]$ComputerProperties = "*",
        [Parameter(Mandatory=$false,HelpMessage="Return only enabled computers")][Switch]$Enabled,
        [Parameter(Mandatory=$false,HelpMessage="Container to search when returning all computers")][String]$SearchBase,
        [Parameter(Mandatory=$false,HelpMessage="Continue when a computer can't be found")][Switch]$ContinueOnError,
        [Parameter(Mandatory=$false,HelpMessage="Domain or domain controller to query")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Credential to query with")][PSCredential]$Credential
    )
    Begin {
        # Create a list to hold the requested computer names, from parameters, the pipeline and the file
        [System.Collections.Generic.List[String]] $requestedNames = @()
        # Build the connection parameters
        [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    }
    Process {
        # Add each computer from ComputerList (or the pipeline) to the list
        ForEach ($computer in $ComputerList) { $requestedNames.Add($computer) }
    }
    End {
        # Determine if ComputerFile is provided
        If ([String]::IsNullOrEmpty($ComputerFile) -eq $false) {
            # ComputerFile is provided; add each line to the list
            ForEach ($line in @(Get-Content -LiteralPath $ComputerFile -ErrorAction Stop)) { $requestedNames.Add($line) }
        }
        # Determine if every property is requested
        [Boolean] $allProperties = ($ComputerProperties -contains "*")
        # Determine if any computers were requested, or if input was piped in
        If ($requestedNames.Count -gt 0 -or $PSCmdlet.MyInvocation.ExpectingInput -eq $true) {
            # Computers were requested; create a case-insensitive set to skip duplicates
            [System.Collections.Generic.HashSet[String]] $seenNames = [System.Collections.Generic.HashSet[String]]::new([System.StringComparer]::OrdinalIgnoreCase)
            # Iterate over the requested computers
            ForEach ($requestedName in $requestedNames) {
                # Skip blank entries
                If ([String]::IsNullOrWhiteSpace($requestedName) -eq $true) { Continue }
                # Remove surrounding spaces, then skip the computer if it was already queried
                [String] $computer = $requestedName.Trim()
                If ($seenNames.Add($computer) -eq $false) { Continue }
                # Get the computer with the requested properties
                Try {
                    $adComputer = (Get-ADComputer -Identity $computer -Properties $ComputerProperties @connectionParameters -ErrorAction Stop)
                } Catch {
                    # Determine if ContinueOnError is set
                    If ($ContinueOnError.IsPresent -eq $true) {
                        # ContinueOnError is set; report the error and move on to the next computer
                        $PSCmdlet.WriteError($_)
                        Continue
                    } Else {
                        # ContinueOnError is not set; stop, as v1.0.0 did
                        $PSCmdlet.ThrowTerminatingError($_)
                    }
                }
                # Skip the computer if only enabled computers are requested and it isn't enabled
                If ($Enabled.IsPresent -eq $true -and $adComputer.Enabled -ne $true) { Continue }
                # Return the computer, or only the requested properties
                If ($allProperties -eq $true) { $adComputer } Else { $adComputer | Select-Object -Property $ComputerProperties }
            }
            # Determine if the input held no usable computer names
            If ($seenNames.Count -eq 0) {
                # Nothing usable was found; warn rather than silently returning nothing
                Write-Warning -Message "No computer names were found in ComputerList, ComputerFile or the pipeline."
            }
        } Else {
            # No computers were requested; build a query for all computers, letting the domain controller filter disabled ones
            [Hashtable] $queryParameters = @{ Filter = "*"; ResultSetSize = $null; Properties = $ComputerProperties }
            If ($Enabled.IsPresent -eq $true) { $queryParameters.Filter = 'Enabled -eq $true' }
            If ([String]::IsNullOrEmpty($SearchBase) -eq $false) { $queryParameters.SearchBase = $SearchBase }
            # Return each computer as it arrives, or only the requested properties
            If ($allProperties -eq $true) {
                Get-ADComputer @queryParameters @connectionParameters
            } Else {
                Get-ADComputer @queryParameters @connectionParameters | Select-Object -Property $ComputerProperties
            }
        }
    }
}

# Get-OZOADUser function
Function Get-OZOADUser {
    <#
        .SYNOPSIS
        See description.
        .DESCRIPTION
        Returns AD users including specified properties. Called as Get-OZOADUsers, its name before v1.1.0, it behaves the same.
        .PARAMETER UserList
        One or more users to query. Accepts pipeline input. May be combined with UserFile. Returns all users when UserList and UserFile are omitted.
        .PARAMETER UserFile
        A file containing users to query (one per line). Blank lines and surrounding spaces are ignored. May be combined with UserList. Returns all users when UserList and UserFile are omitted.
        .PARAMETER UserProperties
        One or more properties to return. When omitted, returns all properties. Include SamAccountName to identify each user in the output.
        .PARAMETER Enabled
        Return only enabled users.
        .PARAMETER SearchBase
        The distinguished name of the container to search when returning all users. Ignored when UserList or UserFile is provided.
        .PARAMETER ContinueOnError
        Write a non-terminating error for each user that can't be found and continue with the rest. Without this switch, the first user that can't be found stops the function.
        .PARAMETER Server
        The domain or domain controller to query. When omitted, uses the current domain.
        .PARAMETER Credential
        The credential to query with. When omitted, uses the current user.
        .EXAMPLE
        Get-OZOADUser -UserList "msantos","gkaplan" -UserProperties "SamAccountName","DisplayName","EmailAddress" | Format-Table
        .EXAMPLE
        Get-OZOADUser -UserFile "C:\Temp\users.txt" -UserProperties "SamAccountName","DisplayName","EmailAddress" -ContinueOnError | Export-Csv -Path "C:\Temp\ozoADUsers.csv"
        .EXAMPLE
        Get-OZOADUser -Enabled -SearchBase "OU=People,DC=contoso,DC=com" -UserProperties "SamAccountName","LastLogonDate"
        .OUTPUTS
        Microsoft.ActiveDirectory.Management.ADUser when all properties are requested; otherwise PSCustomObject with the requested properties.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Get-OZOADUser.md
        .NOTES
        This function requires the ActiveDirectory module. Users are identified by SamAccountName, distinguished name, GUID or SID; UPN and display name are not accepted.
    #>
    # Parameters
    [CmdletBinding()] [Alias("Get-OZOADUsers")] [OutputType("Microsoft.ActiveDirectory.Management.ADUser",[PSCustomObject])] Param (
        [Parameter(Mandatory=$false,ValueFromPipeline=$true,HelpMessage="List of users")][AllowNull()][AllowEmptyCollection()][String[]]$UserList = @(),
        [Parameter(Mandatory=$false,HelpMessage="File containing users")][ValidateScript({ [String]::IsNullOrEmpty($_) -or (Test-Path -LiteralPath $_ -PathType Leaf) })][String]$UserFile = $null,
        [Parameter(Mandatory=$false,HelpMessage="List of properties to obtain for each user")][String[]]$UserProperties = "*",
        [Parameter(Mandatory=$false,HelpMessage="Return only enabled users")][Switch]$Enabled,
        [Parameter(Mandatory=$false,HelpMessage="Container to search when returning all users")][String]$SearchBase,
        [Parameter(Mandatory=$false,HelpMessage="Continue when a user can't be found")][Switch]$ContinueOnError,
        [Parameter(Mandatory=$false,HelpMessage="Domain or domain controller to query")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Credential to query with")][PSCredential]$Credential
    )
    Begin {
        # Create a list to hold the requested user names, from parameters, the pipeline and the file
        [System.Collections.Generic.List[String]] $requestedNames = @()
        # Build the connection parameters
        [Hashtable] $connectionParameters = (Get-OZOADConnectionParameter -Server $Server -Credential $Credential)
    }
    Process {
        # Add each user from UserList (or the pipeline) to the list
        ForEach ($user in $UserList) { $requestedNames.Add($user) }
    }
    End {
        # Determine if UserFile is provided
        If ([String]::IsNullOrEmpty($UserFile) -eq $false) {
            # UserFile is provided; add each line to the list
            ForEach ($line in @(Get-Content -LiteralPath $UserFile -ErrorAction Stop)) { $requestedNames.Add($line) }
        }
        # Determine if every property is requested
        [Boolean] $allProperties = ($UserProperties -contains "*")
        # Determine if any users were requested, or if input was piped in
        If ($requestedNames.Count -gt 0 -or $PSCmdlet.MyInvocation.ExpectingInput -eq $true) {
            # Users were requested; create a case-insensitive set to skip duplicates
            [System.Collections.Generic.HashSet[String]] $seenNames = [System.Collections.Generic.HashSet[String]]::new([System.StringComparer]::OrdinalIgnoreCase)
            # Iterate over the requested users
            ForEach ($requestedName in $requestedNames) {
                # Skip blank entries
                If ([String]::IsNullOrWhiteSpace($requestedName) -eq $true) { Continue }
                # Remove surrounding spaces, then skip the user if it was already queried
                [String] $user = $requestedName.Trim()
                If ($seenNames.Add($user) -eq $false) { Continue }
                # Get the user with the requested properties
                Try {
                    $adUser = (Get-ADUser -Identity $user -Properties $UserProperties @connectionParameters -ErrorAction Stop)
                } Catch {
                    # Determine if ContinueOnError is set
                    If ($ContinueOnError.IsPresent -eq $true) {
                        # ContinueOnError is set; report the error and move on to the next user
                        $PSCmdlet.WriteError($_)
                        Continue
                    } Else {
                        # ContinueOnError is not set; stop, as v1.0.0 did
                        $PSCmdlet.ThrowTerminatingError($_)
                    }
                }
                # Skip the user if only enabled users are requested and it isn't enabled
                If ($Enabled.IsPresent -eq $true -and $adUser.Enabled -ne $true) { Continue }
                # Return the user, or only the requested properties
                If ($allProperties -eq $true) { $adUser } Else { $adUser | Select-Object -Property $UserProperties }
            }
            # Determine if the input held no usable user names
            If ($seenNames.Count -eq 0) {
                # Nothing usable was found; warn rather than silently returning nothing
                Write-Warning -Message "No user names were found in UserList, UserFile or the pipeline."
            }
        } Else {
            # No users were requested; build a query for all users, letting the domain controller filter disabled ones
            [Hashtable] $queryParameters = @{ Filter = "*"; ResultSetSize = $null; Properties = $UserProperties }
            If ($Enabled.IsPresent -eq $true) { $queryParameters.Filter = 'Enabled -eq $true' }
            If ([String]::IsNullOrEmpty($SearchBase) -eq $false) { $queryParameters.SearchBase = $SearchBase }
            # Return each user as it arrives, or only the requested properties
            If ($allProperties -eq $true) {
                Get-ADUser @queryParameters @connectionParameters
            } Else {
                Get-ADUser @queryParameters @connectionParameters | Select-Object -Property $UserProperties
            }
        }
    }
}

# New-OZOADExtendedRightsMap function
Function New-OZOADExtendedRightsMap {
    <#
        .SYNOPSIS
        See description.
        .DESCRIPTION
        Returns an extended rights map (display name to rights GUID) for use in AD delegation access rules. Writes a warning listing any display names that appear more than once, because only the last of each is kept.
        .PARAMETER Server
        The domain or domain controller to query. When omitted, uses the current domain.
        .PARAMETER Credential
        The credential to query with. When omitted, uses the current user.
        .EXAMPLE
        [Hashtable]$erMap = (New-OZOADExtendedRightsMap)
        .EXAMPLE
        $erMap = New-OZOADExtendedRightsMap; $erMap["Reset Password"]
        .OUTPUTS
        Hashtable
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/New-OZOADExtendedRightsMap.md
        .NOTES
        This function requires the ActiveDirectory module. Use a value as the ObjectType GUID of an ActiveDirectoryAccessRule with the ExtendedRight right. Property sets and validated writes are included.
    #>
    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions","",Justification="Builds an in-memory hashtable only; nothing in AD is changed.")]
    [CmdletBinding()] [OutputType([Hashtable])] Param (
        [Parameter(Mandatory=$false,HelpMessage="Domain or domain controller to query")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Credential to query with")][PSCredential]$Credential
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
        # Skip rights with no display name, which can't be used as a key
        If ([String]::IsNullOrEmpty($controlAccessRight.displayName) -eq $true) { Continue }
        # Note the display name if it is already in the map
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
        See description.
        .DESCRIPTION
        Returns a schema GUID map (lDAPDisplayName to schemaIDGUID) for use in AD delegation access rules.
        .PARAMETER Server
        The domain or domain controller to query. When omitted, uses the current domain.
        .PARAMETER Credential
        The credential to query with. When omitted, uses the current user.
        .EXAMPLE
        [Hashtable]$guidMap = (New-OZOADGuidMap)
        .EXAMPLE
        $guidMap = New-OZOADGuidMap; $guidMap["user"]
        .OUTPUTS
        Hashtable
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/New-OZOADGuidMap.md
        .NOTES
        This function requires the ActiveDirectory module. Use a value as the ObjectType (an attribute or child class) or InheritedObjectType GUID of an ActiveDirectoryAccessRule.
    #>
    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseShouldProcessForStateChangingFunctions","",Justification="Builds an in-memory hashtable only; nothing in AD is changed.")]
    [CmdletBinding()] [OutputType([Hashtable])] Param (
        [Parameter(Mandatory=$false,HelpMessage="Domain or domain controller to query")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Credential to query with")][PSCredential]$Credential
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
        # Skip objects with no lDAPDisplayName, which can't be used as a key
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
        See description.
        .DESCRIPTION
        Enables Protection from Accidental Deletion for an OU and all child OUs, or disables it when Disable is specified. OUs already in the requested state are not changed. Supports WhatIf and Confirm.
        .PARAMETER OrganizationalUnitDN
        The distinguished name of the organizational unit (or domain root) to process. Accepts pipeline input: distinguished names, AD objects, or objects with a DistinguishedName property.
        .PARAMETER Disable
        Disable Protection from Accidental Deletion for the OU and all child OUs.
        .PARAMETER PassThru
        Return a result for each OU, with its DistinguishedName, ProtectedFromAccidentalDeletion and Status (Changed, AlreadySet or Failed).
        .PARAMETER Server
        The domain or domain controller to use. When omitted, uses the current domain.
        .PARAMETER Credential
        The credential to use. When omitted, uses the current user.
        .EXAMPLE
        Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com"
        .EXAMPLE
        Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -Disable -WhatIf
        .EXAMPLE
        Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -PassThru | Where-Object Status -eq "Failed"
        .OUTPUTS
        None by default; PSCustomObject for each OU when PassThru is specified.
        .LINK
        https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/Set-OZOADPad.md
        .NOTES
        This function requires the ActiveDirectory module and permission to change the permissions (ACL) of each OU, because the protection is stored as a deny-delete permission.
    #>
    # Parameters
    [CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact="Medium")] [OutputType([PSCustomObject])] Param (
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="The distinguished name of the organizational unit to process")][Alias("DistinguishedName")][String]$OrganizationalUnitDN,
        [Parameter(Mandatory=$false,HelpMessage="Disable Protection from Accidental Deletion")][Switch]$Disable,
        [Parameter(Mandatory=$false,HelpMessage="Return a result for each OU")][Switch]$PassThru,
        [Parameter(Mandatory=$false,HelpMessage="Domain or domain controller to use")][String]$Server,
        [Parameter(Mandatory=$false,HelpMessage="Credential to use")][PSCredential]$Credential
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
                # It is; nothing to change
                [String] $status = "AlreadySet"
            } ElseIf ($PSCmdlet.ShouldProcess($organizationalUnit.DistinguishedName, ("Set ProtectedFromAccidentalDeletion to " + $protect))) {
                # It isn't, and the change is confirmed; set the flag, reporting any failure and moving on to the next OU
                Try {
                    Set-ADOrganizationalUnit -Identity $organizationalUnit.DistinguishedName -ProtectedFromAccidentalDeletion $protect -Confirm:$false @connectionParameters -ErrorAction Stop
                    [String] $status = "Changed"
                } Catch {
                    $PSCmdlet.WriteError($_)
                    [String] $status = "Failed"
                }
            } Else {
                # The change was declined, or WhatIf is set; report nothing for this OU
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
