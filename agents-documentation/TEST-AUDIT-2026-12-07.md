# Test audit, 2026-12-07 (Contesta)

**Verdict: Green but hollow.** 111/111 unit tests pass on PS 7.6.10 and
5.1.26100 (Pester 6.2.0, `-NonInteractive`, unelevated, no RSAT), 28
integration tests skipped as intended. HEAD 65c99d4. No code defects. The
change since the last green run (2026-12-03) is verified documentation-only
(2202 code tokens each; only 29 `HelpMessage` strings differ). Integration
rerun judged **not needed** (no executable change; the rebuilt lab client
lacks pwsh 7, Pester and test profiles; the only new evidence would be a
live PowerShell 7 run, which needs the human to install pwsh and Pester on
the client).

Mutation testing on a scratch export: killed alias removal, default `*`
changes, identity column, not-found terminating, unreadable-password
warning, ShouldProcess bypass, SearchScope. **Survived:** C1, D2, B1, B2,
B4, M1-M4, P1-P3, I1, I2, S1 (below).

## Findings (Pshelly unless noted)

1. **Hollow** `Tests/OZOAD.Tests.ps1:237-242`: the local `$credential`
   shadows the mock's `$Credential` in the filter, so the test passes when
   Credential is dropped (mutant C1). Rename it, or assert on
   `$PesterBoundParameters.Credential`.
2. **Missing:** Server/Credential pass-through for
   `Get-OZOADBitLockerRecovery` (psm1:93, :107), both map functions (:424,
   :435, :487, :497) and `Set-OZOADPad` (:564, :575).
3. **Missing D2 promise:** `Set-OZOADPad` accepts a domain-root DN (mutant
   P2).
4. **Missing D2 promise:** default properties `*` on the return-all path
   (psm1:244, :372; mutant D2).
5. **Hollow by over-claiming:** unit tests at `:302-304` and `:435-438`
   pipe a plain PSCustomObject but claim "AD objects"; the D5 binding bug is
   pinned only by the integration set. Add a realistic object (empty
   `ComputerName`, ScriptMethod `ToString`) or rename the titles.
6. **Fragile fail-closed:** the stub fails closed only for the six cmdlets
   it defines; any other AD cmdlet autoloads the real module. Add an AST
   guard test (every `*-AD*` call in OZOAD.psm1 is stubbed) and a canary
   (`(Get-Module ActiveDirectory).Path` under `Tests\Stubs`).
7. **Missing (low):** `New-OZOADGuidMap` skipping nameless entries (M3);
   the extended-rights LDAP filter (M4); `ComputerName` taken from the AD
   object (B4); SearchBase ignored with a list (I2); `-Confirm:$false` on
   the inner `Set-ADOrganizationalUnit` (P3).
8. Note: the ValidateScript on the file parameter isn't pinned (I1); fine.
9. **Hollow-lite (integration):** `OZOAD.Integration.Tests.ps1:123-125`
   passes whether or not the credential is used; no live test shows
   `-Server` is used.
10. **Fragile (integration):** depends on lab layout (`OU=Workstations`,
    disabled Guest, Administrator, client computer object, DC without
    BitLocker); add a header line.
11. Notes: static `-Skip` records no reason; `6>$null` doesn't silence
    "What if:"; `Invoke-Pester -Path .\Tests` sets no exit code (consider a
    runner like OZO-Lab-Create-VMs `Tests/Invoke-UnitTests.ps1`).
12. STATUS.md is stale (lab rebuilt 2026-12-07).

**For Commela:** `Tests/Stubs/ActiveDirectory/ActiveDirectory.psm1:4`
says the stub is used "only when the real module isn't installed", which
contradicts D7 and the test file's header.

Each new test should be proven red against its mutant. The mutation
harness was in the session scratchpad and may be gone; Contesta can
rebuild it.

## Rerun after the test repairs (2026-12-07)

**Verdict: Green and sound (unit suite).** Module code byte-identical to
the audited version (`git diff` of `OZOAD/` empty). New runner
`Tests/Invoke-UnitTests.ps1`: 139 passed, 0 failed, 0 skipped, exit 0, on
PS 7.6.10 (also with `-NonInteractive`) and 5.1.26100.9818 (clean
PSModulePath). Runner exit codes tested in scratch copies on both editions:
one failure 1, twelve failures 12, unparsable test file 1, throwing
BeforeAll 140, skips 0 with a warning naming each; elevation refusal
verified by reading only.

Mutation rerun on a fresh export: every earlier survivor now killed (C1,
D2, D2c, B1, B2, B4, M1-M4, P1-P3, I2), plus new D3, S1, G1, K1, R1-R3 (the
D5 binding bug now has a unit test that fails on the old code). Only I1
survives (accepted, finding 8).

Notes: the stub guard reads literal command names only (a dynamic
`& $cmd` call would slip past; none exists); the "What if:" line still
prints. **Pending:** the integration set, including Pshelly's two new F9
tests, on the rebuilt lab; ideally also as the PowerShell 7 live run.

## Integration run on the rebuilt AD lab (2026-12-08)

**Verdict: Green and sound (integration gate).** `Tests/OZOAD.Integration.Tests.ps1`
on the lab client (`WIN-E8DC4EMS8HS`, RSAT ActiveDirectory installed that
day) against `dc.contoso.com`, as CONTOSO\Administrator, Pester 5.9.2:
**29/29 on Windows PowerShell 5.1.26100.1591 and 29/29 on PowerShell
7.6.10** (the first live PS 7 run, D8), exit 0 both. Code and test files
identical to `c999375` (hashes compared). Clean-up verified: AD object
counts identical before and after.

- Runs 1-2 were red for reasons outside the module: the ad-hoc runner set
  `$ErrorActionPreference = 'Stop'` (false failures at `:93` and `:208`),
  and the rebuilt lab has no `OU=Workstations` (`:97-101`). Contesta
  created that OU and moved the client into it for run 3, then reverted.
- Pshelly's two new tests are proven by mutants on the VM: removing the
  Server pass-through (`OZOAD.psm1:35`) fails "queries the domain
  controller given in -Server"; removing the Credential pass-through
  (`:40`) fails the wrong-credential test and three others.
- The rebuilt lab is unpopulated (3 OUs, 3 users); the lockout threshold
  is 0, so the wrong-password test can't lock anyone out.

Findings for Pshelly (not blocking): `:97-101` depends on `OU=Workstations`
(create a computer under the test OU instead, or assert a count above 0);
`:93` and `:208` depend on the caller's error preference (pass
`-ErrorAction Continue`); `:157-162` passes on the "no recovery
information" warning in this domain (narrow the title or match the
warning); add `Tests/Invoke-IntegrationTests.ps1` and the RSAT install
line to KNOWLEDGE.md.
