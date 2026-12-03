#
# Module manifest for module 'OZOAD'
#
@{
    # Script module or binary module file associated with this manifest
    RootModule = 'OZOAD.psm1'
    # Version number of this module
    ModuleVersion = '1.1.0'
    # PowerShell editions this module supports
    CompatiblePSEditions = @('Desktop','Core')
    # ID used to uniquely identify this module
    GUID = '0176caac-df76-4244-be77-e29d02a767ea'
    # Author of this module
    Author = 'Andy Lievertz <alievertz@onezeroone.dev>'
    # Company or vendor of this module
    CompanyName = 'One Zero One'
    # Copyright statement for this module
    Copyright = 'Copyright (c) One Zero One. This module is released under the terms of the GNU General Public License ("GPL") version 2.0.'
    # Description of the functionality provided by this module
    Description = 'One Zero One Active Directory functions'
    # Minimum version of PowerShell required by this module
    PowerShellVersion = '5.1'
    # Modules that must be available before this module is imported
    RequiredModules = @('ActiveDirectory')
    # Functions to export from this module
    FunctionsToExport = @('Get-OZOADBitLockerRecovery','Get-OZOADComputer','Get-OZOADUser','New-OZOADExtendedRightsMap','New-OZOADGuidMap','Set-OZOADPad')
    # Cmdlets to export from this module
    CmdletsToExport = @()
    # Variables to export from this module
    VariablesToExport = @()
    # Aliases to export from this module; these keep the pre-v1.1.0 function names working
    AliasesToExport = @('Get-OZOADComputers','Get-OZOADUsers')
    # Private data passed to the module specified in RootModule
    PrivateData = @{
        PSData = @{
            # Tags applied to this module for discoverability in online galleries
            Tags = @('ActiveDirectory','AD','BitLocker','Delegation','OneZeroOne')
            # URL to the license for this module
            LicenseUri = 'https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/LICENSE'
            # URL to the main website for this project
            ProjectUri = 'https://github.com/onezeroone-dev/OZOAD-PowerShell-Module'
            # Release notes for this module
            ReleaseNotes = 'https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/CHANGELOG.md'
            # External dependent modules of this module; the Gallery does not install these
            ExternalModuleDependencies = @('ActiveDirectory')
        }
    }
}
