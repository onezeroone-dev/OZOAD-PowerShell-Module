# Knowledge

Labels: **Verified** (observed or tested, with evidence) · **Inferred**
(reasoned, not tested) · **Hypothesis** (to be tested)

## Environment and commands

- **Run the unit tests** from the repo root, in a console that isn't
  elevated, in both editions:
  `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1`.
  The runner imports Pester 5.5+, runs only `Tests\OZOAD.Tests.ps1`, refuses
  elevation, warns about skips and sets the exit code (0 pass; otherwise
  failed tests + containers + blocks, at least 1). Bare
  `Invoke-Pester -Path .\Tests` still works but sets no exit code and also
  discovers the integration file, which skips itself. **Verified**
  (2026-12-25, Contesta: 144 pass on PS 7.6.11 and 5.1.26100.10248, Pester
  6.2.0; 2026-12-07: 139).
- **Unit-test safety layers** (after Contesta's 2026-12-07 audit): the stub
  module fails closed for the cmdlets it defines; an AST guard test fails if
  OZOAD.psm1 calls any `*-AD*` cmdlet the stub doesn't export (an unstubbed
  one would autoload the real module, see
  `~/Git/Orchestrator/claude/knowledge/powershell-pitfalls.md`); a canary
  checks that ActiveDirectory and OZOAD's AD commands resolve to
  `Tests\Stubs`; the runner refuses elevation. Connection-parameter filters
  read `$PesterBoundParameters`, never a bare `$Server`/`$Credential`
  (shadowing pitfall). Each new test was proven red against a mutant.
  **Verified**.
