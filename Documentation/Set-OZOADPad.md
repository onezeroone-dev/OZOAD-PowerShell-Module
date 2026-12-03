# Set-OZOADPad
This function is part of the [OZOAD PowerShell Module](https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/README.md).

## Description
Enables _Protection from Accidental Deletion_ for an OU and all child OUs, or disables it when `Disable` is specified. OUs already in the requested state are not changed. Supports `-WhatIf` and `-Confirm`.

## Syntax
```
Set-OZOADPad
    -OrganizationalUnitDN <String>
    [-Disable]
    [-PassThru]
    [-Server              <String>]
    [-Credential          <PSCredential>]
    [-WhatIf]
    [-Confirm]
```
## Parameters
|Parameter|Description|
|---------|-----------|
|`OrganizationalUnitDN`|The distinguished name of the organizational unit (or domain root) to process. Accepts pipeline input: distinguished names, AD objects, or objects with a `DistinguishedName` property.|
|`Disable`|Disable Protection from Accidental Deletion for the OU and all child OUs.|
|`PassThru`|Return a result for each OU, with its `DistinguishedName`, `ProtectedFromAccidentalDeletion` and `Status` (`Changed`, `AlreadySet` or `Failed`).|
|`Server`|The domain or domain controller to use. When omitted, uses the current domain.|
|`Credential`|The credential to use. When omitted, uses the current user.|
|`WhatIf`|Show which OUs would change without changing them.|
|`Confirm`|Ask before changing each OU.|

If an OU can't be changed (for example, because of missing permissions), a non-terminating error is written and the remaining OUs are still processed.

## Examples
### Example 1
```powershell
Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com"
```
### Example 2
```powershell
Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -Disable -WhatIf
```
### Example 3
```powershell
Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -PassThru | Where-Object Status -eq "Failed"
```

## Outputs
None by default. `PSCustomObject` for each OU when `PassThru` is specified.

## Notes
Requires the ActiveDirectory module (RSAT) and permission to change each OU's permissions (ACL), because the protection is stored as a deny-delete permission.
