# Security review of OZOAD 1.1.1 (2026-12-25)

Reviewer: PaulBlart (security). Read-only review of branch `development` at
`27b9c3f` (module code identical to the released and Gallery-published
1.1.1). No repo code was changed. First security review of this module.

Labels: **Verified** (shown by a probe or a read of real settings, with the
evidence given) · **Inferred** (reasoned from the code or documentation, not
proved here).

## Summary

- **No critical or high findings.** OZOAD is a thin wrapper that runs with
  the caller's own rights: it grants nothing, crosses no privilege boundary,
  writes no temp files, has no verbose or debug output and doesn't log. Its
  LDAP filters are all constants, and credentials are only ever
  `[PSCredential]`.
- **The real risk is what happens to the output.** `Get-OZOADBitLockerRecovery`
  returns recovery passwords as plain strings, and they're shown on the
  console by default. Verified in 5.1 and 7 with a fake password: it lands in
  transcripts, and once the caller pipes the output to `Format-Table` or
  `Export-Csv` with module logging on, in the PowerShell event logs, which
  any interactive user on the machine can read (S1, Medium).
- Bulk `Get-OZOADComputer`/`Get-OZOADUser` with the default `*` properties
  returns every attribute the caller can read, LAPS passwords included, and
  the help examples export to `C:\Temp`, which other local users can read and
  change (S2, S3, Low).
- **A README handling note is warranted** (see "For Commela"). Every fix
  that changes no behaviour is documentation; nothing in the code needs
  changing tonight.

## Scope and method

- **Read in full:** `OZOAD/OZOAD.psm1`, `OZOAD/OZOAD.psd1`, `README.md`,
  `SECURITY.md`, `CHANGELOG.md`, `.gitattributes`, `.gitignore`,
  `Documentation/Get-OZOADBitLockerRecovery.md`,
  `Documentation/Verified-Upgrade.md`, `agents-documentation/STATUS.md`,
  `KNOWLEDGE.md`, `DECISIONS.md`, the stub `ActiveDirectory.psm1`.
  **Sampled:** `REVIEW-2026-12-02.md` (first 150 lines), the other
  `Documentation/` pages (grep), `Tests/OZOAD.Integration.Tests.ps1` (grep
  for credentials, servers and paths). Orchestrator
  `knowledge/active-directory.md` (confidential attributes, auditing) and
  `knowledge/powershell-pitfalls.md` (logging and secrets entries).
