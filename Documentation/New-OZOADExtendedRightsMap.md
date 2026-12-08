# New-OZOADExtendedRightsMap

Module: [OZOAD](../README.md)

Creates a map of extended right names to their rights GUIDs.

## Syntax

### Default (Default)

```Syntax
New-OZOADExtendedRightsMap
    [[-Server] <String>]
    [[-Credential] <PSCredential>]
    [<CommonParameters>]
```

## Description

The `New-OZOADExtendedRightsMap` function returns a hashtable that maps the display name of each extended right in the forest to its rights GUID, for use in Active Directory delegation access rules. Property sets and validated writes are included.

The function writes a warning that lists any display names that appear more than once, because only the last GUID for each is kept.

## Examples

### Example 1: Create the map

```powershell
[Hashtable]$erMap = (New-OZOADExtendedRightsMap)
```

This command creates the extended rights map and saves it in a variable.

### Example 2: Look up one extended right

```powershell
$erMap = New-OZOADExtendedRightsMap; $erMap["Reset Password"]
```

This command creates the map and returns the rights GUID of the `Reset Password` extended right.

### Example 3: Delegate the Reset Password right to a group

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

These commands give the `Helpdesk` group the `Reset Password` right on every user object in the `People` OU. The rule uses this map for the right, and the map from `New-OZOADGuidMap` for the `user` class it applies to. This example isn't part of the function's console help.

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

The function returns a hashtable whose keys are display names and whose values are GUIDs.

## Notes

- This function requires the ActiveDirectory module, part of the Remote Server Administration Tools (RSAT).
- Use a value as the `ObjectType` GUID of an `ActiveDirectoryAccessRule` with the `ExtendedRight` right.

## Related Links

- [New-OZOADGuidMap](New-OZOADGuidMap.md)
- [Get-ADObject](https://learn.microsoft.com/powershell/module/activedirectory/get-adobject)
- [ActiveDirectoryAccessRule class](https://learn.microsoft.com/dotnet/api/system.directoryservices.activedirectoryaccessrule)
