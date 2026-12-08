# Set-OZOADPad

Module: [OZOAD](../README.md)

Sets Protection from Accidental Deletion on an organizational unit and its child OUs.

## Syntax

### Default (Default)

```Syntax
Set-OZOADPad
    [-OrganizationalUnitDN] <String>
    [-Disable]
    [-PassThru]
    [[-Server] <String>]
    [[-Credential] <PSCredential>]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Description

The `Set-OZOADPad` function enables Protection from Accidental Deletion for an organizational unit (OU) and all its child OUs, or disables it when you use the `Disable` parameter. OUs that are already in the requested state aren't changed.

If an OU can't be changed, for example because of missing permissions, the function writes a non-terminating error and continues with the remaining OUs.

## Examples

### Example 1: Protect an OU and its child OUs

```powershell
Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com"
```

This command enables Protection from Accidental Deletion for the `People` OU and every OU below it.

### Example 2: Show what disabling the protection would change

```powershell
Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -Disable -WhatIf
```

This command shows which OUs would have their protection disabled, without changing them.

### Example 3: List the OUs that couldn't be changed

```powershell
Set-OZOADPad -OrganizationalUnitDN "OU=People,DC=contoso,DC=com" -PassThru | Where-Object Status -eq "Failed"
```

This command enables the protection and returns only the OUs that couldn't be changed.

## Parameters

### -Confirm

Prompts you for confirmation before running the function.

#### Parameter properties

| | |
|---|---|
| Type: | SwitchParameter |
| Default value: | False |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | cf |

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

Specifies the credential to use. If you omit this parameter, the function uses the current user's credentials.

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

### -Disable

Indicates that the function disables Protection from Accidental Deletion for the OU and all its child OUs. By default, the function enables it.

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

### -OrganizationalUnitDN

Specifies the distinguished name of the organizational unit, or of the domain root, to process. This parameter accepts pipeline input: distinguished names, Active Directory objects, or objects with a `DistinguishedName` property.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | DistinguishedName |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 0 |
| Mandatory: | True |
| Value from pipeline: | True |
| Value from pipeline by property name: | True |
| Value from remaining arguments: | False |

### -PassThru

Returns an object for each OU, with its `DistinguishedName`, `ProtectedFromAccidentalDeletion` and `Status` (`Changed`, `AlreadySet` or `Failed`). By default, this function doesn't generate any output.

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

### -Server

Specifies the domain or domain controller to use. If you omit this parameter, the function uses the current domain.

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

### -WhatIf

Shows what would happen if the function runs. The function doesn't run.

#### Parameter properties

| | |
|---|---|
| Type: | SwitchParameter |
| Default value: | False |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | wi |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | Named |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.String

You can pipe distinguished names, Active Directory objects, or objects with a `DistinguishedName` property to this function.

## Outputs

### None

By default, this function returns no output.

### PSCustomObject

When you use the `PassThru` parameter, this function returns an object for each OU.

## Notes

- This function requires the ActiveDirectory module, part of the Remote Server Administration Tools (RSAT).
- Changing the protection needs permission to change each OU's permissions (its access control list, or ACL), because the protection is stored as a deny-delete permission.

## Related Links

- [Set-ADOrganizationalUnit](https://learn.microsoft.com/powershell/module/activedirectory/set-adorganizationalunit)
- [Get-ADOrganizationalUnit](https://learn.microsoft.com/powershell/module/activedirectory/get-adorganizationalunit)