- **Ran:**
  - Leak probe (`probe.ps1`, `probe2.ps1` in a scratch folder, now deleted):
    the real OZOAD 1.1.1 imported over a scratch copy of the stub
    ActiveDirectory module that returns fake objects, with a random fake
    recovery password `OZOSECFAKE-<8 hex>`. Windows PowerShell
    5.1.26100.10248 and PowerShell 7.6.11. Module logging was switched on
    per session (`LogPipelineExecutionDetails`); no policy was changed. The
    fake events stay in this host's `Windows PowerShell` and
    `PowerShellCore/Operational` logs (harmless markers; clearing needs
    elevation).
  - `wevtutil gl` for the PowerShell event channels' access lists.
  - `icacls C:\`.
  - PSScriptAnalyzer 1.25.0: `OZOAD/` all rules: 1 Information
    (`PSUseOutputTypeCorrectly`, :43, not security). `Tests/` security rules:
    2 `PSAvoidUsingConvertToSecureStringWithPlainText` (integration tests
    :51, :129, random throwaway lab passwords: false positive) and 8
    `PSAvoidUsingComputerNameHardcoded` (mock values: false positive).
  - `git log --all -p` grep for secrets: nothing but the fake test values.
  - `gh api` (read-only): repo security settings, private vulnerability
    reporting, rulesets, branch protection, immutable releases, Actions
    permissions, collaborators, org settings.
  - `Find-Module OZOAD` and `Find-Module ActiveDirectory` on the Gallery.
- **Couldn't run:** gitleaks, osv-scanner and Semgrep aren't installed (the
  module has no third-party dependencies to scan; history was grepped
  instead). No live AD: nothing about the real ActiveDirectory module's
  behaviour is Verified here (identity escaping, `-Properties *` returning
  confidential attributes, `ADObject.ToString()`).

### Threat model (short)

- **Worth protecting:** BitLocker recovery passwords (unlock a lost or
  stolen disk, bypassing TPM and PIN); LAPS passwords and other confidential
  attributes returned by `*`; users' personal data (names, email, phone,
  addresses); OU deletion protection.
- **Who:** another user of a shared admin host (jump host, RDS server,
  helpdesk PC); anyone who can read transcripts, CSV exports or collected
  event logs (a SIEM, a log share); someone holding a stolen laptop; an
  attacker who takes over the maintainer's GitHub account (supply chain).
- **Entry points:** the module's output and where callers send it;
  parameters (`-Identity` lists, files, `-SearchBase`, `-Server`); the
  GitHub repo and Gallery package.
- **Not an attacker path:** calling OZOAD itself. It runs as the caller and
  can do nothing the caller's AD rights don't already allow.

## Findings

| ID | Severity | Status | Where | Finding | Behaviour change for operators |
|---|---|---|---|---|---|
| S1 | Medium | Verified | `OZOAD/OZOAD.psm1:122-127` | Recovery passwords in plain text on the console, in transcripts, and in event logs readable by any interactive user once the output is piped on with module logging on | Docs note: **no**. Hiding `Password` from the default view: **yes** |
| S2 | Low | Inferred | `OZOAD/OZOAD.psm1:180, :244, :252, :308, :372, :380` | Default `*` returns every readable attribute, LAPS passwords included, in bulk | Docs note: **no**. Leaving secrets out of `*`: **yes** |
| S3 | Low | Verified (ACL) | `OZOAD/OZOAD.psm1:160, :288`; `Documentation/Get-OZOADComputer.md:43`; `Documentation/Get-OZOADUser.md:43` | Examples read input lists from and export CSV to `C:\Temp`, readable and writable by other local users | **no** (help and docs text) |
| S4 | Low | Inferred | `OZOAD/OZOAD.psm1:75`; `Documentation/Get-OZOADBitLockerRecovery.md:166` | No guidance on the narrow read right, so operators are likely to use Domain Admin or Full Control | **no** (docs) |
| S5 | Info | Inferred | `OZOAD/OZOAD.psm1:93, :219, :347, :564` | Identity and DN parameters go to the AD cmdlets; the filters are constants; no privilege boundary unless wrapped by JEA or a web tool | **no** (tests and docs) |
| S6 | Low | Verified (settings) | GitHub repo and org | `main` unprotected, no rulesets, org doesn't require 2FA, Actions allow all; the GitHub page is the trust anchor for Verified-Upgrade's thumbprints | **no** (repo settings; the human decides) |
| S7 | Info | Verified | module, manifest, Gallery | What's sound: credentials, error paths, streams, dependencies, disclosure policy | n/a |

## Details

### S1. Recovery passwords reach transcripts and readable event logs (Medium, Verified)

**Where.** `OZOAD/OZOAD.psm1:122-127`: each result is a `PSCustomObject`
with `Password = $recoveryObject."msFVE-RecoveryPassword"` (a plain
string), shown by default because the object has four properties (table
view).

**What the probe showed** (5.1 and 7 alike):

1. A `Start-Transcript` session that just displays the result records the
   password: True.
2. Verbose, debug, warning and information streams with `-Verbose -Debug`:
   0 records, no password.
3. A terminating error for a missing computer: text is
   `Cannot find an object with identity: 'MISSING'`, no password.
4. The result's text form is
   `@{Created=...; PasswordID=AAAA-BBBB; Password=OZOSECFAKE-...; ComputerName=PC1}`.
   Module logging records exactly this text for every pipeline
   `InputObject` binding (Orchestrator pitfall, Verified 2026-12-13).
5. With module logging on for `Microsoft.PowerShell.Utility`,
   `Get-OZOADBitLockerRecovery ... | Format-Table` wrote
   `ParameterBinding(Format-Table): name="InputObject"; value="@{Created=...; Password=OZOSECFAKE-...`
   to event 800 (`Windows PowerShell`, 5.1) and 4103
   (`PowerShellCore/Operational`, 7). `| Export-Csv` does the same.
