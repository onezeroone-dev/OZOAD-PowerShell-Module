# Get-OZOADUser

Module: [OZOAD](../README.md)

Gets Active Directory users with the properties you specify.

## Syntax

### Default (Default)

```Syntax
Get-OZOADUser
    [[-UserList] <String[]>]
    [[-UserFile] <String>]
    [[-UserProperties] <String[]>]
    [-Enabled]
    [[-SearchBase] <String>]
    [-ContinueOnError]
    [[-Server] <String>]
    [[-Credential] <PSCredential>]
    [<CommonParameters>]
```

## Description

The `Get-OZOADUser` function gets Active Directory users by name, from a list, a file or the pipeline, or gets all users, and returns the properties you specify.

Before version 1.1.0, this function was named `Get-OZOADUsers`. That name still works as an alias and behaves the same.

## Examples

### Example 1: Get two users and show chosen properties in a table

```powershell
Get-OZOADUser -UserList "msantos","gkaplan" -UserProperties "SamAccountName","DisplayName","EmailAddress" | Format-Table
```

This command gets two users and shows their account name, display name and email address in a table.

### Example 2: Export the users listed in a file to a CSV file

```powershell
Get-OZOADUser -UserFile "$HOME\users.txt" -UserProperties "SamAccountName","DisplayName","EmailAddress" -ContinueOnError | Export-Csv -Path "$HOME\ozoADUsers.csv"
```

This command gets the users listed in a file, skipping any that can't be found, and exports the requested properties to a CSV file.

### Example 3: Get every enabled user in an OU

```powershell
Get-OZOADUser -Enabled -SearchBase "OU=People,DC=contoso,DC=com" -UserProperties "SamAccountName","LastLogonDate"
```

This command gets every enabled user in the `People` OU and returns the account name and last logon date.

## Parameters

### -ContinueOnError

Indicates that the function writes a non-terminating error for each user that can't be found and continues with the rest. By default, the first user that can't be found stops the function.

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

Indicates that the function returns only enabled users.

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

Specifies the distinguished name of the container to search when the function gets all users. This parameter is ignored when you use `UserList` or `UserFile`.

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

### -UserFile

Specifies a file that lists the users to get, one per line. Blank lines and surrounding spaces are ignored. This parameter can be combined with `UserList`. If you omit both `UserList` and `UserFile`, the function gets all users.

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

### -UserList

Specifies one or more users to get. This parameter accepts pipeline input and can be combined with `UserFile`. If you omit both `UserList` and `UserFile`, the function gets all users.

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

### -UserProperties

Specifies one or more properties to return for each user. By default, the function returns all properties. Include `SamAccountName` to identify each user in the output.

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

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.String

You can pipe user names to this function.

## Outputs

### Microsoft.ActiveDirectory.Management.ADUser

When all properties are requested, the function returns the user objects.

### PSCustomObject

When you use the `UserProperties` parameter to request specific properties, the function returns objects with only those properties.

## Notes

- This function requires the ActiveDirectory module, part of the Remote Server Administration Tools (RSAT).
- Users are identified by SamAccountName, distinguished name, GUID or SID; UPN (user principal name) and display name aren't accepted. Duplicate names (ignoring case) are queried once.
- With no properties named, the results can include people's personal data, such as phone numbers and addresses. See [Handling the output](../README.md#handling-the-output) before you export them.

## Related Links

- [Get-OZOADComputer](Get-OZOADComputer.md)
- [Get-ADUser](https://learn.microsoft.com/powershell/module/activedirectory/get-aduser)
