# Session log

Newest first. Use 3–6 lines per session.

## 2026-12-25 (overnight security review)

Agents: the consultant, PaulBlart (review), Commela (handling note, help, comments), Lawra (wording, CRA), Linny (AD fact-check, lab read-only), Pshelly (tests, runner), Contesta (audit).
- PaulBlart: no critical/high; S1 Medium, S2-S4 and S6 Low, S5 and S7 Info. Fixed by docs and tests only (D10).
- Pshelly: S3 test (no shared folders in help or doc examples; fails on 1.1.1 in both hosts), source-coverage test, 12 S5 integration cases and `Tests/Invoke-IntegrationTests.ps1` (both never run against a domain).
- Contesta: Green and sound, 143 then 144 passed, 5.1 and 7, exit 0; module code tokens identical to HEAD. Mutants S3-OLD, -OLDH, -OLDD, -M1 to -M4, -M6 killed; S3-M5 (README only) survived, then killed by the coverage test. Details: TEST-AUDIT-2026-12-07.md, "Rerun 2026-12-25".
- Lawra: CRA most likely doesn't apply (unmonetised, individual); nothing to change.

## 2026-12-19 (README credit: Claude only)

Agents: the consultant, Commela (README edit), Lawra (wording review).
- Acknowledgements in the root README now credits Claude (Anthropic) and Claude Code only,
  not individual agents (the human's decision; wording rules in Orchestrator
  `claude/agents/commela.md`). Contributors below stays the internal record.
- Documentation only; no tests run. Before a release, check the credit's versions
  ("Version N was" versus "and later") still match.

## 2026-12-08 (release v1.1.1)

- Agents: consultant
- Republish release: version bump, CHANGELOG row, Verified-Upgrade page updated with the OZO 1.9.0 pin (shared copy). No code change; unit suite passed in pwsh 7.6 and 5.1 (consultant run; Contesta skipped with the human's approval, no code change).
- PR #3 squash-merged as 3cea043; released https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/releases/tag/v1.1.1. Immutable releases are on (the human). Next: the human publishes with OZO-Publish-PowerShell 2.0.0.

## 2026-12-08 (verified upgrade docs)

- Agents: consultant, Pshelly, PaulBlart, Commela
- Replaced the unsafe CHANGELOG upgrade steps with a tested, reviewed
  `Documentation/Verified-Upgrade.md` (thumbprints, every file, dependencies,
  installs exactly the checked files). Suite unchanged and passing.

## 2026-12-08 (published)

- Agents: consultant
- First publish failed: `Test-ModuleManifest` needs RSAT's ActiveDirectory
  on the publishing machine; the human installed it and published 1.1.0
  (`Find-Module` confirms).

## 2026-12-08 (release)

- Agents: consultant, Contesta
- Contesta's integration gate on the rebuilt AD lab: 29/29 on 5.1 and
  PowerShell 7. Merged PR #2 (squash) and released v1.1.0:
  https://github.com/onezeroone-dev/OZOAD-PowerShell-Module/releases/tag/v1.1.0
  `development` rebuilt. Next: the human signs and publishes.

## 2026-12-07

- Agents: consultant, Commela, Lawra, Contesta, Pshelly
- Commela: notices (copyright, GPL-2.0-only header, LICENSE copy), README
  rewrite, SECURITY.md, help and docs pages; Lawra: clear with nits
  (fixed). Consultant added `.gitattributes`.
- Contesta: "Green but hollow" (111/111, no code defects); the human chose
  to fix tests first (D9). Pshelly: 139 tests, new runner, each repaired
  test proven red against its mutant. Integration run waits for the lab.

## 2026-12-03 (wrap-up)

- Moved all OZO AD Lab knowledge to the Orchestrator repo
  (`claude/labs/ozo-ad-lab.md`, plus a pointer in the global CLAUDE.md),
  including that the lab exists only on host `ZA-XPS-8940`.
- The human decided they will rebuild the lab and install software in it, with
  no rearming; the PowerShell 7 live run is optional (D8).
- Shut down both lab VMs. No code changed after the last full test run.

## 2026-12-03 (lab session)

- The human confirmed v1.1.0 and keeping `RequiredModules`, and gave full
  access to the OZO AD Lab VMs.
- Started the VMs. Found that the client's evaluation expires 2026-12-27 and
  the DC's 2027-03-27. Worked around the lab's DHCP startup race by restarting
  DHCP on the DC.
- Wrote `Tests/OZOAD.Integration.Tests.ps1`. The first run found an AD-object
  pipeline-binding bug, fixed by D5. Now 28 of 28 pass on PS 5.1. Unit tests
  pass on the client too (110), once run in a child process: jobs and remote
  runspaces overflow the call depth.
- A PowerShell 7 install on the client was blocked by the permission checker,
  so the live PS 7 run is still pending.

## 2026-12-03

- The human accepted all review findings, singular renames with aliases, and
  `[String[]]` lists, and made backwards compatibility a hard rule.
- Implemented v1.1.0 in `OZOAD.psm1` and `OZOAD.psd1`. Updated all docs, the
  README and the CHANGELOG. Renamed the two doc pages to the singular form.
- Wrote `Tests/OZOAD.Tests.ps1` (110 tests) and a stub ActiveDirectory
  module. All pass on PS 5.1 and 7.6 with Pester 6.2.0. 32 of 46 fail against
  v1.0.0.
- Added testing and backwards-compatibility standards to the global
  `CLAUDE.md` (Orchestrator commit 3791459, pushed).
- Left waiting on the lab-access choice and the version decision.

## 2026-12-02

- Started "raising the bar" on the human-authored v1.0.0 module.
- Created `agents-documentation/` and the repo `CLAUDE.md`.
- Pshelly and Commela reviewed the code without changing it, testing against
  stubbed AD cmdlets because no domain is available. Results are in
  REVIEW-2026-12-02.md.
- Found 2 Critical issues (multi-line input files; array output),
  2 High (one bad name aborts a batch; `Set-OZOADPad` has no `-WhatIf`),
  8 Medium, and assorted Low and help issues.
- No code changed. Left waiting for the human to triage.
