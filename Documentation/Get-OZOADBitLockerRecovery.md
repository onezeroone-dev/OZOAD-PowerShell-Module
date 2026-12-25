# Get-OZOADBitLockerRecovery

Module: [OZOAD](../README.md)

Gets BitLocker recovery information for an Active Directory computer.

## Syntax

### Default (Default)

```Syntax
Get-OZOADBitLockerRecovery
    [-ComputerName] <String>
    [-ContinueOnError]
    [[-Server] <String>]
    [[-Credential] <PSCredential>]
    [<CommonParameters>]
```

## Description

The `Get-OZOADBitLockerRecovery` function gets the BitLocker recovery information stored in Active Directory for a computer, newest first. You can pipe several computers to it. The function writes a warning when a computer has no recovery information, or when a recovery password can't be read.

Each result's `PasswordID` matches the password ID shown on the BitLocker recovery screen, so you can find the right password for the computer in front of you.

## Examples

### Example 1: Get the recovery information for one computer

```powershell
Get-OZOADBitLockerRecovery -ComputerName "DESKTOP-OZO80202"
```

This command gets the BitLocker recovery information for the computer `DESKTOP-OZO80202`.

### Example 2: Get the recovery information for several computers

```powershell
"DESKTOP-OZO80202","DESKTOP-OZO80203" | Get-OZOADBitLockerRecovery -ContinueOnError
```

This command gets the BitLocker recovery information for two computers from the pipeline. The `ContinueOnError` parameter writes an error for any computer that can't be found, instead of stopping.

## Parameters

### -ComputerName

Specifies the Active Directory computer to get BitLocker recovery information for. This parameter accepts pipeline input: names, Active Directory computer objects, or objects with a `Name` property.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | Name |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 0 |
| Mandatory: | True |
| Value from pipeline: | True |
| Value from pipeline by property name: | True |
| Value from remaining arguments: | False |

### -ContinueOnError

Indicates that the function writes a non-terminating error for each computer that can't be found and continues with the rest. By default, the first computer that can't be found stops the function.

#### Parameter properties

| | |
|---|---|
| Type: | SwitchParameter |
| Default value: | False |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | Named |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -Credential

Specifies the credential to query with. If you omit this parameter, the function uses the current user's credentials.

#### Parameter properties

| | |
|---|---|
| Type: | PSCredential |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 2 |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -Server

Specifies the domain or domain controller to query. If you omit this parameter, the function uses the current domain.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 1 |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.String

You can pipe computer names, Active Directory computer objects, or objects with a `Name` property to this function.

## Outputs

### PSCustomObject

The function returns an object for each recovery password, with these properties: `Created` (when the recovery information was stored), `PasswordID`, `Password` and `ComputerName`.

## Notes

- This function requires the ActiveDirectory module, part of the Remote Server Administration Tools (RSAT).
- Reading recovery passwords needs permission to read the confidential `msFVE-RecoveryPassword` attribute. Without it, `Password` is empty and the function writes a warning. Ordinary domain users can't see recovery information at all, so they get the no-information warning instead.
- Recovery passwords are secrets. [Handling the output](../README.md#handling-the-output) explains where they can end up, and how to grant only the right to read them.

## Related Links

- [Get-OZOADComputer](Get-OZOADComputer.md)
- [Get-ADComputer](https://learn.microsoft.com/powershell/module/activedirectory/get-adcomputer)
- [Get-ADObject](https://learn.microsoft.com/powershell/module/activedirectory/get-adobject)
