# OZOAD UNIT TESTS
# Run with the runner, in PowerShell 7 and Windows PowerShell 5.1, from a session that isn't elevated:
#   pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1
# Needs Pester 5.5 or later. Runs without an AD domain: every ActiveDirectory cmdlet is mocked. A stub ActiveDirectory
# module (Tests\Stubs) always stands in for the real one, even where RSAT is installed, so parameter binding (the real
# cmdlets convert -Identity to AD objects) and results are the same on every machine. Live behaviour is covered by
# OZOAD.Integration.Tests.ps1.
# Run in a console-hosted PowerShell. In Windows PowerShell 5.1 background jobs and remote sessions the call depth limit
# is lower, and Pester's mocks overflow it ("call depth overflow", or "No modules named 'OZOAD'" in Pester 6).

BeforeAll {
    # Remember PSModulePath so AfterAll can restore it
    $script:originalModulePath = $env:PSModulePath
    # Unload the real ActiveDirectory module if it is loaded, then put the stub module first on PSModulePath and load it
    Remove-Module -Name OZOAD,ActiveDirectory -Force -ErrorAction SilentlyContinue
    $env:PSModulePath = (Join-Path -Path $PSScriptRoot -ChildPath "Stubs") + [System.IO.Path]::PathSeparator + $env:PSModulePath
    Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath "Stubs\ActiveDirectory\ActiveDirectory.psm1") -Force -ErrorAction Stop
    # Import the module under test from this repo; the loaded stub satisfies RequiredModules
    $script:repoRoot     = (Split-Path -Path $PSScriptRoot -Parent)
    $script:manifestPath = (Join-Path -Path $script:repoRoot -ChildPath "OZOAD\OZOAD.psd1")
    Import-Module -Name $script:manifestPath -Force -ErrorAction Stop
    # A server and credential for the connection tests; their names differ from the AD cmdlets' Server and Credential
    # parameters, because a mock filter that reads an unbound parameter would find a test variable of the same name instead
    $script:testServer     = "dc1.contoso.com"
    $script:testCredential = [PSCredential]::new("contoso\tester", [System.Security.SecureString]::new())
}

AfterAll {
    # Unload the modules and restore PSModulePath
    Remove-Module -Name OZOAD,ActiveDirectory -Force -ErrorAction SilentlyContinue
    $env:PSModulePath = $script:originalModulePath
}

Describe "Module" {
    It "exports exactly the functions listed in the manifest" {
        $manifest = Import-PowerShellDataFile -Path $script:manifestPath
        $exported = @((Get-Module -Name OZOAD).ExportedFunctions.Keys | Sort-Object)
        $exported | Should -Be @($manifest.FunctionsToExport | Sort-Object)
    }
    It "does not export the private helper" {
        (Get-Module -Name OZOAD).ExportedFunctions.Keys | Should -Not -Contain "Get-OZOADConnectionParameter"
    }
    It "keeps the v1.0.0 name <OldName> working as an alias for <NewName>" -ForEach @(
        @{ OldName = "Get-OZOADComputers"; NewName = "Get-OZOADComputer" }
        @{ OldName = "Get-OZOADUsers";     NewName = "Get-OZOADUser" }
    ) {
        $alias = Get-Alias -Name $OldName -ErrorAction Stop
        $alias.ResolvedCommandName | Should -Be $NewName
        $alias.Source | Should -Be "OZOAD"
    }
    It "has a valid manifest that requires ActiveDirectory and exports no variables" {
        $manifest = Test-ModuleManifest -Path $script:manifestPath -ErrorAction Stop
        $manifest.RequiredModules.Name | Should -Contain "ActiveDirectory"
        $manifest.ExportedVariables.Count | Should -Be 0
    }
    It "has a CHANGELOG row for the manifest version" {
        $version = (Import-PowerShellDataFile -Path $script:manifestPath).ModuleVersion
        (Get-Content -Path (Join-Path $script:repoRoot "CHANGELOG.md") -Raw) | Should -Match ("\|" + [Regex]::Escape($version) + "\|")
    }
    It "passes PSScriptAnalyzer with no errors or warnings" {
        If ($null -eq (Get-Module -ListAvailable -Name PSScriptAnalyzer)) {
            Set-ItResult -Skipped -Because "PSScriptAnalyzer is not installed"
            return
        }
        $findings = @(Invoke-ScriptAnalyzer -Path (Join-Path $script:repoRoot "OZOAD") -Recurse -Severity Error,Warning)
        $findings | ForEach-Object { Write-Host ("  " + $_.RuleName + " line " + $_.Line + ": " + $_.Message) }
        $findings.Count | Should -Be 0
    }
}