6. With logging on only for OZOAD and ActiveDirectory and the result
   assigned to a variable: **0** events held the password. So OZOAD's own
   code doesn't leak it; its internal `Sort-Object`/`Where-Object` bind the
   AD objects, whose text form is the DN. (**Inferred** for real
   `ADObject`s, whose `ToString()` I believe returns the DN; the probe's
   fakes did that by construction.)

**Who can read those logs.** On this host the channel access list of
`Windows PowerShell`, `Microsoft-Windows-PowerShell/Operational` and
`PowerShellCore/Operational` is the same and grants `IU` (Interactive Users)
`0x3` (read and write), plus Event Log Readers `0x1`
(`wevtutil gl`, Verified). Any user logged on interactively, or over RDP,
can read them.

**Attack.** A helpdesk technician runs `Get-OZOADBitLockerRecovery` on a
shared jump host or RDS server where Group Policy turns on module logging
for `*` (a common hardening baseline) or system-wide transcription. They
look at the result with `| Format-Table` or export it. Another user of that
host reads the event log, or the transcript folder (often a network share).
They now hold recovery passwords, and anyone holding the matching laptop
(lost, stolen, or left on a desk) can unlock its disk, bypassing TPM and
PIN. Logs collected to a SIEM spread the passwords further.

**Likelihood and friction.** Needs a logging policy, a shared host, a
reader, and physical access to a device: not trivial, but realistic in an
enterprise, and the module exists to read these passwords in bulk.
Medium, not High, because OZOAD itself writes nothing and the caller already
holds the right to read the passwords.

**Fix.**
- **(a) Documentation (no behaviour change, recommended now):** the README
  handling note in "For Commela".
- **(b) Proposal for the human (behaviour change: yes):** hide `Password`
  from the default view only (for example a `PSTypeName` and a
  `DefaultDisplayPropertySet` of `ComputerName, Created, PasswordID`), so a
  plain call shows no password but `$r.Password`, `Select-Object *` and
  `Export-Csv` still work. This changes console output, so it's the human's
  call; it would not stop the logging in point 5, which binds the whole
  object. An opt-in switch (for example `-AsSecureString`) adds new
  behaviour without changing the default, but `SecureString` is weak
  protection on its own and nobody has asked for it: I don't recommend it
  unless the human wants it.
- Test (for (b), if chosen): a unit test that `Format-Table` output of a
  result doesn't contain the password, failing on 1.1.1.
- **Who:** Commela (a), Lawra checks; Pshelly (b), only if the human agrees.

### S2. Default `*` returns every readable attribute in bulk, secrets included (Low, Inferred)

**Where.** `Get-OZOADComputer` `-ComputerProperties` default `"*"`
(`:180`), all-computers query with `ResultSetSize = $null` (`:244`,
`:252`); the same in `Get-OZOADUser` (`:308`, `:372`, `:380`). Kept by the
human's decision D2 (backwards compatibility).

**Attack.** An administrator who holds LAPS read rights runs
`Get-OZOADComputer | Export-Csv \\fileserver\it\inventory.csv` for an
inventory. With legacy LAPS (`ms-Mcs-AdmPwd`) or Windows LAPS without
encryption (`msLAPS-Password`), the CSV holds every computer's local
administrator password, and the share's readers have them all.
`Get-OZOADUser` with `*` exports personal data (addresses, phone numbers,
employee IDs) and any passwords people have typed into `description` or
`info`. **Inferred:** that the real `Get-ADComputer -Properties *` returns
confidential attributes the caller has Control Access to (from memory; not
checked against live AD here).

**Likelihood and friction.** OZOAD adds nothing over
`Get-ADComputer -Filter * -Properties *`; it only makes the bulk path the
default. Low.

