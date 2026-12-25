# Decisions

Append-only. Newest at the bottom. To change a decision, add a new entry that
supersedes the old one, and note that in the old entry.

## D1: Review before changing code (2026-12-02)

- **Decision:** Start the "raise the bar" work with a read-only review by the
  `pshelly` and `commela` agents and record it in
  [REVIEW-2026-12-02.md](REVIEW-2026-12-02.md). No code changes until the human
  has triaged the findings.
- **Alternatives:** Fix issues as they're found.
- **Why:** The module is published on the PowerShell Gallery, so some fixes
  (parameter types, output shape) could break existing callers. The human
  should choose what changes and whether it's a major version.
- **Revisit if:** The human asks for fixes to go straight in.

## D2: Fix every finding without breaking v1.0.0 callers (2026-12-03)

- **Decision:** The human accepted the review, the singular renames
  (old names as aliases) and the change to `[String[]]` list parameters. The
  human's rule: "it's always critical to preserve backwards compatibility". So
  every fix keeps v1.0.0 behaviour by default:
  - A name that can't be found still stops `Get-OZOADComputer`,
    `Get-OZOADUser` and `Get-OZOADBitLockerRecovery` with a terminating error,
    so a caller's `try`/`catch` still works. Continuing past bad names is an
    opt-in switch, `-ContinueOnError`.
  - `Set-OZOADPad` uses `ConfirmImpact='Medium'`, so it never prompts by
    default (with `'High'`, it would prompt and break unattended scripts). It
    still outputs nothing by default; per-OU results need the new `-PassThru`.
    It still accepts a domain-root DN.
  - The default properties stay `*`. The selected output columns are exactly
    the ones requested; identity columns aren't added. The docs examples now
    include `Name` or `SamAccountName` instead.
  - `-ComputerFile ""` and an empty `-ComputerList` still mean "return all".
  - Output gains properties only by adding them:
    `Get-OZOADBitLockerRecovery` adds `ComputerName` after the three v1.0.0
    properties.
- **Alternatives:** Pshelly's proposals: per-name errors non-terminating by
  default, `ConfirmImpact='High'`, always emitting result objects, and adding
  identity columns. Each of these changes default behaviour.
- **Why:** The module is on the Gallery, and the human requires backwards
  compatibility. Tests in `Tests/OZOAD.Tests.ps1` pin each of these choices.
- **Revisit if:** The human agrees to a major version with breaking changes.

## D3: Version 1.1.0 (2026-12-03; accepted by the human the same day)

- **Decision:** Release as 1.1.0. The human accepted this on 2026-12-03.
- **Alternatives:** 1.2.0 (the human's first instinct) and 2.0.0.
- **Why:**
  - SemVer bumps MAJOR for *any* incompatible API change, however small, not
    only for a change that makes users relearn the module. Here every change
    is compatible by design (D2), so MINOR is right.
  - SemVer increments MINOR by one. The Gallery shows only 1.0.0 published
    (checked 2026-12-03), so the next minor is 1.1.0; 1.2.0 would skip a
    number.
  - Fixing C2 changes observable output (separate objects instead of one
    array). SemVer treats fixing incorrect behaviour as a bug fix, not a
    break.
  - The one arguable break is `RequiredModules`: import now fails without
    RSAT.
- **Revisit if:** The human prefers 1.2.0, or drops or keeps `RequiredModules`.

## D4: Test approach: Pester 6 with a stub ActiveDirectory module (2026-12-03)

- **Decision:** Unit tests (`Tests/OZOAD.Tests.ps1`) mock every AD cmdlet.
  When the real module is absent, `Tests/Stubs/ActiveDirectory` is put first
  on `PSModulePath`. That lets `RequiredModules` resolve and gives Pester
  commands to mock.
- **Alternatives:** Stub functions defined globally before import. That
  doesn't work once `RequiredModules` is set, because import needs a module
  named ActiveDirectory.
- **Why:** The tests run on any development machine, and they also test the
  manifest.
- **Revisit if:** The stubs drift from the real cmdlets' parameters. Live
  integration tests (STATUS next steps) are the check.
- **Superseded in part by D7:** the stub module is now *always* used, not
  only when the real module is absent.

## D5: Pipeline binding that works with real AD objects (2026-12-03)

- **Decision:**
  - `Set-OZOADPad -OrganizationalUnitDN` gets `ValueFromPipeline=$true` as
    well as binding by property name.
  - `Get-OZOADBitLockerRecovery -ComputerName` goes back to `[String]` (its
    v1.0.0 type) instead of the `[String[]]` introduced earlier that day.
    Several computers are still handled through the pipeline.
- **Alternatives:**
  - An `[Object]` parameter with manual unwrapping.
  - A custom argument-transformation attribute.
  - Keeping `[String[]]`.
- **Why:** AD objects report every property name, with an empty value when
  the property doesn't exist (KNOWLEDGE.md, "Pitfalls"). Binding by value
  falls back to the object's DN for a `[String]`, but a `[String[]]` fails
  hard on the empty array. Tested on the lab: AD objects, `Select-Object`
  output and plain strings all bind. Going back to `[String]` also matches
  v1.0.0 exactly.
- **Revisit if:** Callers need `-ComputerName a,b` as a parameter rather than
  through the pipeline.

## D6: Keep RequiredModules = ActiveDirectory (2026-12-03)

- **Decision:** Keep `RequiredModules = @('ActiveDirectory')`. This is the
  human's call: almost every function relies on ActiveDirectory cmdlets.
- **Alternatives:** Dropping it, so the module imports anywhere, as v1.0.0
  did.
- **Why:** Failing at import with a clear message is better than every
  function failing later.
- **Revisit if:** A function that doesn't need AD is added.

## D7: Unit tests always use the stub ActiveDirectory module (2026-12-03)

- **Decision:** `Tests/OZOAD.Tests.ps1` unloads any real ActiveDirectory
  module and always imports `Tests/Stubs/ActiveDirectory`, even where RSAT is
  installed.
- **Alternatives:** Mock the real cmdlets when they're present (the previous
  approach, D4).
