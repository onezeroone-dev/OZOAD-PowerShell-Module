# New-OZOADExtendedRightsMap
This function is part of the [OZOAD PowerShell Module](https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/README.md).

## Description
Returns an extended rights map (display name to rights GUID) for use in AD delegation access rules. Property sets and validated writes are included. Writes a warning listing any display names that appear more than once, because only the last of each is kept.

## Syntax
```
New-OZOADExtendedRightsMap
    [-Server     <String>]
    [-Credential <PSCredential>]
```
## Parameters
|Parameter|Description|
|---------|-----------|
|`Server`|The domain or domain controller to query. When omitted, uses the current domain.|
|`Credential`|The credential to query with. When omitted, uses the current user.|

## Examples
### Example 1
```powershell
[Hashtable]$erMap = (New-OZOADExtendedRightsMap)
```
### Example 2
Delegate the _Reset Password_ right on user objects in an OU to a group:
```powershell
$erMap   = New-OZOADExtendedRightsMap
$guidMap = New-OZOADGuidMap
$ou      = "OU=People,DC=contoso,DC=com"
$group   = Get-ADGroup -Identity "Helpdesk"
$acl     = Get-Acl -Path ("AD:\" + $ou)
$rule    = [System.DirectoryServices.ActiveDirectoryAccessRule]::new(
    [System.Security.Principal.SecurityIdentifier]$group.SID,
    [System.DirectoryServices.ActiveDirectoryRights]::ExtendedRight,
    [System.Security.AccessControl.AccessControlType]::Allow,
    $erMap["Reset Password"],
    [System.DirectoryServices.ActiveDirectorySecurityInheritance]::Descendents,
    $guidMap["user"]
)
$acl.AddAccessRule($rule)
Set-Acl -Path ("AD:\" + $ou) -AclObject $acl
```

## Outputs
`System.Collections.Hashtable`

## Notes
Requires the ActiveDirectory module (RSAT).
