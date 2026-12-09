# OZOAD PowerShell Module Change Log

## Upgrading from version 1.0.0 or earlier
Version 1.1.0 and later are signed with a new code-signing certificate, `CN=Lievertz Andrew Hubert` (issued by Sectigo). Version 1.0.0 and earlier were signed with `CN=Andrew Lievertz` (issued by SSL.com); that certificate expired on 2025-11-16, but its signatures stay valid through their timestamps.

Versions signed with the new certificate can't be installed over older ones with `Install-Module` or `Update-Module`: the error says the Authenticode issuer of the new version doesn't match the installed one (for OZOLogger 1.2.0, that it "is not catalog signed"). This is PowerShellGet's guard against another publisher taking over a module. Follow [Verified upgrade](Documentation/Verified-Upgrade.md): it saves the module and its dependencies, checks every file's signature against the certificate thumbprints, and installs exactly the files it checked. If you already installed a new version another way, its steps 1 and 4 check what you installed.

## Versions
|Date|Version|Comment|
|----|-------|-------|
|2026-Dec-08|1.1.1|No change to the module's code. Added [Verified upgrade](Documentation/Verified-Upgrade.md), a checked way to upgrade across the code-signing certificate change, which replaces the change log's earlier upgrade steps, and pointed the README to it.|
|2026-Dec-08|1.1.0|Fixed `Get-OZOADComputers` and `Get-OZOADUsers` returning one array object instead of separate objects, and treating a multi-line file as a single name. Renamed them to `Get-OZOADComputer` and `Get-OZOADUser`; the old names remain as aliases. Added `-Server` and `-Credential` to all functions, `-ContinueOnError`, `-SearchBase` and pipeline input to the Get functions, and `-WhatIf`, `-Confirm` and `-PassThru` to `Set-OZOADPad`. Added warnings for missing or unreadable BitLocker recovery passwords and repeated extended-right names. Declared ActiveDirectory as a required module. Added a Pester test suite. Corrected help links and documentation, and brought the help and documentation pages in line with the Microsoft PowerShell reference. Clarified licence notices: GPL-2.0-only (unchanged in substance from earlier versions, which named GPL version 2), and added a copyright line and a copy of the licence in the module folder. Added a security policy.|
|2025-Mar-02|1.0.0|Initial release; added `Get-OZOADBitLockerRecovery`, `Get-OZOADComputers`, `Get-OZOADUsers`, `New-OZOADExtendedRightsMap`, `New-OZOADGuidMap`, `Set-OZOADPad`.|
