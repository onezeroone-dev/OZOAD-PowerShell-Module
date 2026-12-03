# Status: resume here

Last handoff: 2026-12-03

OZOAD v1.1.0 is complete, and it's verified on Windows PowerShell 5.1, both
with mocks and against a real domain (the OZO AD Lab). The only remaining
work is the release.

**What v1.1.0 contains**
- Every finding in [REVIEW-2026-12-02.md](REVIEW-2026-12-02.md) is fixed, with
  backwards compatibility preserved ([DECISIONS.md](DECISIONS.md) D2).
- `Get-OZOADComputers` and `Get-OZOADUsers` are renamed to the singular form;
  the old names remain as aliases.
- The human confirmed the version (1.1.0, D3) and keeping `RequiredModules`
  (D6).

**Test results** (all 2026-12-03, after the last code change)
- **Unit tests** (`Tests/OZOAD.Tests.ps1`):
  - 111 of 111 pass on host `ZA-XPS-8940` under PowerShell 7.6.10 and under
    Windows PowerShell 5.1.
  - 110 pass on the lab client (PS 5.1 with RSAT). One is skipped there
    because PSScriptAnalyzer isn't installed.
  - Tried with Pester 6.2.0 and 5.7.1.
- **Integration tests** (`Tests/OZOAD.Integration.Tests.ps1`): 28 of 28 pass
  against `dc.contoso.com` under PS 5.1, and the clean-up leaves nothing
  behind.
- **A real bug found live, now fixed and tested:** AD objects piped into
  `Set-OZOADPad` or `Get-OZOADBitLockerRecovery` didn't bind (D5, and
  [KNOWLEDGE.md](KNOWLEDGE.md), "Pitfalls").

**How to run the tests** is in the README's "Testing" section and in
KNOWLEDGE.md. Use of the lab is documented globally in
`~/Git/Orchestrator/claude/labs/ozo-ad-lab.md`. The lab VMs were shut down at
the end of the 2026-12-03 session.

## Blocker

None.

## Next steps

1. **Check that the work is committed.** The human said on 2026-12-03 that
   they would commit all pending changes.
   - Run `git status` and `git log --oneline -5` to confirm.
   - `debug.log` is kept locally but ignored by `.gitignore`, at the human's
     request.
2. **Optional:** ask Commela to check the new help and comments in
   `OZOAD/OZOAD.psm1` against the house style. Rerun
   `Invoke-Pester -Path .\Tests` after any edit; it should report 111 passed
   and 28 skipped.
3. **Release (the human does this).** The human squash-merges, code-signs
   and publishes to the PowerShell Gallery. If the release date isn't
   2026-12-03, offer to update the date in the CHANGELOG row first.
4. **Optional: a live run under PowerShell 7.** The human doesn't consider it
   critical (D8). If it's wanted, ask the human to install PowerShell 7 on
   the lab client, then run the integration tests with `pwsh` instead of
   `powershell.exe`.

## Done but unverified

- A live run under PowerShell 7 (Core). The unit tests pass on PowerShell
  7.6.10, but the lab VMs have only 5.1.

## Open questions

- **Lab expiry.** The lab client's evaluation expires on **2026-12-27**. After
  that, integration tests need the human to rebuild the lab first (D8).
