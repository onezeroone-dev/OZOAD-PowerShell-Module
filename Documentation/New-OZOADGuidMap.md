# New-OZOADGuidMap
This function is part of the [OZOAD PowerShell Module](https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/README.md).

## Description
Returns a schema GUID map (lDAPDisplayName to schemaIDGUID) for use in AD delegation access rules.

## Syntax
```
New-OZOADGuidMap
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
[Hashtable]$guidMap = (New-OZOADGuidMap)
```
### Example 2
Use a value as the `ObjectType` (an attribute or child class) or `InheritedObjectType` of an access rule. For a complete delegation example, see [New-OZOADExtendedRightsMap](New-OZOADExtendedRightsMap.md).
```powershell
$guidMap = New-OZOADGuidMap
$guidMap["user"]          # the user class
$guidMap["telephoneNumber"] # the telephoneNumber attribute
```

## Outputs
`System.Collections.Hashtable`

## Notes
Requires the ActiveDirectory module (RSAT).