Describe "Help and documentation for <_>" -ForEach @("Get-OZOADBitLockerRecovery","Get-OZOADComputer","Get-OZOADUser","New-OZOADExtendedRightsMap","New-OZOADGuidMap","Set-OZOADPad") {
    BeforeAll {
        $functionName = $_
        $help = Get-Help -Name $functionName -Full
        $commonParameters = [System.Management.Automation.PSCmdlet]::CommonParameters + [System.Management.Automation.PSCmdlet]::OptionalCommonParameters
        $parameterNames = @((Get-Command -Name $functionName).Parameters.Keys | Where-Object { $_ -notin $commonParameters })
    }
    It "has a description" {
        ($help.description.Text -join "") | Should -Not -BeNullOrEmpty
    }
    It "has at least one example" {
        @($help.examples.example).Count | Should -BeGreaterThan 0
    }
    It "describes every parameter" {
        ForEach ($parameterName in $parameterNames) {
            $parameterHelp = $help.parameters.parameter | Where-Object { $_.name -eq $parameterName }
            ($parameterHelp.description.Text -join "") | Should -Not -BeNullOrEmpty -Because ("parameter " + $parameterName + " needs a .PARAMETER entry")
        }
    }
    It "links to its page in this repo's Documentation folder, and that page exists" {
        $link = ($help.relatedLinks.navigationLink.uri | Select-Object -First 1)
        $link | Should -Be ("https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/blob/main/Documentation/" + $functionName + ".md")
        Join-Path $script:repoRoot ("Documentation\" + $functionName + ".md") | Should -Exist
    }
    It "is listed in the README" {
        (Get-Content -Path (Join-Path $script:repoRoot "README.md") -Raw) | Should -Match ([Regex]::Escape("Documentation/" + $functionName + ".md"))
    }
}

Describe "Examples keep output out of shared folders" {
    # Security review 2026-12-25, S3: other users can read and change files in a drive-root folder such as C:\Temp; examples must not teach operators to keep AD data or input lists there
    BeforeAll {
        # Set the pattern for shared folders: a Temp or Tmp folder, optionally numbered, at the root of any drive (named by letter or as the system drive), or the Public profile
        $sharedFolderPattern = '(?i)((\b[A-Z]:|\$env:SystemDrive|\$\{env:SystemDrive\}|%SystemDrive%)[\\/]+((Temp|Tmp)\d*|Users[\\/]+Public)\b|\$env:PUBLIC\b|\$\{env:PUBLIC\}|%PUBLIC%)'
        # Collect the help examples of every function by parsing the file rather than calling Get-Help; private functions are checked too, and RSAT isn't needed
        $parseErrors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path -Path $script:repoRoot -ChildPath "OZOAD\OZOAD.psm1"), [ref]$null, [ref]$parseErrors)
        $helpExamples = @($ast.FindAll({ Param ($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object {
            $functionName = $_.Name
            $helpContent = $_.GetHelpContent()
            If ($null -ne $helpContent) { ForEach ($example in $helpContent.Examples) { [PSCustomObject]@{ Source = ("help for " + $functionName); Text = $example } } }
        })
        # Collect the fenced code blocks from the README and every Documentation page; prose may name a shared folder to warn against it, so check only code
        $markdownFiles = @(Get-Item -LiteralPath (Join-Path -Path $script:repoRoot -ChildPath "README.md")) + @(Get-ChildItem -LiteralPath (Join-Path -Path $script:repoRoot -ChildPath "Documentation") -Filter "*.md" -File)
        $markdownExamples = @(ForEach ($markdownFile in $markdownFiles) {
            ForEach ($match in [Regex]::Matches((Get-Content -LiteralPath $markdownFile.FullName -Raw), '(?ms)^```[^\n]*\n(.*?)^```')) { [PSCustomObject]@{ Source = $markdownFile.Name; Text = $match.Groups[1].Value } }
        })
    }
    It "recognises shared folders in every form it checks for" {
        # Positive control, so a broken pattern can't pass the tests below by matching nothing
        ForEach ($sample in @('-Path "C:\Temp\x.csv"', '-Path c:/temp/x.csv', '-Path "D:\TMP\x.txt"', '-Path "C:\Temp2\x.csv"', '-Path "$env:SystemDrive\Temp\x.csv"', '-Path "${env:SystemDrive}\Temp\x.csv"', '-Path "%SystemDrive%\Temp\x.csv"', '-Path "C:\Users\Public\x.csv"', '-Path "$env:SystemDrive\Users\Public\x.csv"', '-Path "$env:PUBLIC\x.csv"', '-Path "${env:PUBLIC}\x.csv"', '-Path "%PUBLIC%\x.csv"')) {
            $sample | Should -Match $sharedFolderPattern
        }
        ForEach ($sample in @('-Path "$env:USERPROFILE\Documents\x.csv"', '-Path "$HOME\x.csv"', '-Path "$env:TEMP\x.csv"', '-Path "${env:TEMP}\x.csv"', '-Path "%TEMP%\x.csv"', '-Path "C:\Template\x.txt"', '-Path "C:\Temporary\x.txt"', '-Path "$env:SystemDrive\Templates\x.txt"', '-Path "C:\Users\Publications\x.csv"', '-Path "$env:PUBLICATIONS\x.csv"')) {
            $sample | Should -Not -Match $sharedFolderPattern
        }
    }
    It "finds help examples and Markdown code blocks to check" {
        @($parseErrors).Where({ $null -ne $_ }).Count | Should -Be 0
        $helpExamples.Count | Should -BeGreaterThan 0
        $markdownExamples.Count | Should -BeGreaterThan 0
    }
    It "reads the help of every exported function and every Documentation page" {
        # List the expected sources independently of BeforeAll; a collection step that stops reading a source then fails here
        $helpSources = @($helpExamples | ForEach-Object { $_.Source } | Sort-Object -Unique)
        ForEach ($functionName in (Import-PowerShellDataFile -Path $script:manifestPath).FunctionsToExport) {
            $helpSources | Should -Contain ("help for " + $functionName) -Because ("the help examples of " + $functionName + " must be checked")
        }
        $markdownSources = @($markdownExamples | ForEach-Object { $_.Source } | Sort-Object -Unique)
        $documentationPages = @([System.IO.Directory]::GetFiles((Join-Path -Path $script:repoRoot -ChildPath "Documentation"), "*.md") | ForEach-Object { [System.IO.Path]::GetFileName($_) })
        $documentationPages | Should -Contain "Get-OZOADComputer.md"
        $documentationPages | Should -Contain "Get-OZOADUser.md"
        ForEach ($pageName in ($documentationPages + "README.md")) {
            $markdownSources | Should -Contain $pageName -Because ("the code examples in " + $pageName + " must be checked")
        }
    }
    It "has no help example that uses a shared folder" {
        $offenders = @(ForEach ($example in $helpExamples) { If ($example.Text -match $sharedFolderPattern) { $example.Source + ": " + $Matches[0] } })
        $offenders | Should -BeNullOrEmpty -Because "examples should use a folder that other users of the computer can't read, such as `$HOME (security review S3)"
    }
    It "has no code example in the README or Documentation that uses a shared folder" {
        $offenders = @(ForEach ($example in $markdownExamples) { If ($example.Text -match $sharedFolderPattern) { $example.Source + ": " + $Matches[0] } })
        $offenders | Should -BeNullOrEmpty -Because "examples should use a folder that other users of the computer can't read, such as `$HOME (security review S3)"
    }
}

Describe "<FunctionName>" -ForEach @(
    @{ FunctionName = "Get-OZOADComputer"; OldName = "Get-OZOADComputers"; AdCommand = "Get-ADComputer"; ListParameter = "ComputerList"; FileParameter = "ComputerFile"; PropertiesParameter = "ComputerProperties" }
    @{ FunctionName = "Get-OZOADUser";     OldName = "Get-OZOADUsers";     AdCommand = "Get-ADUser";     ListParameter = "UserList";     FileParameter = "UserFile";     PropertiesParameter = "UserProperties" }
) {
    BeforeEach {
        # Lookups by identity return one object; names containing BAD aren't found; names containing DISABLED are disabled
        Mock -CommandName $AdCommand -ModuleName OZOAD -ParameterFilter { $null -ne $Identity } -MockWith {
            If ($Identity -like "*BAD*") { throw ("Cannot find an object with identity: '" + $Identity + "'") }
            [PSCustomObject]@{
                Name              = [String]$Identity
                DistinguishedName = ("CN=" + $Identity + ",OU=Test,DC=contoso,DC=com")
                Enabled           = ($Identity -notlike "*DISABLED*")
                createTimeStamp   = [DateTime]"2026-01-01"
                PrimaryGroup      = "CN=Domain Computers,CN=Users,DC=contoso,DC=com"
            }
        }
        # A query by filter returns three objects
        Mock -CommandName $AdCommand -ModuleName OZOAD -ParameterFilter { $null -eq $Identity } -MockWith {
            ForEach ($name in "ONE","TWO","THREE") {
                [PSCustomObject]@{ Name = $name; DistinguishedName = ("CN=" + $name + ",DC=contoso,DC=com"); Enabled = $true; createTimeStamp = [DateTime]"2026-01-01"; PrimaryGroup = "x" }
            }
        }
    }

    Context "Output" {
        It "returns separate objects that Measure-Object counts correctly (v1.0.0 returned one array)" {
            (& $FunctionName | Measure-Object).Count | Should -Be 3
        }
        It "writes one CSV row per object with the requested columns" {
            $splat = @{ $ListParameter = "PC-A","PC-B"; $PropertiesParameter = "Name","createTimeStamp" }
            $csv = @(& $FunctionName @splat | ConvertTo-Csv -NoTypeInformation)
            $csv.Count | Should -Be 3
            $csv[0] | Should -Be '"Name","createTimeStamp"'
        }
        It "returns the AD object unchanged when all properties are requested" {
            $splat = @{ $ListParameter = "PC-A" }
            $result = & $FunctionName @splat
            $result.PrimaryGroup | Should -Not -BeNullOrEmpty
            $result.DistinguishedName | Should -Be "CN=PC-A,OU=Test,DC=contoso,DC=com"
        }
        It "requests the given properties from AD" {
            $splat = @{ $ListParameter = "PC-A"; $PropertiesParameter = "createTimeStamp" }
            $null = & $FunctionName @splat
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $Properties -contains "createTimeStamp" }
        }
        It "requests every property from AD by default when returning all" {
            $null = & $FunctionName
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.ContainsKey("Identity") -eq $false -and @($PesterBoundParameters.Properties) -contains "*" }
        }
        It "asks AD for every result, with no size limit, when returning all" {
            $null = & $FunctionName
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.ContainsKey("ResultSetSize") -and $null -eq $PesterBoundParameters.ResultSetSize }
        }
    }

    Context "Input" {
        It "queries each line of a multi-line file separately (v1.0.0 joined the lines into one name)" {
            $path = Join-Path $TestDrive "names.txt"
            Set-Content -LiteralPath $path -Value "PC-A","PC-B","PC-C"
            $splat = @{ $FileParameter = $path }
            @(& $FunctionName @splat).Count | Should -Be 3
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 3 -Exactly -ParameterFilter { $null -ne $Identity }
        }
        It "skips blank lines, trims spaces and ignores case-only duplicates" {
            $path = Join-Path $TestDrive "messy.txt"
            Set-Content -LiteralPath $path -Value "PC-A","","   ","  pc-a  ","PC-B "
            $splat = @{ $FileParameter = $path }
            (& $FunctionName @splat).Name | Should -Be @("PC-A","PC-B")
        }
        It "reads a UTF-8 file with a byte-order mark" {
            $path = Join-Path $TestDrive "bom.txt"
            [System.IO.File]::WriteAllText($path, "PC-A`r`nPC-B`r`n", [System.Text.UTF8Encoding]::new($true))
            $splat = @{ $FileParameter = $path }
            (& $FunctionName @splat).Name | Should -Be @("PC-A","PC-B")
        }
        It "combines the list and the file, list first, without duplicates" {
            $path = Join-Path $TestDrive "more.txt"
            Set-Content -LiteralPath $path -Value "PC-B","PC-C"
            $splat = @{ $ListParameter = "PC-A","PC-B"; $FileParameter = $path }
            (& $FunctionName @splat).Name | Should -Be @("PC-A","PC-B","PC-C")
        }
        It "does not change a list the caller passed in" {
            $path = Join-Path $TestDrive "extra.txt"
            Set-Content -LiteralPath $path -Value "PC-Z"
            $callerList = [System.Collections.Generic.List[String]]@("PC-A")
            $splat = @{ $ListParameter = $callerList; $FileParameter = $path }
            $null = & $FunctionName @splat
            $callerList.Count | Should -Be 1
        }
        It "accepts names from the pipeline" {
            ("PC-A","PC-B" | & $FunctionName).Name | Should -Be @("PC-A","PC-B")
        }
        It "returns nothing (not every object in the domain) for empty pipeline input" {
            @(@() | & $FunctionName -WarningAction SilentlyContinue).Count | Should -Be 0
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 0 -ParameterFilter { $null -eq $Identity }
        }
        It "warns and returns nothing for an empty file" {
            $path = Join-Path $TestDrive "empty.txt"
            Set-Content -LiteralPath $path -Value ""
            $splat = @{ $FileParameter = $path }
            @(& $FunctionName @splat -WarningVariable warnings -WarningAction SilentlyContinue).Count | Should -Be 0
            $warnings.Count | Should -Be 1
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 0
        }
        It "rejects a file that doesn't exist" {
            $splat = @{ $FileParameter = (Join-Path $TestDrive "missing.txt") }
            { & $FunctionName @splat } | Should -Throw
        }
        It "treats an empty file path and an empty list as 'return all', as v1.0.0 did" {
            $splat = @{ $ListParameter = @(); $FileParameter = "" }
            @(& $FunctionName @splat).Count | Should -Be 3
        }
    }

    Context "Errors" {
        It "stops at a name that can't be found by default, as v1.0.0 did" {
            $splat = @{ $ListParameter = "PC-A","PC-BAD","PC-C" }
            { & $FunctionName @splat } | Should -Throw "*PC-BAD*"
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 0 -ParameterFilter { "$Identity" -eq "PC-C" }
        }
        It "can be caught with try/catch for a single missing name, as v1.0.0 could" {
            $splat = @{ $ListParameter = "PC-BAD" }
            $caught = $false
            Try { $null = & $FunctionName @splat } Catch { $caught = $true }
            $caught | Should -BeTrue
        }
        It "reports the missing name and returns the rest with -ContinueOnError" {
            $splat = @{ $ListParameter = "PC-A","PC-BAD","PC-C" }
            $output = @(& $FunctionName @splat -ContinueOnError 2>&1)
            $errors = @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
            $results = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
            $results.Name | Should -Be @("PC-A","PC-C")
            $errors.Count | Should -Be 1
            "$($errors[0])" | Should -Match "PC-BAD"
        }
    }

    Context "Enabled, SearchBase and connection" {
        It "drops disabled objects from a list with -Enabled" {
            $splat = @{ $ListParameter = "PC-A","PC-DISABLED" }
            (& $FunctionName @splat -Enabled).Name | Should -Be "PC-A"
        }
        It "asks the domain controller to filter disabled objects when returning all" {
            $null = & $FunctionName -Enabled
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $Filter -eq 'Enabled -eq $true' }
        }
        It "passes SearchBase when returning all" {
            $null = & $FunctionName -SearchBase "OU=Test,DC=contoso,DC=com"
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "OU=Test,DC=contoso,DC=com" }
        }
        It "ignores SearchBase when names are given" {
            $splat = @{ $ListParameter = "PC-A" }
            $null = & $FunctionName @splat -SearchBase "OU=Test,DC=contoso,DC=com"
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.ContainsKey("SearchBase") -eq $false }
        }
        It "passes Server and Credential to AD when names are given" {
            $splat = @{ $ListParameter = "PC-A" }
            $null = & $FunctionName @splat -Server $testServer -Credential $testCredential
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.Server -eq "dc1.contoso.com" -and $PesterBoundParameters.Credential.UserName -eq "contoso\tester" }
        }
        It "passes Server and Credential to AD when returning all" {
            $null = & $FunctionName -Server $testServer -Credential $testCredential
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.Server -eq "dc1.contoso.com" -and $PesterBoundParameters.Credential.UserName -eq "contoso\tester" }
        }
        It "omits Server and Credential when they aren't given" {
            $splat = @{ $ListParameter = "PC-A" }
            $null = & $FunctionName @splat
            Should -Invoke -CommandName $AdCommand -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.ContainsKey("Server") -eq $false -and $PesterBoundParameters.ContainsKey("Credential") -eq $false }
        }
    }

    Context "Backwards compatibility" {
        It "works through the v1.0.0 name <OldName> with v1.0.0 parameters" {
            $splat = @{ $ListParameter = "PC-A","PC-B"; $PropertiesParameter = "createTimeStamp","PrimaryGroup" }
            $results = @(& $OldName @splat)
            $results.Count | Should -Be 2
            $results[0].PSObject.Properties.Name | Should -Be @("createTimeStamp","PrimaryGroup")
        }
    }
}

