# Get-OZOADUser
This function is part of the [OZOAD PowerShell Module](https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/README.md).

## Description
Returns AD users including specified properties.

Before v1.1.0 this function was named `Get-OZOADUsers`. That name still works as an alias and behaves the same.

## Syntax
```
Get-OZOADUser
    [-UserList       <String[]>]
    [-UserFile       <String>]
    [-UserProperties <String[]>]
    [-Enabled]
    [-SearchBase     <String>]
    [-ContinueOnError]
    [-Server         <String>]
    [-Credential     <PSCredential>]
```
## Parameters
|Parameter|Description|
|---------|-----------|
|`UserList`|One or more users to query. Accepts pipeline input. May be combined with UserFile. Returns all users when UserList and UserFile are omitted.|
|`UserFile`|A file containing users to query (one per line). Blank lines and surrounding spaces are ignored. May be combined with UserList. Returns all users when UserList and UserFile are omitted.|
|`UserProperties`|One or more properties to return. When omitted, returns all properties. Include `SamAccountName` to identify each user in the output.|
|`Enabled`|Return only enabled users.|
|`SearchBase`|The distinguished name of the container to search when returning all users. Ignored when UserList or UserFile is provided.|
|`ContinueOnError`|Write a non-terminating error for each user that can't be found and continue with the rest. Without this switch, the first user that can't be found stops the function.|
|`Server`|The domain or domain controller to query. When omitted, uses the current domain.|
|`Credential`|The credential to query with. When omitted, uses the current user.|

Users are identified by SamAccountName, distinguished name, GUID or SID. UPN and display name are not accepted. Duplicate names (ignoring case) are queried once.

## Examples
### Example 1
```powershell
Get-OZOADUser -UserList "msantos","gkaplan" -UserProperties "SamAccountName","DisplayName","EmailAddress" | Format-Table
```
### Example 2
```powershell
Get-OZOADUser -UserFile "C:\Temp\users.txt" -UserProperties "SamAccountName","DisplayName","EmailAddress" -ContinueOnError | Export-Csv -Path "C:\Temp\ozoADUsers.csv"
```
### Example 3
```powershell
Get-OZOADUser -Enabled -SearchBase "OU=People,DC=contoso,DC=com" -UserProperties "SamAccountName","LastLogonDate"
```

## Outputs
`Microsoft.ActiveDirectory.Management.ADUser` when all properties are requested; otherwise `PSCustomObject` with the requested properties.

## Notes
Requires the ActiveDirectory module (RSAT).
