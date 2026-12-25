# OZOAD PowerShell Module

OZOAD is a PowerShell module of helper functions for Active Directory (AD). Its functions get computers, users and BitLocker recovery information in bulk, set Protection from Accidental Deletion on organizational units (OUs), and build the GUID maps you need to write AD delegation access rules. It's aimed at Windows administrators who manage an AD domain with PowerShell.

## Prerequisites

- Windows PowerShell 5.1 or PowerShell 7. The unit tests are run in both.
- The ActiveDirectory module, which is part of the Remote Server Administration Tools (RSAT). The module declares it as a required module, so `Import-Module OZOAD` fails when it isn't installed.
- For each function, the AD permissions its page lists under Notes. For example, reading BitLocker recovery passwords needs permission to read the confidential `msFVE-RecoveryPassword` attribute; [Least privilege](#least-privilege) explains how to grant only that.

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

## Handling the output

`Get-OZOADBitLockerRecovery` returns BitLocker recovery passwords in plain text. A recovery password is a secret: anyone who has it and the drive it belongs to can unlock that drive. `Get-OZOADComputer` and `Get-OZOADUser` can return secrets and personal data too. The module itself doesn't log or save what it returns, but once the results reach your console, where they end up depends on the computer you run it on and on what you do with them.

### Where the output can end up

- **Transcripts.** PowerShell transcription, whether you start it with `Start-Transcript` or Group Policy turns it on, records what the console shows, recovery passwords included.
- **Event logs.** When module logging is on for a module (the policy names modules, or `*` for all), PowerShell records the objects you pipe to that module's commands in its event logs, recovery passwords included. `Format-Table` and `Export-Csv`, for example, are in `Microsoft.PowerShell.Utility`. By default, any user who signs in to that computer, including over Remote Desktop, can read those logs, and many organizations collect them on a central log server. Script block logging records the commands you run, so a recovery password you type or paste into a command is logged as well. [About logging on Windows](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_logging_windows) describes both kinds of logging.
- **Files you export,** and any backups or copies of them.
- **The clipboard, chat, email and tickets,** when you pass a password on to someone.

### Reading recovery passwords

- Run `Get-OZOADBitLockerRecovery` on a computer that only you use, such as your own administrative workstation, rather than a shared jump host or Remote Desktop server.
- Before you read recovery passwords there, find out whether transcription or module logging is turned on. Whoever manages your Group Policy can tell you, or you can look for policy settings under `HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell` (Windows PowerShell) and `HKLM:\SOFTWARE\Policies\Microsoft\PowerShellCore` (PowerShell 7), and the same paths under `HKCU:`. A PowerShell 7 setting with `UseWindowsPowerShellPolicySetting` set to 1 follows the Windows PowerShell one. Transcription can also be started from a PowerShell profile, which these keys don't show.
- The function returns every recovery password stored for the computer: one for each drive, and older ones too. To show only the one you need, filter on the password ID shown on the recovery screen, for example `Get-OZOADBitLockerRecovery -ComputerName "DESKTOP-OZO80202" | Where-Object PasswordID -like "1A2B3C4D*"`. That keeps the others off your screen, and so out of a transcript of what's displayed, but module logging that covers `Where-Object` still records every result piped to it. Don't export recovery passwords in bulk, and never save them in a shared folder.
- Once a recovery password has been given to someone, or may have been seen, treat it as used: replace it with a new recovery password on that drive, back the new one up to AD, check that it's there, and only then remove the old one. Deleting the copies (a transcript or an export) helps, but only replacing the password makes the old one useless. If your organization treats exposed recovery passwords as a security incident, report it as its rules require.

### Bulk queries and exports

- If you don't name any properties, `Get-OZOADComputer` and `Get-OZOADUser` return every attribute you have permission to read. Depending on your rights, that can include Local Administrator Password Solution (LAPS) passwords and people's personal data, such as phone numbers, addresses and employee IDs. Name the properties you need with `-ComputerProperties` or `-UserProperties`, especially before you use `Export-Csv`.
- Keep input lists and exports in a folder that other users of the computer can't read, such as your user profile folder (`$HOME`), as the examples do. A folder at the root of a drive, such as `C:\Temp`, usually lets every user of the computer read the files in it, and change them. If your Documents or Desktop folder is synced to cloud storage, files you save there are copied there too.
- An export of people's details is personal data under many privacy laws, so your organization's rules for personal data apply to it, including what to do if an export is lost or seen by someone who shouldn't have it. Delete exports when you no longer need them.

### Least privilege

Reading recovery passwords needs permission to read the confidential `msFVE-RecoveryPassword` attribute. Rather than running `Get-OZOADBitLockerRecovery` as a Domain Admin, grant a help desk group only the rights it needs: read access to the `msFVE-RecoveryInformation` objects in the OUs that hold your computers, and Control Access on their `msFVE-RecoveryPassword` attribute. The Delegation of Control Wizard and the access control list (ACL) editor can't grant Control Access on that one attribute (their only option that works is Full control), but [the dsacls command](https://learn.microsoft.com/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/cc771151(v=ws.11)) can. Run it on a computer with RSAT, as an account that can change the OU's permissions:

```powershell
dsacls "<OU DN>" /I:S /G "<DOMAIN>\<group>:GR;;msFVE-RecoveryInformation" "<DOMAIN>\<group>:CA;msFVE-RecoveryPassword;msFVE-RecoveryInformation"
```

You can also audit reads of the attribute: add an auditing entry to the OU (Success, Read `msFVE-RecoveryPassword`, applying to descendant `msFVE-RecoveryInformation` objects) and make sure your domain controllers audit Directory Service Access successes. Each read is then recorded as event 4662 in the Security log of the domain controller that served it, so collect the log from every domain controller.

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

The unit test runner doesn't run the integration tests. They run against a real test domain, such as the [OZO AD Lab](https://onezeroone.dev/active-directory-lab-part-i-introduction/). They create and then remove an OU tree, a user, a group and two stand-in BitLocker recovery objects, so never run them against a production domain. Run the integration runner as a Domain Admin of the lab domain, on a domain-joined computer with RSAT, naming a domain controller:

```powershell
pwsh -NoProfile -File .\Tests\Invoke-IntegrationTests.ps1 -Server dc.contoso.com
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-IntegrationTests.ps1 -Server dc.contoso.com
```

The integration runner stops if the ActiveDirectory module isn't installed, and a skipped test fails the run: it exits with 0 only when every test ran and passed.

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
The maintainer wrote version 1.0.0 of this module. Version 1.1.0 and later were developed with Claude (Anthropic) through Claude Code. The maintainer directed and reviewed that work and remains responsible for the whole module.