Describe "Get-OZOADBitLockerRecovery" {
    BeforeEach {
        Mock -CommandName Get-ADComputer -ModuleName OZOAD -MockWith {
            If ($Identity -like "*BAD*") { throw ("Cannot find an object with identity: '" + $Identity + "'") }
            [PSCustomObject]@{ Name = [String]$Identity; DistinguishedName = ("CN=" + $Identity + ",DC=contoso,DC=com") }
        }
        Mock -CommandName Get-ADObject -ModuleName OZOAD -MockWith {
            Switch -Wildcard ($SearchBase) {
                "CN=PC-NONE,*" { }
                "CN=PC-NOREAD,*" { [PSCustomObject]@{ CN = "2026-02-01T09:00:00-00:00{22222222-2222-2222-2222-222222222222}"; whenCreated = [DateTime]"2026-02-01"; "msFVE-RecoveryPassword" = $null } }
                Default {
                    [PSCustomObject]@{ CN = "2026-01-01T09:00:00-00:00{11111111-1111-1111-1111-111111111111}"; whenCreated = [DateTime]"2026-01-01"; "msFVE-RecoveryPassword" = "111111-111111" }
                    [PSCustomObject]@{ CN = "2026-03-01T09:00:00-00:00{33333333-3333-3333-3333-333333333333}"; whenCreated = [DateTime]"2026-03-01"; "msFVE-RecoveryPassword" = "333333-333333" }
                }
            }
        }
    }
    It "returns recovery information newest first, with the password ID taken from CN" {
        $results = @(Get-OZOADBitLockerRecovery -ComputerName "PC-A")
        $results.PasswordID | Should -Be @("33333333-3333-3333-3333-333333333333","11111111-1111-1111-1111-111111111111")
        $results[0].Password | Should -Be "333333-333333"
        $results[0].Created | Should -Be ([DateTime]"2026-03-01")
        $results[0].ComputerName | Should -Be "PC-A"
    }
    It "keeps the v1.0.0 output properties first" {
        (Get-OZOADBitLockerRecovery -ComputerName "PC-A")[0].PSObject.Properties.Name | Select-Object -First 3 | Should -Be @("Created","PasswordID","Password")
    }
    It "searches only the computer's direct children" {
        $null = Get-OZOADBitLockerRecovery -ComputerName "PC-A"
        Should -Invoke -CommandName Get-ADObject -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchScope -eq "OneLevel" -and $SearchBase -eq "CN=PC-A,DC=contoso,DC=com" }
    }
    It "warns when a computer has no recovery information" {
        @(Get-OZOADBitLockerRecovery -ComputerName "PC-NONE" -WarningVariable warnings -WarningAction SilentlyContinue).Count | Should -Be 0
        "$warnings" | Should -Match "No BitLocker recovery information"
    }
    It "warns when a password can't be read" {
        $null = Get-OZOADBitLockerRecovery -ComputerName "PC-NOREAD" -WarningVariable warnings -WarningAction SilentlyContinue
        "$warnings" | Should -Match "permission"
    }
    It "accepts several computers from the pipeline" {
        @("PC-A","PC-B" | Get-OZOADBitLockerRecovery).Count | Should -Be 4
    }
    It "accepts objects with a Name property, such as Select-Object output, from the pipeline" {
        @([PSCustomObject]@{ Name = "PC-A" } | Get-OZOADBitLockerRecovery).Count | Should -Be 2
        Should -Invoke -CommandName Get-ADComputer -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { "$Identity" -eq "PC-A" }
    }
    It "accepts AD computer objects, which report an empty ComputerName property, from the pipeline" {
        # Like a real ADComputer: it reports an empty value for any property name it doesn't have, and its text form is its DN
        $dn = "CN=PC-A,OU=Test,DC=contoso,DC=com"
        $adComputer = [PSCustomObject]@{ Name = "PC-A"; ComputerName = @(); DistinguishedName = $dn }
        $adComputer | Add-Member -MemberType ScriptMethod -Name ToString -Value { $this.DistinguishedName } -Force
        @($adComputer | Get-OZOADBitLockerRecovery).Count | Should -Be 2
        Should -Invoke -CommandName Get-ADComputer -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { "$Identity" -eq "CN=PC-A,OU=Test,DC=contoso,DC=com" }
    }
    It "takes ComputerName from the AD object, not from the input" {
        Mock -CommandName Get-ADComputer -ModuleName OZOAD -ParameterFilter { "$Identity" -eq "CN=PC-A,OU=Test,DC=contoso,DC=com" } -MockWith {
            [PSCustomObject]@{ Name = "PC-A"; DistinguishedName = "CN=PC-A,OU=Test,DC=contoso,DC=com" }
        }
        $results = @(Get-OZOADBitLockerRecovery -ComputerName "CN=PC-A,OU=Test,DC=contoso,DC=com")
        $results.Count | Should -Be 2
        $results.ComputerName | Should -Be @("PC-A","PC-A")
    }
    It "passes Server and Credential to <_>" -ForEach @("Get-ADComputer","Get-ADObject") {
        $null = Get-OZOADBitLockerRecovery -ComputerName "PC-A" -Server $testServer -Credential $testCredential
        Should -Invoke -CommandName $_ -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.Server -eq "dc1.contoso.com" -and $PesterBoundParameters.Credential.UserName -eq "contoso\tester" }
    }
    It "stops at a computer that can't be found by default, as v1.0.0 did" {
        { Get-OZOADBitLockerRecovery -ComputerName "PC-BAD" } | Should -Throw "*PC-BAD*"
    }
    It "reports the missing computer and continues with -ContinueOnError" {
        $output = @("PC-BAD","PC-A" | Get-OZOADBitLockerRecovery -ContinueOnError 2>&1)
        $errors = @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
        $results = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
        $results.Count | Should -Be 2
        $errors.Count | Should -Be 1
    }
}

