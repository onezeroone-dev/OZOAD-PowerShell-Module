# STUB ACTIVEDIRECTORY MODULE
# Stands in for the real ActiveDirectory (RSAT) module, so OZOAD can be imported and its AD calls mocked by Pester.
# Each stub declares only the parameters OZOAD uses, and throws if a test forgets to mock it.
# OZOAD.Tests.ps1 always loads this module in place of the real one, even where RSAT is installed (DECISIONS.md D7).
# Any AD cmdlet OZOAD calls must be stubbed here; OZOAD.Tests.ps1 checks that, because an unstubbed one would load the
# real module instead of failing.

# Throw-OZOStubNotMocked function
Function Throw-OZOStubNotMocked {
    # Parameters
    Param ([String]$CommandName)
    # Fail loudly so a missing mock is obvious
    throw ("The " + $CommandName + " stub was called without a Pester mock.")
}

# Get-ADComputer stub
Function Get-ADComputer {
    # Parameters
    [CmdletBinding()] Param (
        [Object]$Identity, [String]$Filter, [String[]]$Properties, [Nullable[Int32]]$ResultSetSize,
        [String]$SearchBase, [String]$Server, [PSCredential]$Credential
    )
    Throw-OZOStubNotMocked -CommandName $MyInvocation.MyCommand.Name
}

# Get-ADUser stub
Function Get-ADUser {
    # Parameters
    [CmdletBinding()] Param (
        [Object]$Identity, [String]$Filter, [String[]]$Properties, [Nullable[Int32]]$ResultSetSize,
        [String]$SearchBase, [String]$Server, [PSCredential]$Credential
    )
    Throw-OZOStubNotMocked -CommandName $MyInvocation.MyCommand.Name
}

# Get-ADObject stub
Function Get-ADObject {
    # Parameters
    [CmdletBinding()] Param (
        [Object]$Identity, [String]$Filter, [String]$LDAPFilter, [String]$SearchBase, [String]$SearchScope,
        [String[]]$Properties, [String]$Server, [PSCredential]$Credential
    )
    Throw-OZOStubNotMocked -CommandName $MyInvocation.MyCommand.Name
}

# Get-ADRootDSE stub
Function Get-ADRootDSE {
    # Parameters
    [CmdletBinding()] Param ([String]$Server, [PSCredential]$Credential)
    Throw-OZOStubNotMocked -CommandName $MyInvocation.MyCommand.Name
}

# Get-ADOrganizationalUnit stub
Function Get-ADOrganizationalUnit {
    # Parameters
    [CmdletBinding()] Param (
        [Object]$Identity, [String]$Filter, [String]$SearchBase, [String]$SearchScope, [String[]]$Properties,
        [String]$Server, [PSCredential]$Credential
    )
    Throw-OZOStubNotMocked -CommandName $MyInvocation.MyCommand.Name
}

# Set-ADOrganizationalUnit stub
Function Set-ADOrganizationalUnit {
    # Parameters
    [CmdletBinding(SupportsShouldProcess=$true)] Param (
        [Object]$Identity, [Boolean]$ProtectedFromAccidentalDeletion, [String]$Server, [PSCredential]$Credential
    )
    Throw-OZOStubNotMocked -CommandName $MyInvocation.MyCommand.Name
}

# Export the stubs
Export-ModuleMember -Function Get-ADComputer,Get-ADUser,Get-ADObject,Get-ADRootDSE,Get-ADOrganizationalUnit,Set-ADOrganizationalUnit
