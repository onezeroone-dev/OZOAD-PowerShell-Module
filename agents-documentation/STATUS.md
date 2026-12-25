# Status: resume here

Last handoff: 2026-12-25 (overnight security review)

## Open for the human

1. **S1 (b), Medium finding's code option:** hide `Password` from
   `Get-OZOADBitLockerRecovery`'s default console view (maybe 1.2.0)? It
   changes output and wouldn't stop the logging leak, so it wasn't done; the
   README handling note covers S1 for now. Details:
   [SECURITY-REVIEW-2026-12-25.md](SECURITY-REVIEW-2026-12-25.md).
2. **S6, repo settings (Low):** confirm GitHub 2FA (passkey or security key
   best); consider an org 2FA requirement, a ruleset on `main` and `v*` tags,
   and turning Actions off (no workflows exist). `Verified-Upgrade.md` tells
   people to copy signing thumbprints from GitHub, so an account takeover
   could swap them.
3. **Approve a lab run** (Contesta, OZO AD lab) for the 12 never-run S5
   injection cases and the new integration runner. Expect to record which
   exception the `)(` names raise; any returned object, or
   `ADMultipleMatchingIdentitiesException`, would be a real finding.
4. **README audit example:** which principal the OU audit entry should name
   (Everyone, Authenticated Users, or the help desk group)? `README.md:71`
   names none. Linny recommends Everyone (low volume, logs admins too).
5. **Next release** (version is the human's call): carries the handling note
   and help changes (re-signing needed: the `.psm1` help changed). The help
   `.NOTES` URLs point at the README on `main`, so the anchor resolves only
   after the release. Licence moves to GPL-3.0-only at this release.
6. PaulBlart's probe left harmless fake `OZOSECFAKE-...` events in this
   workstation's `Windows PowerShell` and `PowerShellCore/Operational` logs;
   clearing them needs elevation.

## Where things stand

OZOAD **1.1.1** is released and on the Gallery (2026-12-08). On
`development` since then (unreleased, no module logic changed; Contesta
checked the code tokens are identical to 1.1.1): PaulBlart's first security
review (no critical or high), a README "Handling the output" section with
pointers from three doc pages and the help `.NOTES`, help examples moved from
`C:\Temp` to `$HOME`, new tests and an integration runner (DECISIONS D10).

**Tests:** Contesta 2026-12-25, **Green and sound**: 144 passed, 0 failed,
0 skipped, exit 0, on PS 7.6.11 and 5.1.26100.10248 (Pester 6.2.0); mutants
in LOG.md and [TEST-AUDIT-2026-12-07.md](TEST-AUDIT-2026-12-07.md). The
integration set (now 41 tests) last passed 29/29 on 2026-12-08; the 12 new
cases have never run. Commands: [KNOWLEDGE.md](KNOWLEDGE.md).

## Blocker

None. The lab run and a release wait for the human.

## Next steps

1. **Lab run, once approved (Contesta, with Linny for the lab):** reinstall
   Pester 5.5+ on the lab client, then
   `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-IntegrationTests.ps1 -Server <DC>`
   and the same with `pwsh` if PowerShell 7 is reinstalled there. Exit 0 =
   all ran and passed. Record the S5 exception types in KNOWLEDGE.md.
2. **Linny, small checks (lab):** whether dsacls ships with RSAT AD DS tools
   and needs WRITE_DAC on the OU (`README.md:65`, Commela's run-as line);
   that piping straight to `Where-Object` keeps other passwords out of a
   transcript (`README.md:54`, Inferred); claim 3 on Server 2022 or an RDS
   host; the rotation steps if the human wants them in the README.
3. **Pshelly, optional:** a blank line between `#>` and `# Parameters` may
   stop `Get-Help` showing a stray "Parameters" line (also on 1.1.1, probably
   every house-style function); test before applying across repos. Remaining
   integration-robustness items: `TEST-AUDIT-2026-12-07.md`, "Rerun
   2026-12-25", and S5's uncovered inputs (`-SearchBase`,
   `Set-OZOADPad -OrganizationalUnitDN`).
4. **OZO-Lab** can raise its OZOAD 1.0.0 pin (OZO Lab's pin review; mind the
   certificate change, CHANGELOG "Upgrading").

## Done but unverified

- The S5 cases and the integration runner (never run against a domain).
- README claims marked Inferred by Linny (RDS hosts, `Where-Object`
  transcript behaviour); the least-privilege command is Verified (lab,
  2026-12-13).

## Open questions

- Should `README.md:13` lead with `Install-Module -Scope CurrentUser` rather
  than an elevated session? (Commela; judgement call, not changed.)