Describe "New-OZOADExtendedRightsMap" {
    BeforeEach {
        Mock -CommandName Get-ADRootDSE -ModuleName OZOAD -MockWith { [PSCustomObject]@{ ConfigurationNamingContext = "CN=Configuration,DC=contoso,DC=com" } }
        Mock -CommandName Get-ADObject -ModuleName OZOAD -MockWith {
            [PSCustomObject]@{ displayName = "Reset Password";  rightsGuid = "00299570-246d-11d0-a768-00aa006e0529" }
            [PSCustomObject]@{ displayName = "Change Password"; rightsGuid = "ab721a53-1e2f-11d0-9819-00aa0040529b" }
            [PSCustomObject]@{ displayName = $null;             rightsGuid = "11111111-1111-1111-1111-111111111111" }
        }
    }
    It "maps display names to rights GUIDs" {
        $map = New-OZOADExtendedRightsMap
        $map | Should -BeOfType [Hashtable]
        $map["Reset Password"] | Should -Be ([Guid]"00299570-246d-11d0-a768-00aa006e0529")
        $map["Reset Password"] | Should -BeOfType [Guid]
    }
    It "searches the configuration naming context" {
        $null = New-OZOADExtendedRightsMap
        Should -Invoke -CommandName Get-ADObject -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "CN=Configuration,DC=contoso,DC=com" }
    }
    It "asks only for control access rights that have a rights GUID" {
        $null = New-OZOADExtendedRightsMap
        Should -Invoke -CommandName Get-ADObject -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.LDAPFilter -eq "(&(objectclass=controlAccessRight)(rightsguid=*))" }
    }
    It "passes Server and Credential to <_>" -ForEach @("Get-ADRootDSE","Get-ADObject") {
        $null = New-OZOADExtendedRightsMap -Server $testServer -Credential $testCredential
        Should -Invoke -CommandName $_ -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.Server -eq "dc1.contoso.com" -and $PesterBoundParameters.Credential.UserName -eq "contoso\tester" }
    }
    It "skips entries with no display name instead of failing" {
        (New-OZOADExtendedRightsMap).Count | Should -Be 2
    }
    It "warns about display names that appear more than once" {
        Mock -CommandName Get-ADObject -ModuleName OZOAD -MockWith {
            [PSCustomObject]@{ displayName = "Same Name"; rightsGuid = "11111111-1111-1111-1111-111111111111" }
            [PSCustomObject]@{ displayName = "Same Name"; rightsGuid = "22222222-2222-2222-2222-222222222222" }
        }
        $map = New-OZOADExtendedRightsMap -WarningVariable warnings -WarningAction SilentlyContinue
        $map.Count | Should -Be 1
        "$warnings" | Should -Match "Same Name"
    }
    It "stops with an error when the directory can't be reached" {
        Mock -CommandName Get-ADRootDSE -ModuleName OZOAD -MockWith { throw "Unable to contact the server." }
        { New-OZOADExtendedRightsMap } | Should -Throw "*Unable to contact the server*"
        Should -Invoke -CommandName Get-ADObject -ModuleName OZOAD -Times 0
    }
}

