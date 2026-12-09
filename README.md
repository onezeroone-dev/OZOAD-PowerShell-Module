# OZOAD PowerShell Module

OZOAD is a PowerShell module of helper functions for Active Directory (AD). Its functions get computers, users and BitLocker recovery information in bulk, set Protection from Accidental Deletion on organizational units (OUs), and build the GUID maps you need to write AD delegation access rules. It's aimed at Windows administrators who manage an AD domain with PowerShell.

## Prerequisites

- Windows PowerShell 5.1 or PowerShell 7. The unit tests are run in both.
- The ActiveDirectory module, which is part of the Remote Server Administration Tools (RSAT). The module declares it as a required module, so `Import-Module OZOAD` fails when it isn't installed.
- For each function, the AD permissions its page lists under Notes. For example, reading BitLocker recovery passwords needs permission to read the confidential `msFVE-RecoveryPassword` attribute.

## Installation

The module is published to the [PowerShell Gallery](https://learn.microsoft.com/powershell/gallery/overview). Make sure your system is set up to use the PowerShell Gallery, then, in an elevated (Administrator) PowerShell session, run:

```powershell
Install-Module -Name OZOAD
```

To install it for your account only, without elevation, add `-Scope CurrentUser`.

Upgrading from version 1.0.0 or earlier, which was signed with an older code-signing certificate, needs an extra step: follow [Verified upgrade across the code-signing certificate change](Documentation/Verified-Upgrade.md). The [upgrading notes in the change log](CHANGELOG.md#upgrading-from-version-100-or-earlier) explain why.

## Getting started

Import the module to make its functions available in your script or console:

```powershell
Import-Module -Name OZOAD
```

Then, for example, get the name and operating system of every enabled computer in an OU:

```powershell
Get-OZOADComputer -Enabled -SearchBase "OU=Workstations,DC=contoso,DC=com" -ComputerProperties "Name","OperatingSystem"
```

Every function accepts `-Server` and `-Credential`, to work with another domain or domain controller, or as another account. Use `Get-Help <function name> -Full` for the full help in the console.

## Functions

| Function | Description |
|----------|-------------|
| [Get-OZOADBitLockerRecovery](Documentation/Get-OZOADBitLockerRecovery.md) | Gets BitLocker recovery information for an Active Directory computer. |
| [Get-OZOADComputer](Documentation/Get-OZOADComputer.md) | Gets Active Directory computers with the properties you specify. |
| [Get-OZOADUser](Documentation/Get-OZOADUser.md) | Gets Active Directory users with the properties you specify. |
| [New-OZOADExtendedRightsMap](Documentation/New-OZOADExtendedRightsMap.md) | Creates a map of extended right names to their rights GUIDs. |
| [New-OZOADGuidMap](Documentation/New-OZOADGuidMap.md) | Creates a map of schema class and attribute names to their schema GUIDs. |
| [Set-OZOADPad](Documentation/Set-OZOADPad.md) | Sets Protection from Accidental Deletion on an organizational unit and its child OUs. |

Before version 1.1.0, `Get-OZOADComputer` and `Get-OZOADUser` were named `Get-OZOADComputers` and `Get-OZOADUsers`. The old names still work as aliases.

## Testing

The unit tests run without an AD domain; every ActiveDirectory cmdlet is mocked. With Pester 5.5 or later installed, run the test runner from the repository root in a PowerShell console window that isn't elevated, in both PowerShell 7 and Windows PowerShell 5.1:

```powershell
pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1
```

The runner exits with 0 when every test passed and otherwise with the number of failures (at least 1). It writes a warning for each skipped test, and refuses to run in an elevated session.

The runner doesn't run the integration tests. They run against a real test domain, such as the [OZO AD Lab](https://onezeroone.dev/active-directory-lab-part-i-introduction/). They create and then remove an OU tree, a user, a group and two stand-in BitLocker recovery objects, so never run them against a production domain. Run them as a Domain Admin on a domain-joined computer with RSAT:

```powershell
$container = New-PesterContainer -Path .\Tests\OZOAD.Integration.Tests.ps1 -Data @{ Server = "dc.contoso.com" }
Invoke-Pester -Container $container -Output Detailed
```

In Windows PowerShell 5.1, run the tests in a console window, not in a background job or a remote session. The call depth limit is lower there, and Pester's mocks fail with "call depth overflow" (or, in Pester 6, "No modules named 'OZOAD' are currently loaded").

## Change log

The [OZOAD change log](CHANGELOG.md) lists the changes in each version.

## Security

To report a security problem, follow the [OZOAD security policy](SECURITY.md).

## License
Copyright (C) 2025-2026 Andy Lievertz.

This module is free software, released under the [GNU General Public License, version 2 only (GPL-2.0-only)](LICENSE). It comes with no warranty, to the extent permitted by law; see sections 11 and 12 of the licence.

## Trademarks
Microsoft, Windows, PowerShell, Active Directory and BitLocker are trademarks of the Microsoft group of companies. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by any of these organisations; their names are used only to identify the software that the module works with or was built with.

## Acknowledgements
The maintainer wrote version 1.0.0 of this module. Version 1.1.0 was developed with Claude (Anthropic) through Claude Code, working as a consultant alongside the agents Pshelly (PowerShell review, fixes and test suites), Commela (comments and documentation), Lawra (licensing review) and Contesta (test audit). The consultant and all four agents are Claude, run with different instructions. The maintainer directed and reviewed all of this work and remains responsible for it.
