# Status: resume here

Last handoff: 2026-12-08 (after the 1.1.1 republish)

**OZOAD 1.1.1 is released and on the PowerShell Gallery** (2026-12-08: PR
#3, https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/releases/tag/v1.1.1;
published by the human with OZO-Publish-PowerShell 2.0.0, RSAT present).
No module code change: it ships `Documentation/Verified-Upgrade.md`, which
replaces the change log's unsafe upgrade steps, and goes out with OZO 1.9.1
and OZOLogger 1.2.1 as a set (the human's choice). Checked independently:
`-VerifyOnly` "Verified" (exit 0), and the Verified-Upgrade check passed
every file (`.psd1` and `.psm1` signed by Sectigo `19427FB7...529D`).
Immutable releases are on (the human, 2026-12-08). 1.1.1's unit suite: 139
passed, exit 0 in pwsh 7.6 and 5.1 (the consultant's run; Contesta skipped
with the human's approval, as nothing executable changed).

OZOAD **1.1.0** was released and published before that: GitHub v1.1.0 and the
PowerShell Gallery (`Find-Module` shows 1.1.0, published 2026-12-08, signed
by the human; the first attempt failed until RSAT was installed on the
publishing machine, see KNOWLEDGE.md "Pitfalls"). The code is unchanged since 2026-12-03, when it passed 111 unit
tests and 28 integration tests against the OZO AD Lab. On 2026-12-07:
Commela brought the help, README, docs pages and notices to the house
standard (copyright in the human's name, GPL-2.0-only header, LICENSE in
the module folder, SECURITY.md; Lawra: clear with nits, fixed); the
consultant added `.gitattributes`; Contesta audited the suite ("Green but
hollow", [TEST-AUDIT-2026-12-07.md](TEST-AUDIT-2026-12-07.md)), and the
human chose to fix the tests before releasing (D9). Pshelly repaired them
and added `Tests/Invoke-UnitTests.ps1`: **139 passed** in pwsh 7.6.10 and
5.1.26100.9818, and Contesta's official rerun is **Green and sound** (every
earlier surviving mutant now killed; see the audit file's "Rerun" section).

## Blocker

None. **Integration gate passed 2026-12-08** (Contesta: 29/29 on 5.1 and on
PowerShell 7, the first live PS 7 run; see
[TEST-AUDIT-2026-12-07.md](TEST-AUDIT-2026-12-07.md), "Integration run on
the rebuilt AD lab").

## Next steps

1. **OZO-Lab** can raise its OZOAD 1.0.0 pin to 1.1.1 (part of OZO Lab's pin review;
   mind the code-signing certificate change, CHANGELOG "Upgrading").
2. **Integration-test robustness (Pshelly, not blocking):** the findings at
   the end of the audit file's integration section, including a
   `Tests/Invoke-IntegrationTests.ps1` runner and the RSAT install line in
   KNOWLEDGE.md.
3. **Later (Lawra, PaulBlart):** OZOAD reads BitLocker recovery passwords
   and user objects in bulk; the README could add a note on handling that
   output (don't log it, don't export it to shared places).

## Done but unverified

- Nothing in the code. The integration tests' dependence on the lab's
  layout (audit file) is a test-robustness item, not a code one.

## Open questions

- None besides the lab timing (step 2).
