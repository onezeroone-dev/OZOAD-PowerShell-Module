<#
    .SYNOPSIS
    Runs the OZOAD integration tests against a lab domain.
    .DESCRIPTION
    The Invoke-IntegrationTests.ps1 script imports Pester 5.5 or later explicitly, because Windows PowerShell 5.1 ships with Pester 3.4, and then runs Tests\OZOAD.Integration.Tests.ps1 against the domain controller named by the Server parameter. The tests create, change and remove objects in that domain, so run them only against a disposable lab domain such as the OZO AD Lab, never against production.

    Running this script is an explicit request for the integration tests, so a missing requirement fails the run instead of skipping it: the script stops if the ActiveDirectory module isn't installed, and any skipped test fails the run.

    The script exits with 0 only when the whole run passed with no skipped tests. Otherwise it exits with the number of failed tests, containers and blocks plus the number of skipped tests (at least 1), so a test file that fails to load also fails the run.
    .PARAMETER Server
    Specifies the domain controller of the lab domain to test against, for example dc.contoso.com.
    .PARAMETER Output
    Specifies the Pester output verbosity: None, Normal, Detailed or Diagnostic. The default is Detailed.
    .EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-IntegrationTests.ps1 -Server dc.contoso.com
    This command runs the integration tests in Windows PowerShell 5.1 against the lab domain controller dc.contoso.com. The Bypass execution policy applies only to this process.
    .EXAMPLE
    pwsh -NoProfile -File .\Tests\Invoke-IntegrationTests.ps1 -Server dc.contoso.com
    This command runs the integration tests in PowerShell 7.
    .INPUTS
    None. You can't pipe objects to this script.
    .OUTPUTS
    None. The script writes Pester's report to the console and sets the process exit code.
    .NOTES
    Run the script on a domain-joined lab computer with RSAT, as a Domain Admin of the lab domain, in a console window rather than a background job or remote session (Windows PowerShell 5.1's lower call depth limit there breaks Pester). Pester 5.5 or later must be installed for each PowerShell edition you run it in.
#>

# Parameters
[CmdletBinding()]
Param (
    [Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][String]$Server,
    [Parameter(Mandatory = $false)][ValidateSet("None", "Normal", "Detailed", "Diagnostic")][String]$Output = "Detailed"
)
# Determine if the ActiveDirectory module is missing
If ($null -eq (Get-Module -ListAvailable -Name ActiveDirectory)) {
    # ActiveDirectory is missing; fail, because the integration tests were asked for and can't run without it
    Write-Error -Message "The ActiveDirectory module isn't installed. Install RSAT (Rsat.ActiveDirectory.DS-LDS.Tools) before running the integration tests." -ErrorAction Continue
    exit 1
}
# Import Pester 5.5 or later; Windows PowerShell 5.1 ships with Pester 3.4
Import-Module -Name Pester -MinimumVersion 5.5.0 -ErrorAction Stop
# Configure Pester to run the integration tests against the given domain controller
$Configuration = New-PesterConfiguration
$Configuration.Run.Container = (New-PesterContainer -Path (Join-Path -Path $PSScriptRoot -ChildPath "OZOAD.Integration.Tests.ps1") -Data @{ Server = $Server })
$Configuration.Run.PassThru = $true
$Configuration.Output.Verbosity = $Output
# Run the tests
$Result = Invoke-Pester -Configuration $Configuration
# Iterate over the skipped tests; name each one, because a skip means a requirement was missing
ForEach ($Test in @($Result.Skipped | Where-Object { $null -ne $_ })) {
    # Report the skipped test as an error without stopping, so every skip is listed
    Write-Error -Message ("Skipped, which fails an integration run: " + $Test.ExpandedPath) -ErrorAction Continue
}
# Count the skipped tests
[Int32] $SkippedCount = @($Result.Skipped | Where-Object { $null -ne $_ }).Count
# Report the PowerShell and Pester versions in the verbose stream
Write-Verbose -Message ("PowerShell " + $PSVersionTable.PSVersion + ", Pester " + (Get-Module -Name Pester).Version)
# Determine if the run did not pass or skipped any test; a container that fails to load or a failed BeforeAll leaves its tests uncounted, so FailedCount alone can be 0
If ($Result.Result -ne "Passed" -or $SkippedCount -gt 0) {
    # Run did not pass; exit with the number of failed tests, containers and blocks plus skipped tests, and at least 1
    exit ([Math]::Max(1, ($Result.FailedCount + $Result.FailedContainersCount + $Result.FailedBlocksCount + $SkippedCount)))
}
# Run passed; exit with 0, so the caller sees success
exit 0