Describe "New-OZOADGuidMap" {
    BeforeEach {
        Mock -CommandName Get-ADRootDSE -ModuleName OZOAD -MockWith { [PSCustomObject]@{ SchemaNamingContext = "CN=Schema,CN=Configuration,DC=contoso,DC=com" } }
        Mock -CommandName Get-ADObject -ModuleName OZOAD -MockWith {
            [PSCustomObject]@{ lDAPDisplayName = "user";     schemaIDGUID = ([Guid]"bf967aba-0de6-11d0-a285-00aa003049e2").ToByteArray() }
            [PSCustomObject]@{ lDAPDisplayName = "computer"; schemaIDGUID = ([Guid]"bf967a86-0de6-11d0-a285-00aa003049e2").ToByteArray() }
        }
    }
    It "maps lDAPDisplayName to the schemaIDGUID converted from bytes" {
        $map = New-OZOADGuidMap
        $map | Should -BeOfType [Hashtable]
        $map["user"] | Should -Be ([Guid]"bf967aba-0de6-11d0-a285-00aa003049e2")
        $map.Count | Should -Be 2
    }
    It "searches the schema naming context" {
        $null = New-OZOADGuidMap
        Should -Invoke -CommandName Get-ADObject -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "CN=Schema,CN=Configuration,DC=contoso,DC=com" }
    }
    It "asks only for schema objects that have a schemaIDGUID" {
        $null = New-OZOADGuidMap
        Should -Invoke -CommandName Get-ADObject -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.LDAPFilter -eq "(schemaidguid=*)" }
    }
    It "skips entries with no lDAPDisplayName instead of failing" {
        Mock -CommandName Get-ADObject -ModuleName OZOAD -MockWith {
            [PSCustomObject]@{ lDAPDisplayName = "user"; schemaIDGUID = ([Guid]"bf967aba-0de6-11d0-a285-00aa003049e2").ToByteArray() }
            [PSCustomObject]@{ lDAPDisplayName = $null;  schemaIDGUID = ([Guid]"11111111-1111-1111-1111-111111111111").ToByteArray() }
            [PSCustomObject]@{ lDAPDisplayName = "";     schemaIDGUID = ([Guid]"22222222-2222-2222-2222-222222222222").ToByteArray() }
        }
        $map = New-OZOADGuidMap
        $map.Count | Should -Be 1
        $map["user"] | Should -Be ([Guid]"bf967aba-0de6-11d0-a285-00aa003049e2")
    }
    It "passes Server and Credential to <_>" -ForEach @("Get-ADRootDSE","Get-ADObject") {
        $null = New-OZOADGuidMap -Server $testServer -Credential $testCredential
        Should -Invoke -CommandName $_ -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.Server -eq "dc1.contoso.com" -and $PesterBoundParameters.Credential.UserName -eq "contoso\tester" }
    }
    It "stops with an error when the directory can't be reached" {
        Mock -CommandName Get-ADRootDSE -ModuleName OZOAD -MockWith { throw "Unable to contact the server." }
        { New-OZOADGuidMap } | Should -Throw "*Unable to contact the server*"
    }
}

