# OZOAD PowerShell Module Change Log

|Date|Version|Comment|
|----|-------|-------|
|2026-Dec-07|1.1.0|Fixed `Get-OZOADComputers` and `Get-OZOADUsers` returning one array object instead of separate objects, and treating a multi-line file as a single name. Renamed them to `Get-OZOADComputer` and `Get-OZOADUser`; the old names remain as aliases. Added `-Server` and `-Credential` to all functions, `-ContinueOnError`, `-SearchBase` and pipeline input to the Get functions, and `-WhatIf`, `-Confirm` and `-PassThru` to `Set-OZOADPad`. Added warnings for missing or unreadable BitLocker recovery passwords and repeated extended-right names. Declared ActiveDirectory as a required module. Added a Pester test suite. Corrected help links and documentation, and brought the help and documentation pages in line with the Microsoft PowerShell reference. Clarified licence notices: GPL-2.0-only (unchanged in substance from earlier versions, which named GPL version 2), and added a copyright line. Added a security policy.|
|2025-Mar-02|1.0.0|Initial release; added `Get-OZOADBitLockerRecovery`, `Get-OZOADComputers`, `Get-OZOADUsers`, `New-OZOADExtendedRightsMap`, `New-OZOADGuidMap`, `Set-OZOADPad`.|
