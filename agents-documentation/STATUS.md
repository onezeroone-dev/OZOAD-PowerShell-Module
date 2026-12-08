# Status: resume here

Last handoff: 2026-12-07

OZOAD **1.1.0** is finished but not yet released (the Gallery still has
1.0.0). The code is unchanged since 2026-12-03, when it passed 111 unit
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

The integration run waits for the human: the AD lab is being rebuilt
(2026-12-07). **Ask the human** before running it.

## Next steps

1. **Ask the human** whether the AD lab is rebuilt. If yes, Contesta
   installs Pester 5.5+ on the lab client and runs
   `Tests/OZOAD.Integration.Tests.ps1` (29 tests) under 5.1 against
   `dc.contoso.com`, following `~/Git/Orchestrator/claude/labs/ozo-ad-lab.md`.
   Two tests are new and unrun: a wrong password for the test user must
   be refused, and `-Server "ozoad-no-such-dc.invalid"` must fail. The
   wrong-password test assumes the lockout threshold is above 1.
2. **merge-release** (ask the human first): v1.1.0. Set the CHANGELOG 1.1.0
   date (now 2026-Dec-07) to the real release date first. Then the human
   signs and publishes; afterwards OZO-Lab can raise its OZOAD 1.0.0 pin.
3. **Optional:** make the lab run a PowerShell 7 live run too (D8).
4. **Later (Lawra, PaulBlart):** OZOAD reads BitLocker recovery passwords
   and user objects in bulk; the README could add a note on handling that
   output (don't log it, don't export it to shared places).

## Done but unverified

- Pshelly's two new integration tests (step 2).
- A live run under PowerShell 7 (the unit tests pass on 7.6.10).

## Open questions

- None besides the lab timing (step 2).
