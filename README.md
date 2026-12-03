# OZOAD PowerShell Module

## Installation
This module is published to [PowerShell Gallery](https://learn.microsoft.com/en-us/powershell/scripting/gallery/overview?view=powershell-5.1). Ensure your system is configured for this repository then execute the following in an _Administrator_ PowerShell:

```powershell
Install-Module OZOAD
```

## Requirements
The ActiveDirectory module (part of RSAT) must be installed. The module supports Windows PowerShell 5.1 and PowerShell 7.

## Usage
Import this module in your script or console to make the functions available for use:

```powershell
Import-Module OZOAD
```

## Functions
- [Get-OZOADBitLockerRecovery](Documentation/Get-OZOADBitLockerRecovery.md)
- [Get-OZOADComputer](Documentation/Get-OZOADComputer.md) (alias `Get-OZOADComputers`)
- [Get-OZOADUser](Documentation/Get-OZOADUser.md) (alias `Get-OZOADUsers`)
- [New-OZOADExtendedRightsMap](Documentation/New-OZOADExtendedRightsMap.md)
- [New-OZOADGuidMap](Documentation/New-OZOADGuidMap.md)
- [Set-OZOADPad](Documentation/Set-OZOADPad.md)

## Testing
The unit tests run without an AD domain; every ActiveDirectory cmdlet is mocked. With Pester 5 or later installed, run this from the repo root in a normal PowerShell console:

```powershell
Invoke-Pester -Path .\Tests
```

The integration tests run against a real test domain, such as the [OZO AD Lab](https://onezeroone.dev/active-directory-lab-part-i-introduction/). They create and then remove an OU tree, a user, a group and two stand-in BitLocker recovery objects, so **never run them against a production domain**. Run them as a Domain Admin on a domain-joined machine with RSAT:

```powershell
$container = New-PesterContainer -Path .\Tests\OZOAD.Integration.Tests.ps1 -Data @{ Server = "dc.contoso.com" }
Invoke-Pester -Container $container -Output Detailed
```

In Windows PowerShell 5.1, run the tests in a console window, not in a background job or a remote session: the lower call depth limit there makes Pester's mocks fail with "call depth overflow" (or, in Pester 6, "No modules named 'OZOAD' are currently loaded").
