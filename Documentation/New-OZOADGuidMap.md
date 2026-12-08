# New-OZOADGuidMap

Module: [OZOAD](../README.md)

Creates a map of schema class and attribute names to their schema GUIDs.

## Syntax

### Default (Default)

```Syntax
New-OZOADGuidMap
    [[-Server] <String>]
    [[-Credential] <PSCredential>]
    [<CommonParameters>]
```

## Description

The `New-OZOADGuidMap` function returns a hashtable that maps the `lDAPDisplayName` of each class and attribute in the schema to its `schemaIDGUID`, for use in Active Directory delegation access rules.

For a complete delegation example, see Example 3 in the [New-OZOADExtendedRightsMap documentation](New-OZOADExtendedRightsMap.md).

## Examples

### Example 1: Create the map

```powershell
[Hashtable]$guidMap = (New-OZOADGuidMap)
```

This command creates the schema GUID map and saves it in a variable.

### Example 2: Look up one class

```powershell
$guidMap = New-OZOADGuidMap; $guidMap["user"]
```

This command creates the map and returns the `schemaIDGUID` of the `user` class. Look up an attribute the same way, for example `$guidMap["telephoneNumber"]`.

## Parameters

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
| Position: | 1 |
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
| Position: | 0 |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### None

You can't pipe objects to this function.

## Outputs

### System.Collections.Hashtable

The function returns a hashtable whose keys are `lDAPDisplayName` values and whose values are GUIDs.

## Notes

- This function requires the ActiveDirectory module, part of the Remote Server Administration Tools (RSAT).
- Use a value as the `ObjectType` (an attribute or child class) or `InheritedObjectType` GUID of an `ActiveDirectoryAccessRule`.

## Related Links

- [New-OZOADExtendedRightsMap](New-OZOADExtendedRightsMap.md)
- [Get-ADObject](https://learn.microsoft.com/powershell/module/activedirectory/get-adobject)
- [ActiveDirectoryAccessRule class](https://learn.microsoft.com/dotnet/api/system.directoryservices.activedirectoryaccessrule)