- **Run the integration tests** against a lab domain:
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-IntegrationTests.ps1 -Server dc.contoso.com`
  (or `pwsh -NoProfile -File ...`). The runner (Pshelly, 2026-12-25) exits
  1 without the ActiveDirectory module, and any skipped test fails the run;
  exit = failed tests + containers + blocks + skipped. Probed without a lab
  (Contesta: exit 42 against a non-existent DC, nothing skipped); **never run
  against a real domain**. The bare `Invoke-Pester -Container
  (New-PesterContainer ... -Data @{ Server = ... })` form still works but sets
  no exit code. Install Pester 5.5+ on the lab client first (removed by the
  2026-12-24 rebuild).
  Run them as a Domain Admin on a domain-joined machine with RSAT. Never run
  them against production. **Verified** (28 of 28 on the OZO AD Lab,
  2026-12-03).
- **Installed tools.**
  - Pester 6.2.0 is installed for the current user in both editions on this
    host (2026-12-03). Windows PowerShell has its own module path, so it needs
    its own install. The inbox Pester 3.4.0 can't run the suite.
  - The lab client had Pester 6.2.0 and 5.7.1 on 2026-12-03, but the lab
    was rebuilt on 2026-12-07 and those additions are gone (Contesta,
    2026-12-07): reinstall Pester on the client before an integration run.
  - **Verified** (host); the lab state changes with each rebuild.
- **PSScriptAnalyzer 1.25.0** is installed on this host. The suite runs it on
  `OZOAD/` with severity Error and Warning, and gets zero findings.
  **Verified**.
- **No AD here.** This host has no AD domain. (RSAT's ActiveDirectory module
  *is* installed on this host since at least 2026-12-25, so the module imports;
  the note below is about hosts without it.)
  Without RSAT, `Import-Module .\OZOAD\OZOAD.psd1` fails with "The required
  module 'ActiveDirectory' is not loaded", in both editions. That's
  intended: the human chose to keep `RequiredModules`. **Verified**
  (2026-12-03).
- **Gallery.** Only OZOAD 1.0.0 is published (2025-03-03). **Verified**
  (`Find-Module OZOAD -AllVersions`, 2026-12-03).

## Running tests in the lab

- **How to use the lab** (VMs, access, credentials, cold-start DHCP fix,
  expiry) is documented once, globally, in
  `~/Git/Orchestrator/claude/labs/ozo-ad-lab.md`. Read that first.
- **OZOAD-specific recipe.**
  1. Copy `OZOAD`, `Tests` and `Documentation`, plus `README.md` and
     `CHANGELOG.md`, to `C:\OZOAD-Test` on the lab client with
     `Copy-Item -ToSession`.
  2. Run the unit tests and the integration tests (container data
     `Server = "dc.contoso.com"`) from runner scripts in a child
     `powershell.exe` process.
  - **Verified** 2026-12-03.

## Architecture and key facts

- **Layout.**
  - All code is in `OZOAD/OZOAD.psm1`: six exported functions, the aliases
    `Get-OZOADComputers` and `Get-OZOADUsers`, and the private helper
    `Get-OZOADConnectionParameter`, which builds the `-Server`/`-Credential`
    splat.
  - The manifest is `OZOAD/OZOAD.psd1`.
  - The user docs are `Documentation/<Function>.md`; the tests check that each
    exists, is linked from the README and matches the `.LINK`.
- **Exports are declared twice.** `Export-ModuleMember` in the psm1 *and* the
  manifest lists must both name every function and alias. The psm1 export
  must include `-Alias`, or the manifest's `AliasesToExport` has nothing to
  export. **Verified**.
- **Backwards compatibility is a hard requirement** (the human, 2026-12-03).
  The rules are in DECISIONS.md D2 and the global CLAUDE.md. The "Backwards
  compatibility" and "as v1.0.0 did" tests pin it.
- **No callers in the workspace.** No other repo in the Orchestrator
  workspace calls OZOAD functions. **Verified** (grep, 2026-12-03).

## Pitfalls and fixes

- **Publishing needs RSAT on the publishing machine.** `Publish-Module`
  runs `Test-ModuleManifest`, which fails with "The specified
  RequiredModules entry 'ActiveDirectory' in the module manifest ... is
  invalid" when the ActiveDirectory module isn't installed locally, even
  though `ExternalModuleDependencies` lists it (that field only stops the
  Gallery looking for it). The 1.1.0 publish failed this way on
  2026-12-08; reproduced on the workstation in 5.1 and 7. Fix: install
  `Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0` (elevated
  `Add-WindowsCapability -Online -Name ...`) before publishing. The unit
  suite can't catch this, because it puts the stub ActiveDirectory module
  on the module path. **Verified** 2026-12-08.

- **AD objects claim to have every property name.** The ActiveDirectory
  adapter returns a property for any name asked for, and the value is empty
  if the object doesn't really have it. Seen with real objects:
  `$ou.PSObject.Properties['OrganizationalUnitDN']` exists, and its value is
  empty. So pipeline binding by property name grabs the parameter's own name
  first, gets an empty value, and fails, even when an alias such as
  `DistinguishedName` or `Name` would match.
  - **Fix for `[String]` parameters:** add `ValueFromPipeline=$true`.
    PowerShell then falls back to the object's text form, which for an AD
    object is its DN.
  - A `[String[]]` parameter fails hard on the empty array ("because it is an
    empty array"), so `Get-OZOADBitLockerRecovery -ComputerName` stays a
    `[String]`, as in v1.0.0.
  - **Verified** (lab, 2026-12-03; integration tests now cover AD objects,
    `Select-Object` output and plain strings).
- **Windows PowerShell 5.1 jobs and remote runspaces have a much lower call
  depth limit.** Pester's mocks overflow it:
  - Pester 5.7.1 reports "The script failed due to call depth overflow".
  - Pester 6.2.0 catches the overflow and reports the misleading "No modules
    named 'OZOAD' are currently loaded".
  - Reproduced on this host with `Start-Job` (77 passed, 33 failed), with the
    stub module, so OZOAD itself isn't involved. Run Pester in a
    console-hosted process.
  - **Verified** (2026-12-03).
- **Real AD cmdlets change mock binding.** They convert `-Identity` to AD
  objects, so a mock filter like `$Identity -eq "x"` never matches (the
  object isn't equal to a string), and a `-Times 0` check then passes for the
  wrong reason. Compare `"$Identity" -eq "x"`. The unit tests always load the
  stub module so binding is the same on every machine. **Verified**.
- **`List[String].Add(<array>)`** doesn't add each element. PowerShell joins
  the array into one string separated by spaces. **Verified**.
- **`$PSCmdlet.WriteObject($collection)`** writes the whole collection as one
  item. **Verified**: 32 of 46 Get-function tests fail on v1.0.0.
- **`Select-Object -Unique`** compares strings case-sensitively. Use a
  `HashSet[String]` with `OrdinalIgnoreCase`. **Verified**.
- **Comment-based help placed after `param()`** is ignored by `Get-Help`.
  **Verified**.
- **`-ErrorVariable` over-counts in tests.** It also collects caught inner
  errors and Pester's internal errors. To count the errors a function really
  wrote, capture `2>&1` and filter `ErrorRecord`. **Verified**.
- **Splatting needs a variable.** `& $cmd @(& $makeHashtable)` passes an array
  instead of splatting. Assign it first. **Verified**.

## Developed expertise

- **Ordinary users can't see BitLocker recovery objects.** In a default
  forest, an ordinary domain user sees no `msFVE-RecoveryInformation` objects
  at all; they're not just missing the password. The no-results warning
  therefore mentions permission. **Verified** (lab, 2026-12-03).
- **Unprivileged OU changes fail cleanly.** Changing
  `ProtectedFromAccidentalDeletion` as an ordinary user fails on every OU.
  `Set-OZOADPad -PassThru` reports `Failed` for each, writes one error per
  OU, and changes nothing. **Verified** (lab).
- **A stock forest has no duplicate extended-right names.**
  `New-OZOADExtendedRightsMap` mapped 82 rights with no collision warning, and
  `New-OZOADGuidMap` mapped 1777 schema GUIDs. **Verified** (lab).
- **The delegation example works.** The `ActiveDirectoryAccessRule` example
  in `Documentation/New-OZOADExtendedRightsMap.md` works as written.
  **Verified** (lab).
- **Avoid prompts by default.** `ConfirmImpact='High'` prompts by default and
  fails in non-interactive hosts; `'Medium'` keeps unattended scripts
  working. **Inferred** (standard PowerShell behaviour).

## Hypotheses to test

- **PowerShell 7.** OZOAD behaves the same under PowerShell 7 on the lab
  client (the ActiveDirectory module loads natively on Windows).
  **Hypothesis**: run the integration tests with `pwsh`.
