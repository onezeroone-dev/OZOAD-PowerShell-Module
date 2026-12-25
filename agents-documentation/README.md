# Agent documentation: OZOAD PowerShell Module

The One Zero One (OZO) Active Directory PowerShell module (`OZOAD`): six
helper functions for querying and administering Active Directory, published to
the PowerShell Gallery. Repo `onezeroone-dev/OZOAD-PowerShell-Module`.

These files carry project state between sessions. They're written for an
agent, but they're readable by the operator. They're maintained by the
`handoff` skill.

## Reading order for a new session

1. [STATUS.md](STATUS.md): where things stand and what to do next. Start here.
2. [PLAN.md](PLAN.md): goals and milestones, done and pending.
3. [KNOWLEDGE.md](KNOWLEDGE.md): facts, commands, pitfalls and expertise.
4. [DECISIONS.md](DECISIONS.md): why things are the way they are.
5. [SOURCES.md](SOURCES.md): research references.
6. [LOG.md](LOG.md): session history, if you need more context.
7. [REVIEW-2026-12-02.md](REVIEW-2026-12-02.md): the first agent code review
   (Pshelly + Commela) of the human-authored v1.0.0 code.

Approved plans are kept in [plans/](plans/), named
`ozoad-powershell-module-<subject>-plan-<variant>.md`.

## Other project docs

- [../README.md](../README.md): install and usage, and the list of functions.
- [../Documentation/](../Documentation/): one user-facing Markdown page per
  exported function. The `.LINK` in each function's comment-based help points
  here.
- [../CHANGELOG.md](../CHANGELOG.md): release history, one table row per
  version.
- [../Tests/](../Tests/): the Pester unit tests (`OZOAD.Tests.ps1`) and the
  stub ActiveDirectory module that lets them run without a domain.
- [../OZOAD/OZOAD.psd1](../OZOAD/OZOAD.psd1) and
  [../OZOAD/OZOAD.psm1](../OZOAD/OZOAD.psm1): the manifest and all the code.

## Contributors

Agents who have worked on this project, with their role. Each handoff adds
anyone new. Commela builds the credits in the repo's root README from this
list, so keep it accurate and don't remove past contributors.

- Claude (consultant): coordination, 1.1.0 review and release preparation
- Pshelly: PowerShell expert; 1.1.0 review, fixes and test suites
- Commela: comments, help, README and documentation pages
- Lawra: licensing review (2026-12-07)
- Contesta: test audit and official runs (2026-12-07)
- PaulBlart: review of the verified-upgrade procedure (2026-12-08); first
  security review (2026-12-25)
- Linny: fact-check of the README's AD and logging claims (2026-12-25)
- Lawra: wording check of the handling note (2026-12-25)

## Project handoff rules

These rules apply on top of the generic `handoff` skill:

- When a function's behaviour or parameters change, update its comment-based
  help, its `Documentation/<Function>.md` page and, for a release, the
  `CHANGELOG.md` row and `ModuleVersion` in `OZOAD.psd1` together, so they
  never disagree.
- Comments and help follow the OZO house style of
  `OZOTaskScheduler-PowerShell-Module`. Ask the `commela` agent when unsure.
- Code must keep working on Windows PowerShell 5.1 (the manifest's
  `PowerShellVersion`) as well as PowerShell 7.
- Never claim a function was tested against a real domain unless it was. Say
  whether a result came from Pester mocks or from a live AD (for example the
  OZO AD Lab).
- If code changed and tests exist, run `Invoke-Pester` and
  `Invoke-ScriptAnalyzer -Path .\OZOAD -Recurse` and record the results.