**Fix.**
- **Documentation (no behaviour change):** in the handling note, name the
  properties you need; `*` includes LAPS passwords and personal data.
- **Not recommended:** leaving known secret attributes out of `*` unless
  named. It changes output (behaviour change: yes), the list would never be
  complete, and it adds friction for little gain.
- **Who:** Commela.

### S3. Examples use `C:\Temp`, which other local users can read and change (Low, Verified for the ACL)

**Where.** Help examples at `OZOAD/OZOAD.psm1:160` and `:288`, and
`Documentation/Get-OZOADComputer.md:43` and `Documentation/Get-OZOADUser.md:43`:
read `C:\Temp\computers.txt` / `users.txt` and export
`C:\Temp\ozoADComputers.csv` / `ozoADUsers.csv`.

**Why.** `icacls C:\` on this host (a default Windows 11 install):
`BUILTIN\Users:(OI)(CI)(RX)` and
`NT AUTHORITY\Authenticated Users:(OI)(CI)(IO)(M)`. A folder created at the
root, such as `C:\Temp`, inherits both: every local user can read files in
it, and every authenticated user can change them.

**Attack.** On a shared admin host, another user reads the exported CSV
(names and email addresses in the example; whatever the operator chose in
practice), or edits the input list before a scheduled run so the next
export includes accounts of their choosing. Reads only, and only what the
operator could read: low impact.

**Fix.** Change the example paths to a private folder, for example
`"$env:USERPROFILE\Documents\computers.txt"` and the same for the CSV.
**Behaviour change: no** (comment-based help and Markdown only). The psm1
help change goes into the next signed release, so it waits for the human's
release, but it can be committed to `development` now. An optional test:
no example in help or `Documentation/` refers to `C:\Temp` (fails on
1.1.1). **Who:** Commela writes the wording (help and pages must match);
Pshelly adds the test if wanted.

### S4. No least-privilege guidance for reading recovery passwords (Low, Inferred)

**Where.** `OZOAD/OZOAD.psm1:75` (.NOTES) and
`Documentation/Get-OZOADBitLockerRecovery.md:166` say the caller needs
permission to read the confidential `msFVE-RecoveryPassword` attribute, but
not how to grant only that.

**Why it matters.** Per Orchestrator `knowledge/active-directory.md`
(Verified 2026-12-13 on the lab): the Delegation of Control Wizard and the
ACL editor can't grant Control Access on that attribute for
`msFVE-RecoveryInformation`; their only working option is Full control.
Operators who find that out will likely run the function as Domain Admin
or grant Full control, far more than reading one attribute needs. A
helpdesk account with Domain Admin is a much larger target than one with a
single read right.

**Fix (docs, behaviour change: no).** One or two sentences, with a link to
Microsoft's documentation, saying: grant Read Property and Control Access
on `msFVE-RecoveryPassword` for `msFVE-RecoveryInformation` objects on the
computers' OU to a helpdesk group (dsacls or `ActiveDirectoryAccessRule`
can, the GUI can't), rather than running as Domain Admin. Optionally: audit
reads of that attribute (event 4662 with a property-specific audit entry)
so each disclosure is traceable. Before writing the exact commands, check
them against the active-directory.md entries or the lab; don't copy them
from memory. **Who:** Commela, with Linny or Dinny checking the AD steps.

### S5. Identity and DN parameters; no injection boundary (Info, Inferred)

- **Verified by reading:** every `-Filter`/`-LDAPFilter` is a constant
  (`:107`, `:244`, `:246`, `:372`, `:374`, `:431`, `:493`, `:564`). Caller
  input reaches only `-Identity` (`:93`, `:219`, `:347`), `-SearchBase`
  (`:248`, `:376`, `:564`) and `-Server`. `SearchBase` at `:107` comes from
  AD itself.
- **Inferred, unverified:** the ActiveDirectory module escapes `-Identity`
  values when it builds its own LDAP filter, so `*` or `)(` in a name is
  treated literally. I believe so from experience; not checked here.
- **Why it's Info:** OZOAD runs as the caller, so a crafted name can only
  read what the caller could read anyway. It would matter if someone wraps
  OZOAD in a JEA endpoint or a web front end running as a privileged
  account. There, `-Server` would also let a low-privileged caller point
  the run-as account's authentication at a host they control (Inferred).
- **Fix (no behaviour change):** add integration cases for the next lab
  run: `Get-OZOADComputer -ComputerList "*"` and a name containing `)(`
  must fail as "not found", not return objects. Optionally, one line in the
  docs: if you expose OZOAD through JEA, don't expose `-Server` or
  `-SearchBase` unconstrained. **Who:** Pshelly (tests, run by Contesta in
  the lab when the human next approves a lab run).

### S6. Repo and account settings (Low, Verified for the settings)

**Read with `gh api` on 2026-12-25:**
- Good: secret scanning and push protection on; private vulnerability
  reporting on; immutable releases on; no workflows (`.github` absent), so
  no CI attack surface; one collaborator (the human, admin); the history
  holds no secrets (grep).
- Gaps: `main` has no branch protection and the repo has no rulesets; the
  org doesn't require 2FA (`two_factor_requirement_enabled: false`); the
  human's own 2FA status couldn't be read (the token's scope returns
  `null`); Actions are allowed with `allowed_actions: all` and no SHA
  pinning, though no workflow exists today.

**Why it matters more than usual here.** `Documentation/Verified-Upgrade.md`
tells people to copy the signing thumbprints "from this page on GitHub":
the GitHub page is the trust anchor. Anyone who takes over the
maintainer's GitHub account could change those thumbprints and the
procedure would then accept a module signed with their certificate. The
Gallery packages themselves are signed locally, so a GitHub takeover can't
publish or sign. Branch rules don't stop an admin account; 2FA (preferably
a passkey or security key) does.

**Fix (behaviour change for operators: no; the human decides).**
- Confirm 2FA on the human's GitHub account; consider turning on the org's
  2FA requirement (one member).
- A ruleset on `main` and `v*` tags blocking deletion and force-push
  (cheap; protects against mistakes and token misuse, not admin takeover).
- Set Actions to "disabled" or "allow selected actions" until a workflow is
  needed.

### S7. What's sound (Info, Verified)

- Credentials are `[PSCredential]` only, passed through a splat
  (`:10-44`), never written to output, errors or logs; no plain-text
  password parameter; PSScriptAnalyzer finds no security rule hits in
  `OZOAD/`.
- Error paths pass the AD cmdlet's error through (`:99`, `:103` etc.); the
  probe's error text held the identity only. Warnings (`:111`, `:117`) name
  the computer, not secrets.
- No `Write-Verbose`/`Write-Debug`, no temp files, no `Invoke-Expression`,
  no OZOLogger or event-log writes.
- `-ComputerFile`/`-UserFile` use `Get-Content -LiteralPath` (no wildcard
  expansion).
- 5.1 and 7 behaved identically in every probe step.
- Manifest: no `ScriptsToProcess`, `NestedModules` or format files;
  `RequiredModules = ActiveDirectory` with `ExternalModuleDependencies`.
  The Gallery's 1.1.1 lists **no** dependencies, and no package called
  `ActiveDirectory` exists on the Gallery (`Find-Module`, 2026-12-25), so
  installing OZOAD can't pull a squatted `ActiveDirectory`. If one appears
  later, `ExternalModuleDependencies` still keeps PowerShellGet from
  fetching it (Inferred for PSResourceGet).
- Signing: the released `.psd1` and `.psm1` are signed by the Sectigo
  certificate `19427FB7...529D` (STATUS, checked 2026-12-08; not re-checked
  here). `SECURITY.md` is clear and points to private reporting.
- `debug.log` in the repo root is a Chromium crash-handler log, ignored and
  never committed: not a concern.

## Accepted and out of scope

- **Accepted by the human (D2), not reopened:** `Set-OZOADPad` uses
  `ConfirmImpact='Medium'` and accepts a domain-root DN, so
  `-Disable` on the root removes deletion protection from every OU without
  a prompt. It needs rights to change OU access lists, which only
  administrators hold; it's a safety feature, not a security boundary.
- **Accepted (D2):** default properties stay `*` (see S2 for the docs-only
  mitigation).
- **Out of scope:** `Documentation/Verified-Upgrade.md` was only sampled
  (it's shared across the OZO modules and was reviewed with them); live AD
  behaviour; the human's publishing machine and Gallery API key handling
  (OZO-Publish-PowerShell).

## For Commela

A README section, "Handling the output" (or similar), placed after
"Getting started", plus a one-line pointer from the Notes of
`Documentation/Get-OZOADBitLockerRecovery.md`, `Get-OZOADComputer.md` and
`Get-OZOADUser.md`. It should cover, briefly and without alarm:

1. **Recovery passwords are secrets.** `Get-OZOADBitLockerRecovery` shows
   them in plain text. Anyone holding one and the computer can unlock its
   disk.
2. **Where they can end up:** PowerShell transcripts (including
   transcription turned on by Group Policy); the PowerShell event logs when
   module logging is on: piping the results to another command such as
   `Format-Table`, `Export-Csv` or `Where-Object` records them there, and on
   Windows any user who signs in to that computer can read those logs;
   files you export; the clipboard and chat or ticket systems. Prefer
   `Select-Object` on the one password you need, on a computer only you
   use, and don't export recovery passwords to shared folders. (Don't
   claim `Select-Object` avoids logging: it's a pipeline command too. The
   safe advice is "where", not "how".)
3. **After giving a recovery password to someone, treat it as used:**
   rotate it on the computer and back up the new one to AD. Commela: say
   this in general terms, or check the exact `manage-bde` steps with Linny
   or Dinny; don't write commands from memory.
4. **Bulk computer and user queries:** with no properties named, the
   functions return every attribute you can read, which can include LAPS
   administrator passwords and personal data. Name the properties you need,
   especially before `Export-Csv`.
5. **Save input lists and exports in a folder only you can read**, not
   `C:\Temp` or another folder at the root of a drive (other users of the
   computer can read and change files there). And fix the four `C:\Temp`
   examples (S3); help (`OZOAD.psm1:160`, `:288`) and pages must match.
6. **Least privilege** (S4): grant a helpdesk group the right to read
   `msFVE-RecoveryPassword` only, rather than running as Domain Admin; the
   Delegation of Control Wizard can't, dsacls can. Optionally mention
   auditing reads. Get the exact steps checked (Linny or Dinny, or the
   lab) before publishing them.

Keep it short; this is a handling note, not a policy. Public text names no
teammates.

## For Lawra

- Check the handling note's wording: it mustn't promise protection, and it
  touches personal data (S2) and possibly breach obligations if recovery
  passwords or personal data leak from an export.
- Confirm whether the EU Cyber Resilience Act applies to OZOAD (free,
  GPL-2.0-only, published by one person without monetisation; my
  understanding, unverified, is that non-commercial open source is outside
  its scope). `SECURITY.md` already gives a private reporting route.

## For the human

1. **S1 (b), behaviour change:** hide `Password` from the default console
   view of `Get-OZOADBitLockerRecovery` (scripts and exports still get it)?
   My view: worth considering for a 1.2.0, but the docs note matters more,
   because the logging leak happens either way once the output is piped.
2. **S6, account and repo settings:** confirm 2FA on your GitHub account
   (a passkey or security key is best), since the Verified-Upgrade page on
   GitHub is what people trust for the signing thumbprints; consider the
   org's 2FA requirement, a ruleset on `main` and `v*` tags, and turning
   Actions off until a workflow exists.
3. **Lab:** the S5 injection test cases need a lab run; not part of
   tonight's job.
4. The probe left a few harmless events with fake `OZOSECFAKE-...` values in
   this workstation's `Windows PowerShell` and `PowerShellCore/Operational`
   logs. Clearing them needs elevation; they can stay.
