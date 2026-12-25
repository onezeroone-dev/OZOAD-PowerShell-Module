# Get-OZOADComputer

Module: [OZOAD](../README.md)

Gets Active Directory computers with the properties you specify.

## Syntax

### Default (Default)

```Syntax
Get-OZOADComputer
    [[-ComputerList] <String[]>]
    [[-ComputerFile] <String>]
    [[-ComputerProperties] <String[]>]
    [-Enabled]
    [[-SearchBase] <String>]
    [-ContinueOnError]
    [[-Server] <String>]
    [[-Credential] <PSCredential>]
    [<CommonParameters>]
```

## Description

The `Get-OZOADComputer` function gets Active Directory computers by name, from a list, a file or the pipeline, or gets all computers, and returns the properties you specify.

Before version 1.1.0, this function was named `Get-OZOADComputers`. That name still works as an alias and behaves the same.

## Examples

### Example 1: Get two computers and show chosen properties in a table

```powershell
Get-OZOADComputer -ComputerList "DESKTOP-OZO80202","DESKTOP-OZO80203" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" | Format-Table
```

This command gets two computers and shows their name, creation time and primary group in a table.

### Example 2: Export the computers listed in a file to a CSV file

```powershell
Get-OZOADComputer -ComputerFile "$HOME\computers.txt" -ComputerProperties "Name","createTimeStamp","PrimaryGroup" -ContinueOnError | Export-Csv -Path "$HOME\ozoADComputers.csv"
```

This command gets the computers listed in a file, skipping any that can't be found, and exports the requested properties to a CSV file.

### Example 3: Get every enabled computer in an OU

```powershell
Get-OZOADComputer -Enabled -SearchBase "OU=Workstations,DC=contoso,DC=com" -ComputerProperties "Name","OperatingSystem"
```

This command gets every enabled computer in the `Workstations` OU and returns its name and operating system.

## Parameters

### -ComputerFile

Specifies a file that lists the computers to get, one per line. Blank lines and surrounding spaces are ignored. This parameter can be combined with `ComputerList`. If you omit both `ComputerList` and `ComputerFile`, the function gets all computers.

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

### -ComputerList

Specifies one or more computers to get. This parameter accepts pipeline input and can be combined with `ComputerFile`. If you omit both `ComputerList` and `ComputerFile`, the function gets all computers.

#### Parameter properties

| | |
|---|---|
| Type: | String[] |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 0 |
| Mandatory: | False |
| Value from pipeline: | True |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -ComputerProperties

Specifies one or more properties to return for each computer. By default, the function returns all properties. Include `Name` to identify each computer in the output.

#### Parameter properties

| | |
|---|---|
| Type: | String[] |
| Default value: | * (all properties) |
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
| Position: | 5 |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -Enabled

Indicates that the function returns only enabled computers.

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

### -SearchBase

Specifies the distinguished name of the container to search when the function gets all computers. This parameter is ignored when you use `ComputerList` or `ComputerFile`.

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
| Position: | 3 |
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
| Position: | 4 |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.String

You can pipe computer names to this function.

## Outputs

### Microsoft.ActiveDirectory.Management.ADComputer

When all properties are requested, the function returns the computer objects.

### PSCustomObject

When you use the `ComputerProperties` parameter to request specific properties, the function returns objects with only those properties.

## Notes

- This function requires the ActiveDirectory module, part of the Remote Server Administration Tools (RSAT).
- Computers are identified by name, distinguished name, GUID or SID. Duplicate names (ignoring case) are queried once.
- With no properties named, the results can include LAPS passwords and other secrets. See [Handling the output](../README.md#handling-the-output) before you export them.

## Related Links

- [Get-OZOADUser](Get-OZOADUser.md)
- [Get-ADComputer](https://learn.microsoft.com/powershell/module/activedirectory/get-adcomputer)
