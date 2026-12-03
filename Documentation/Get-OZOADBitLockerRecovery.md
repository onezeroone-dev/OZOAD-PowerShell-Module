# Get-OZOADBitLockerRecovery
This function is part of the [OZOAD PowerShell Module](https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/README.md).

## Description
Returns BitLocker recovery information for an AD computer object, newest first. Accepts several computers from the pipeline. Writes a warning when a computer has no recovery information, or when a recovery password can't be read.

## Syntax
```
Get-OZOADBitLockerRecovery
    -ComputerName <String>
    [-ContinueOnError]
    [-Server      <String>]
    [-Credential  <PSCredential>]
```
## Parameters
|Parameter|Description|
|---------|-----------|
|`ComputerName`|The AD computer to query for BitLocker recovery information. Accepts pipeline input: names, AD computer objects, or objects with a `Name` property.|
|`ContinueOnError`|Write a non-terminating error for each computer that can't be found and continue with the rest. Without this switch, the first computer that can't be found stops the function.|
|`Server`|The domain or domain controller to query. When omitted, uses the current domain.|
|`Credential`|The credential to query with. When omitted, uses the current user.|

## Examples
### Example 1
```powershell
Get-OZOADBitLockerRecovery -ComputerName "DESKTOP-OZO80202"
```
### Example 2
```powershell
"DESKTOP-OZO80202","DESKTOP-OZO80203" | Get-OZOADBitLockerRecovery -ContinueOnError
```

## Outputs
`PSCustomObject` with `Created`, `PasswordID`, `Password` and `ComputerName`. `PasswordID` matches the ID shown on the BitLocker recovery screen.

## Notes
Requires the ActiveDirectory module (RSAT) and permission to read the confidential `msFVE-RecoveryPassword` attribute. Without that permission, `Password` is empty and a warning is written.