- **Why:** The real cmdlets convert `-Identity` to AD objects, which changes
  how the mock filters behave. With the stub, binding and results are the
  same on every machine. Real behaviour is covered by
  `Tests/OZOAD.Integration.Tests.ps1`.
- **Revisit if:** The stub's parameters drift from the real cmdlets. The
  integration tests would catch that.

## D8: Lab knowledge lives in Orchestrator; the human owns the lab (2026-12-03)

- **Decision:**
  - Everything about using the OZO AD Lab is documented once, in
    `~/Git/Orchestrator/claude/labs/ozo-ad-lab.md`, with a pointer from the
    global `CLAUDE.md`. That covers access, credentials, the cold-start
    checklist, pitfalls, expiry, and the fact that it exists only on host
    `ZA-XPS-8940`. This repo keeps only OZOAD-specific test recipes.
  - The human rebuilds the lab and installs any extra software in it. The
    consultant doesn't rebuild, rearm or extend the evaluations.
  - A live PowerShell 7 run isn't critical. If one is needed, ask the human
    to install PowerShell 7 in the lab.
- **Alternatives:**
  - Keeping the lab details in this repo's KNOWLEDGE.md.
  - The consultant rebuilding the lab or rearming the evaluations.
  - A settings permission rule so the consultant could install software in
    the VMs.
- **Why:**
  - The lab is useful to other Windows and PowerShell projects.
  - The human prefers frequent wipe-and-refresh to extending a lab ("labs get
    used and abused").
  - The human is an active collaborator and is happy to handle installs.
- **Revisit if:** The human asks the consultant to manage the lab.

## D9: Fix the hollow tests before releasing 1.1.0 (2026-12-07)

- **Decision (the human):** Contesta rated the suite "Green but hollow"
  (no code defects); fix the tests before releasing, with no module code
  changes. Run the integration set again once the rebuilt AD lab is ready,
  asking the human first.
- **Alternatives:** release 1.1.0 now and fix the tests in 1.1.1.
- **Why:** the testing standard: a test that can't fail proves nothing,
  and two backwards-compatibility promises (D2) had no test.

## D10: Security review: documentation fixes now, behaviour changes to the human (2026-12-25)

- **Decision (consultant, overnight, under the human's standing rules for the
  sweep):** PaulBlart's first review
  ([SECURITY-REVIEW-2026-12-25.md](SECURITY-REVIEW-2026-12-25.md)) found no
  critical or high. Fixed without behaviour change: S1 (Medium, recovery
  passwords reach transcripts and PowerShell logs) and S2-S4 by a README
  "Handling the output" section, doc-page and help `.NOTES` pointers, and help
  examples moved from `C:\Temp` to `$HOME` (Commela; Lawra and Linny checked;
  help text only, no code); S3 regression test and S5 injection cases (lab
  only, never run) by Pshelly.
- **Not done, for the human:** S1 (b) hide `Password` from the default view
  (changes output); S6 repo settings (2FA, rulesets, Actions).
- **Alternatives:** leave the handling advice to the BitLocker page only;
  change default properties from `*` (D2 already declined).
- **Revisit:** when the human decides S1 (b), or if OZOAD ever runs behind a
  privilege boundary (JEA, a web tool): then S5 becomes a real boundary.
