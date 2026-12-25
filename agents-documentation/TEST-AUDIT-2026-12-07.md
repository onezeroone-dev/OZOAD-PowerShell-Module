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

## Rerun 2026-12-25 (security review S3 and S5)

**Verdict: Green and sound (unit suite).** 143 passed, 0 failed, 0
skipped, 0 inconclusive, 0 not run; exit 0 on PowerShell 7.6.11 (also
with `-NonInteractive`) and Windows PowerShell 5.1.26100.10248 (clean
`PSModulePath`), Pester 6.2.0, Windows 11 10.0.26300, unelevated,
uncommitted tree on `development` (HEAD 65c99d4 + tonight's changes).
Commands: `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and
`env -u PSModulePath powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\Tests\Invoke-UnitTests.ps1'`
(from Git Bash). 143 = the 139 of 2026-12-07 plus the four S3 tests.
PSScriptAnalyzer test ran (not skipped) on both.

- **Module code unchanged:** non-comment tokens of `OZOAD/OZOAD.psm1`
  identical to HEAD (2202 each, 0 differences); `OZOAD.psd1` untouched.
  The psm1 change is help text only (two `.EXAMPLE` paths, three `.NOTES`
  lines).
- **Integration set not run against a domain** (not asked for tonight).
  It parses on both editions and is gated: the `Describe` skips only when
  `Server` is empty, and `Tests/Invoke-IntegrationTests.ps1` makes `Server`
  mandatory and fails any skip.

### Mutants (scratch copies; each run in a fresh `pwsh` and `powershell.exe` process)

| ID | Change | Result (7 and 5.1) |
|---|---|---|
| S3-OLD | HEAD psm1, README and the three changed pages, new test file | killed: help and Markdown tests red |
| S3-OLDH | HEAD psm1 only | killed: help test red |
| S3-OLDD | HEAD README and pages only | killed: Markdown test red |
| S3-M1 | Markdown file list emptied (with old pages) | killed by the non-empty check (`Tests/OZOAD.Tests.ps1:133`) |
| S3-M2 | pattern matches nothing (with old files) | killed by the positive control (`:124`) |
| S3-M3 | help collection empty (wrong AST type, with old psm1) | killed by the non-empty check |
| S3-M4 | fence regex broken (with old pages) | killed by the non-empty check |
| S3-M5 | Documentation folder dropped, README only (with old pages) | **survived** |
| S3-M6 | pattern matches anything | killed by the negative controls |
| S3-F1 | whole Markdown file scanned instead of code blocks (current files) | red at the README's prose warning (`README.md:60`): confirms that checking only code blocks avoids a false positive |

Runner probes (`Invoke-IntegrationTests.ps1`, scratch copies with fake
test files, both editions): one pass + one `-Skip` exit 1 naming the skip;
pass only exit 0; two failures exit 2; throwing `BeforeAll` exit 2. Real
file against `ozoad-no-such-dc.invalid`: 41 failed (29 + 12), 1 block,
exit 42 on both, nothing skipped, no AD reached; no `-Server` under
`-NonInteractive` exit 1.

### Findings

1. **Missing (low), Pshelly:** S3-M5. The non-empty check counts each
   collection as a whole, so a test that stopped reading `Documentation/`
   would still pass on the README's code blocks. Assert that every
   Documentation page was read (or that the sources include
   `Get-OZOADComputer.md` and `Get-OZOADUser.md`) and that help examples
   came from each exported function.
2. **Note (low), Pshelly:** the pattern is narrower than S3's threat. S3
   says any folder created at a drive root inherits the shared ACL; the
   pattern catches only `Temp`/`Tmp` there, plus `Users\Public`,
   `$env:PUBLIC` and `%PUBLIC%`. Probed misses: `C:\Temp2`, `C:\Reports`,
   `C:\Scripts`, `C:\ProgramData`, `$env:SystemDrive\Temp`,
   `${env:PUBLIC}`, UNC shares. No false positives in the probe
   (`$env:TEMP`, `$HOME`, `C:\Template`, `C:\Users\Publications`). Today's
   examples use `$HOME`, so this guards a regression only; widening it
   (any drive-root folder except `Users\<name>`, `Program Files`,
   `Windows`) is Pshelly's call.
3. **Note:** only column-0 triple-backtick fences are read; none of the
   files use indented or `~~~` fences today.
4. **Fragile, likely false failure on the first lab run, Pshelly:**
   `Tests/OZOAD.Integration.Tests.ps1:150`, `:164`, `:178` require
   `ADIdentityNotFoundException` for every name. The names with `)(` also
   contain `=`; if the ActiveDirectory module tries them as distinguished
   names, it may raise a different, equally safe error (an
   `ArgumentException` about partitions, or invalid DN syntax). Inferred,
   not verified. On the first lab run, record the actual type and message
   before judging: a different error with no output is not an injection.
   By contrast, an `ADMultipleMatchingIdentitiesException` or any output
   would be a real finding. The "no output" assertion is the security
   property.
5. **Note, Pshelly and Commela:** the integration file's header
   (`Tests/OZOAD.Integration.Tests.ps1:1-4`) and `KNOWLEDGE.md:29` still
   give the bare `Invoke-Pester` command, which sets no exit code and
   doesn't fail on skips; the README (`:100-101`) gives the runner.
6. **Missing (low, optional), Pshelly:** S5 covers names only. Not covered:
   filter characters in `-SearchBase` or `Set-OZOADPad
   -OrganizationalUnitDN`, or `Get-OZOADBitLockerRecovery
   -ContinueOnError` with a crafted name.
7. **Note:** the lab client needs Pester 5.5 or later reinstalled before
   the run (`KNOWLEDGE.md:37-39`).

Expectations checked by reading against `OZOAD/OZOAD.psm1:92-105`,
`:218-231` and `:346-359`: each name goes alone to `-Identity` with
`-ErrorAction Stop`, then `ThrowTerminatingError($_)` or `WriteError($_)`
passes the AD exception on unchanged (the same as the lab-proven not-found
test at `:90`), so the S5 cases expect the right behaviour.
`agents-documentation/SECURITY-REVIEW-2026-12-25.md` has LF endings in the
working tree; `.gitattributes` (`* text=auto eol=crlf`) normalises it on
commit.

### Addendum 2026-12-25 (after Pshelly's fixes to findings 1-5)

**Verdict: Green and sound (unit suite).** 144 passed, 0 failed, 0
skipped, exit 0 on PowerShell 7.6.11 and Windows PowerShell
5.1.26100.10248, with the same commands as above. Module code is still
unchanged (non-comment tokens identical to HEAD, 2202 each).

- Mutants rerun against the widened pattern, on both editions:
  - S3-M2 (pattern matches nothing): killed by the positive control
    (`Tests/OZOAD.Tests.ps1:120`).
  - S3-M6 (pattern matches anything): killed by the negative controls.
  - S3-M5 (README only): now killed by the new source test (`:134`).
  - New S3-M7 (help of `Get-OZOADUser` skipped, old psm1): killed by
    `:134`.
  - New S3-M8 (`Get-OZOADUser.md` skipped, old pages): killed by `:134`.
  - S3-OLD (old files): still red, two tests.
- No false positives: the scan tests pass on the current help and docs.
  The widened pattern now also catches `C:\Temp2`, `$env:SystemDrive\Temp`
  and `${env:PUBLIC}`.
- **Note (residual, accepted as scoped):** the pattern still misses other
  drive-root folders (`C:\Reports`, `C:\Scripts`), `C:\ProgramData`,
  `$env:HOMEDRIVE\Temp` and UNC shares. It guards a regression of today's
  fix only.
- S5 assertions (`Tests/OZOAD.Integration.Tests.ps1:144-190`), by
  reading:
  - Not vacuous. `$caught` is set only in the `Catch`, and `$output` only
    on success, so "an error is raised" needs a real exception.
  - The multiple-match check runs after the null check, so it can't pass
    on `$null`.
  - The exception type and message are written to the host for the first
    lab run.
  - **Note:** "an error" accepts any exception, including an unrelated
    one (a lost connection, say). The new host line makes that visible;
    read it on the first run.
  - **Note:** the `-ContinueOnError` cases count one error of any type, so
    a multiple-match error would pass there. No data leaks in that case,
    and the terminating cases check the type.
  - Not run against a domain.
- The header (`:1-5`) now names the runner (finding 5 closed). The changed
  files are CRLF, with no control characters and no non-ASCII characters.
