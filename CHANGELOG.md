# OZOAD PowerShell Module Change Log

## Upgrading from version 1.0.0 or earlier
The next release after version 1.0.0 will be signed with a new code-signing certificate, `CN=Lievertz Andrew Hubert` (issued by Sectigo). Version 1.0.0 and earlier were signed with `CN=Andrew Lievertz` (issued by SSL.com); that certificate expired on 2025-11-16, but its signatures stay valid through their timestamps. Because the publisher changed, `Install-Module` and `Update-Module` refuse to replace an installed version 1.0.0 or earlier: the error says the new version "is not catalog signed" and suggests `-SkipPublisherCheck`. This is PowerShellGet's guard against another publisher taking over a module, and it applies to the module's dependencies in the same way.

To upgrade, either uninstall the older versions first:

```powershell
Uninstall-Module -Name OZOAD -AllVersions
Install-Module -Name OZOAD
```

Or check the new version's signature first, and then install it with the publisher check skipped:

```powershell
Save-Module -Name OZOAD -Path "$env:TEMP\OZOAD-Check"
Get-ChildItem -Path "$env:TEMP\OZOAD-Check\OZOAD" -Filter '*.psm1' -Recurse | Get-AuthenticodeSignature | Format-List -Property Status, SignerCertificate
Install-Module -Name OZOAD -SkipPublisherCheck
```

Skip the check only when the `Status` is `Valid` and the signer is `CN=Lievertz Andrew Hubert`.

## Versions
|Date|Version|Comment|
|----|-------|-------|
|2026-Dec-07|1.1.0|Fixed `Get-OZOADComputers` and `Get-OZOADUsers` returning one array object instead of separate objects, and treating a multi-line file as a single name. Renamed them to `Get-OZOADComputer` and `Get-OZOADUser`; the old names remain as aliases. Added `-Server` and `-Credential` to all functions, `-ContinueOnError`, `-SearchBase` and pipeline input to the Get functions, and `-WhatIf`, `-Confirm` and `-PassThru` to `Set-OZOADPad`. Added warnings for missing or unreadable BitLocker recovery passwords and repeated extended-right names. Declared ActiveDirectory as a required module. Added a Pester test suite. Corrected help links and documentation, and brought the help and documentation pages in line with the Microsoft PowerShell reference. Clarified licence notices: GPL-2.0-only (unchanged in substance from earlier versions, which named GPL version 2), and added a copyright line and a copy of the licence in the module folder. Added a security policy.|
|2025-Mar-02|1.0.0|Initial release; added `Get-OZOADBitLockerRecovery`, `Get-OZOADComputers`, `Get-OZOADUsers`, `New-OZOADExtendedRightsMap`, `New-OZOADGuidMap`, `Set-OZOADPad`.|
