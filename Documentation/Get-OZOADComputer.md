# Get-OZOADComputer
This function is part of the [OZOAD PowerShell Module](https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/README.md).

## Description
Returns AD computers including specified properties.

Before v1.1.0 this function was named `Get-OZOADComputers`. That name still works as an alias and behaves the same.

## Syntax
```
Get-OZOADComputer
    [-ComputerList       <String[]>]
    [-ComputerFile       <String>]
    [-ComputerProperties <String[]>]
    [-Enabled]
    [-SearchBase         <String>]
    [-ContinueOnError]
    [-Server             <String>]
    [-Credential         <PSCredential>]
```
## Parameters
|Parameter|Description|
|---------|-----------|
|`ComputerList`|One or more computers to query. Accepts pipeline input. May be combined with ComputerFile. Returns all computers when ComputerList and ComputerFile are omitted.|
|`ComputerFile`|A file containing computers to query (one per line). Blank lines and surrounding spaces are ignored. May be combined with ComputerList. Returns all computers when ComputerList and ComputerFile are omitted.|
|`ComputerProperties`|One or more properties to return. When omitted, returns all properties. Include `Name` to identify each computer in the output.|
|`Enabled`|Return only enabled computers.|
|`SearchBase`|The distinguished name of the container to search when returning all computers. Ignored when ComputerList or ComputerFile is provided.|
|`ContinueOnError`|Write a non-terminating error for each computer that can't be found and continue with the rest. Without this switch, the first computer that can't be found stops the function.|
|`Server`|The domain or domain controller to query. When omitted, uses the current domain.|
|`Credential`|The credential to query with. When omitted, uses the current user.|

Computers are identified by name, distinguished name, GUID or SID. Duplicate names (ignoring case) are queried once.

## Examples
### Example 1
```powershell
Get-OZOADComputer -ComputerList "DESKTOP-OZO80202","DESKTOP-OZO80203" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" | Format-Table
```
### Example 2
```powershell
Get-OZOADComputer -ComputerFile "C:\Temp\computers.txt" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" -ContinueOnError | Export-Csv -Path "C:\Temp\ozoADComputers.csv"
```
### Example 3
```powershell
Get-OZOADComputer -Enabled -SearchBase "OU=Workstations,DC=contoso,DC=com" -ComputerProperties "Name","OperatingSystem"
```

## Outputs
`Microsoft.ActiveDirectory.Management.ADComputer` when all properties are requested; otherwise `PSCustomObject` with the requested properties.

## Notes
Requires the ActiveDirectory module (RSAT).
