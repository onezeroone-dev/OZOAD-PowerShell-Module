# Plan

## Goal

Bring the human-authored OZOAD v1.0.0 module up to the current One Zero One
development standard. Every function should:
- do what its help says;
- handle unexpected inputs and AD conditions gracefully;
- have accurate house-style help;
- be covered by Pester tests that run without a domain, plus integration tests
  against a lab domain.

Then re-publish the module to the PowerShell Gallery without breaking existing
callers.

## Milestones

Legend: `[x]` done · `[~]` in progress · `[ ]` pending · `[-]` dropped

- [x] **M0: Agent documentation**: `agents-documentation/` and repo
  `CLAUDE.md` created. Done 2026-12-02.
- [x] **M1: Code review**: Pshelly (PowerShell correctness and completeness)
  and Commela (comments and help) reviewed v1.0.0. Done 2026-12-02; findings
  in [REVIEW-2026-12-02.md](REVIEW-2026-12-02.md).
- [x] **M2: Triage**: the human accepted all findings, singular renames with
  aliases, and `[String[]]` lists, with backwards compatibility required. Done
  2026-12-03; see DECISIONS.md D2.
- [x] **M3: Bug fixes**: C1, C2, H1 (opt-in `-ContinueOnError`), H2 and
  M1–M8. Done 2026-12-03; evidence: unit and integration tests (STATUS.md).
- [x] **M4: Completeness**: `-Server`, `-Credential`, `-SearchBase`, pipeline
  input, `SupportsShouldProcess` and `-PassThru`. Done 2026-12-03.
- [x] **M5: Help and docs**: comment-based help, `Documentation/*.md`, README
  and CHANGELOG updated. Done 2026-12-03. A Commela check of the result is
  optional.
- [x] **M6: Tests**: `Tests/OZOAD.Tests.ps1` (111 tests) and a stub
  ActiveDirectory module. They pass on PS 5.1 and 7.6, and PSScriptAnalyzer
  is clean. Done 2026-12-03.
- [x] **M7: Live check**: `Tests/OZOAD.Integration.Tests.ps1`, 28 of 28 pass
  on the OZO AD Lab under PS 5.1. It found and fixed the pipeline-binding bug
  (DECISIONS.md D5). Done 2026-12-03. A live PS 7 run is optional; the human
  installs PS 7 in the lab if it's wanted (D8).
- [x] **M9: Release readiness** (2026-12-07): notices, SECURITY.md and docs
  to the house standard (Commela; Lawra: clear with nits, fixed); Contesta's
  audit; test repairs (139 tests, D9).
- [x] **M7b: Live PowerShell 7 run** (2026-12-08): 29/29 on PS 7.6.10 in
  the rebuilt lab (D8).
- [ ] **M8: Release**: v1.1.0 is confirmed (D3). Contesta's unit rerun and
  the integration gate passed (2026-12-07/08); next merge-release, then the
  human code-signs and publishes.

## Plan variants

| Plan file | Status | Notes |
|---|---|---|
| none | | The work followed the review's "Recommended order of work" directly, at the human's request; no separate plan file. |