Describe "Set-OZOADPad" {
    BeforeEach {
        # Three OUs: the root and B are unprotected, A is already protected
        Mock -CommandName Get-ADOrganizationalUnit -ModuleName OZOAD -MockWith {
            [PSCustomObject]@{ DistinguishedName = "OU=Root,DC=contoso,DC=com";         ProtectedFromAccidentalDeletion = $false }
            [PSCustomObject]@{ DistinguishedName = "OU=A,OU=Root,DC=contoso,DC=com";    ProtectedFromAccidentalDeletion = $true }
            [PSCustomObject]@{ DistinguishedName = "OU=B,OU=Root,DC=contoso,DC=com";    ProtectedFromAccidentalDeletion = $false }
        }
        Mock -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -MockWith { }
    }
    It "protects only the OUs that aren't protected yet" {
        Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com"
        Should -Invoke -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -Times 2 -Exactly -ParameterFilter { $ProtectedFromAccidentalDeletion -eq $true }
        Should -Invoke -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -Times 0 -ParameterFilter { "$Identity" -eq "OU=A,OU=Root,DC=contoso,DC=com" }
    }
    It "unprotects only the protected OUs with -Disable" {
        Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com" -Disable
        Should -Invoke -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $ProtectedFromAccidentalDeletion -eq $false -and "$Identity" -eq "OU=A,OU=Root,DC=contoso,DC=com" }
    }
    It "searches the whole subtree under the given DN" {
        Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com"
        Should -Invoke -CommandName Get-ADOrganizationalUnit -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "OU=Root,DC=contoso,DC=com" -and $SearchScope -eq "Subtree" }
    }
    It "returns nothing by default, as v1.0.0 did" {
        @(Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com").Count | Should -Be 0
    }
    It "changes nothing with -WhatIf" {
        Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com" -Disable -WhatIf
        Should -Invoke -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -Times 0
    }
    It "doesn't prompt by default, so unattended scripts keep working" {
        (Get-Command -Name Set-OZOADPad).ScriptBlock.Attributes.Where({ $_ -is [System.Management.Automation.CmdletBindingAttribute] })[0].ConfirmImpact | Should -Be "Medium"
    }
    It "reports each OU's result with -PassThru" {
        $results = @(Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com" -PassThru)
        $results.Status | Should -Be @("Changed","AlreadySet","Changed")
        $results.ProtectedFromAccidentalDeletion | Should -Be @($true,$true,$true)
    }
    It "continues past an OU it can't change and reports the failure" {
        Mock -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -ParameterFilter { "$Identity" -eq "OU=Root,DC=contoso,DC=com" } -MockWith { throw "Access is denied." }
        $output = @(Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com" -PassThru 2>&1)
        $errors = @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
        $results = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
        $results.Status | Should -Be @("Failed","AlreadySet","Changed")
        $results[0].ProtectedFromAccidentalDeletion | Should -BeFalse
        $errors.Count | Should -Be 1
    }
    It "stops before changing anything when the DN can't be found" {
        Mock -CommandName Get-ADOrganizationalUnit -ModuleName OZOAD -MockWith { throw "Directory object not found" }
        { Set-OZOADPad -OrganizationalUnitDN "OU=Missing,DC=contoso,DC=com" } | Should -Throw "*Directory object not found*"
        Should -Invoke -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -Times 0
    }
    It "accepts distinguished names from the pipeline" {
        "OU=Root,DC=contoso,DC=com" | Set-OZOADPad
        Should -Invoke -CommandName Get-ADOrganizationalUnit -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "OU=Root,DC=contoso,DC=com" }
    }
    It "accepts objects with a DistinguishedName property, such as Select-Object output, from the pipeline" {
        [PSCustomObject]@{ DistinguishedName = "OU=Root,DC=contoso,DC=com" } | Set-OZOADPad
        Should -Invoke -CommandName Get-ADOrganizationalUnit -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "OU=Root,DC=contoso,DC=com" }
    }
    It "accepts AD OU objects, which report an empty OrganizationalUnitDN property, from the pipeline" {
        # Like a real ADOrganizationalUnit: it reports an empty value for any property name it doesn't have, and its text form is its DN
        $adOrganizationalUnit = [PSCustomObject]@{ Name = "Root"; OrganizationalUnitDN = @(); DistinguishedName = "OU=Root,DC=contoso,DC=com" }
        $adOrganizationalUnit | Add-Member -MemberType ScriptMethod -Name ToString -Value { $this.DistinguishedName } -Force
        $adOrganizationalUnit | Set-OZOADPad
        Should -Invoke -CommandName Get-ADOrganizationalUnit -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "OU=Root,DC=contoso,DC=com" }
    }
    It "accepts the domain root as well as an OU" {
        { Set-OZOADPad -OrganizationalUnitDN "DC=contoso,DC=com" } | Should -Not -Throw
        Should -Invoke -CommandName Get-ADOrganizationalUnit -ModuleName OZOAD -Times 1 -Exactly -ParameterFilter { $SearchBase -eq "DC=contoso,DC=com" }
    }
    It "tells Set-ADOrganizationalUnit not to prompt, because Set-OZOADPad has already asked" {
        Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com"
        Should -Invoke -CommandName Set-ADOrganizationalUnit -ModuleName OZOAD -Times 2 -Exactly -ParameterFilter { $PesterBoundParameters.ContainsKey("Confirm") -and $PesterBoundParameters.Confirm -eq $false }
    }
    It "passes Server and Credential to <Command>" -ForEach @(
        @{ Command = "Get-ADOrganizationalUnit"; Calls = 1 }
        @{ Command = "Set-ADOrganizationalUnit"; Calls = 2 }
    ) {
        Set-OZOADPad -OrganizationalUnitDN "OU=Root,DC=contoso,DC=com" -Server $testServer -Credential $testCredential
        Should -Invoke -CommandName $Command -ModuleName OZOAD -Times $Calls -Exactly -ParameterFilter { $PesterBoundParameters.Server -eq "dc1.contoso.com" -and $PesterBoundParameters.Credential.UserName -eq "contoso\tester" }
    }
}

