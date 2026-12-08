<#
    .SYNOPSIS
    Runs the OZOAD unit tests.
    .DESCRIPTION
    The Invoke-UnitTests.ps1 script imports Pester 5.5 or later explicitly, because Windows PowerShell 5.1 ships with Pester 3.4, and then runs Tests\OZOAD.Tests.ps1. The unit tests need no Active Directory domain: a stub ActiveDirectory module stands in for the real one, and every AD cmdlet is mocked. Run the script in both PowerShell 7 and Windows PowerShell 5.1, in a console window rather than a background job or remote session.

    As a second safety layer behind the stub, the script refuses to run in an elevated session, so a test that reached a real ActiveDirectory cmdlet couldn't change anything that needs Administrator rights.

    The script doesn't run the integration tests (Tests\OZOAD.Integration.Tests.ps1), which need a lab domain; the README describes how to run them.

    The script exits with 0 only when the whole run passed. Otherwise it exits with the number of failed tests, containers and blocks (at least 1), so a test file that fails to load also fails the run. It writes a warning naming each skipped test, with the reason given to Set-ItResult -Skipped -Because, if any; skipped tests don't change the exit code.
    .PARAMETER Output
    Specifies the Pester output verbosity: None, Normal, Detailed or Diagnostic. The default is Normal.
    .EXAMPLE
    pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1
    This command runs the unit tests in PowerShell 7.
    .EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1
    This command runs the unit tests in Windows PowerShell 5.1. The Bypass execution policy applies only to this process.
    .EXAMPLE
    .\Tests\Invoke-UnitTests.ps1 -Output Detailed
    This command runs the unit tests in the current session and shows the result of each test.
    .INPUTS
    None. You can't pipe objects to this script.
    .OUTPUTS
    None. The script writes Pester's report to the console and sets the process exit code.
    .NOTES
    Run the script from a session that isn't elevated. Pester 5.5 or later must be installed for each PowerShell edition you run it in, because Windows PowerShell has its own module path.
#>

# Parameters
[CmdletBinding()]
Param (
    [Parameter(Mandatory = $false)][ValidateSet("None", "Normal", "Detailed", "Diagnostic")][String]$Output = "Normal"
)
# Determine if the session is elevated
If ((New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -eq $true) {
    # Session is elevated; refuse to run, because the unit tests never need Administrator rights
    Write-Error -Message "Run the unit tests in a session that isn't elevated. They mock every ActiveDirectory cmdlet and never need Administrator rights." -ErrorAction Continue
    exit 1
}
# Import Pester 5.5 or later; Windows PowerShell 5.1 ships with Pester 3.4
Import-Module -Name Pester -MinimumVersion 5.5.0 -ErrorAction Stop
# Configure Pester to run the unit tests only
$Configuration = New-PesterConfiguration
$Configuration.Run.Path = (Join-Path -Path $PSScriptRoot -ChildPath "OZOAD.Tests.ps1")
$Configuration.Run.PassThru = $true
$Configuration.Output.Verbosity = $Output
# Run the tests
$Result = Invoke-Pester -Configuration $Configuration
# Iterate over the skipped tests; warn about each one, so a skip is never silent, without changing the exit code
ForEach ($Test in @($Result.Skipped | Where-Object { $null -ne $_ })) {
    # Get the reason that Set-ItResult -Skipped -Because recorded; a test skipped with -Skip, or without -Because, records none
    $Reason = (@($Test.ErrorRecord | Where-Object { $null -ne $_ } | ForEach-Object { $_.Exception.Message -replace '^is skipped(, because |$)', '' } | Where-Object { [String]::IsNullOrWhiteSpace($_) -eq $false }) -join "; ")
    # Determine if no reason was recorded
    If ([String]::IsNullOrEmpty($Reason) -eq $true) {
        # No reason was recorded; say so
        $Reason = "no reason given"
    }
    # Warn, naming the test and the reason
    Write-Warning -Message ("Skipped: " + $Test.ExpandedPath + " (" + $Reason + ")")
}
# Report the PowerShell and Pester versions in the verbose stream
Write-Verbose -Message ("PowerShell " + $PSVersionTable.PSVersion + ", Pester " + (Get-Module -Name Pester).Version)
# Determine if the run did not pass; a container that fails to load or a failed BeforeAll leaves its tests uncounted, so FailedCount alone can be 0
If ($Result.Result -ne "Passed") {
    # Run did not pass; exit with the number of failed tests, containers and blocks, and at least 1
    exit ([Math]::Max(1, ($Result.FailedCount + $Result.FailedContainersCount + $Result.FailedBlocksCount)))
}
# Run passed; exit with 0, so the caller sees success
exit 0