Describe "Test isolation" {
    BeforeAll {
        # The folder the stub ActiveDirectory module must be loaded from
        $stubFolder = ((Join-Path -Path $PSScriptRoot -ChildPath "Stubs") + [System.IO.Path]::DirectorySeparatorChar)
    }
    It "loads the stub ActiveDirectory module, not the real one" {
        $loaded = @(Get-Module -Name ActiveDirectory)
        $loaded.Count | Should -Be 1
        $loaded[0].Path.StartsWith($stubFolder, [System.StringComparison]::OrdinalIgnoreCase) | Should -BeTrue -Because ("ActiveDirectory was loaded from " + $loaded[0].Path)
    }
    It "resolves OZOAD's AD cmdlets to the stub module" {
        $modulePath = & (Get-Module -Name OZOAD) { (Get-Command -Name Get-ADComputer).Module.Path }
        "$modulePath".StartsWith($stubFolder, [System.StringComparison]::OrdinalIgnoreCase) | Should -BeTrue -Because ("Get-ADComputer resolved to " + $modulePath)
    }
    It "stubs every ActiveDirectory cmdlet that OZOAD calls, so none autoloads the real module" {
        # The stub fails closed only for the cmdlets it defines; any other AD cmdlet would load the real module if installed
        $parseErrors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path -Path $script:repoRoot -ChildPath "OZOAD\OZOAD.psm1"), [ref]$null, [ref]$parseErrors)
        @($parseErrors).Where({ $null -ne $_ }).Count | Should -Be 0
        $calledCommands = @($ast.FindAll({ Param ($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -match '^(ActiveDirectory\\)?[A-Za-z]+-AD[A-Za-z]+$' } | ForEach-Object { $_ -replace '^ActiveDirectory\\', '' } | Sort-Object -Unique)
        $calledCommands.Count | Should -BeGreaterThan 0
        $stubbedCommands = @((Get-Module -Name ActiveDirectory).ExportedFunctions.Keys)
        @($calledCommands | Where-Object { $_ -notin $stubbedCommands }) | Should -BeNullOrEmpty
    }
    It "makes every stub fail closed when a test forgets to mock it" {
        $stubbedCommands = @((Get-Module -Name ActiveDirectory).ExportedFunctions.Keys)
        $stubbedCommands.Count | Should -BeGreaterThan 0
        ForEach ($commandName in $stubbedCommands) {
            { & ("ActiveDirectory\" + $commandName) } | Should -Throw "*was called without a Pester mock*" -Because ($commandName + " must fail closed")
        }
    }
}
