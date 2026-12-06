# Maintainer process

How work on **the starter itself** (koniz-dev/flutter-starter) is tracked,
verified and shipped. It lives on this orphan `maintainers` branch, not on
`main`, because `main` is what an adopter receives from "Use this template",
and none of this belongs to their project. Read it together with `main`'s
`CLAUDE.md`, which describes the code (commands, tests, checks, conventions).

Paths below are relative to this branch. Commands are run from the main
checkout, with:

- `$M` = this worktree, `../flutter-starter-maintainers`
- `$E` = the evidence worktree, `../flutter-starter-evidence`

`scripts/install.sh` sets both up and points the main checkout's untracked
`CLAUDE.local.md` here, so a session loads this file automatically.

## Workflow

GitHub issues are the single source of truth. Full spec:
[`issue-workflow.md`](issue-workflow.md).

1. Labels are authoritative. Any Project board is a read-only mirror.
2. Taxonomy: `type:{bug,feature,task}` (native issue types are org-only and
   unavailable here), one `epic:*`, one `priority:P0..P3`, one `status:*`.
3. States, with every exit and the role that performs it:

   ```
   Backlog (no status label) --planner triage--> status:todo
   status:todo        --implementer claim-->     status:in-progress
   status:in-progress --implementer verifies-->  closed
   status:in-progress --implementer hands off--> status:needs-uat
   any state          --any role, + comment-->   status:blocked
   status:needs-uat   --planner sweep, human PASS--> closed
   status:needs-uat   --planner sweep, human FAIL--> status:todo
   status:blocked     --planner sweep, blocker gone--> status:todo
   status:in-progress --planner sweep, claim is stale--> status:todo
   ```

   No state is a one-way door. `status:blocked` and `status:needs-uat` are
   exited by the **planner** sweep (see `agents/planner.md`), which is
   why the planner runs even when the `status:todo` queue looks non-empty.
4. Exactly one state per open issue, and a `status:*` label is only ever
   **swapped** for another one - never stripped on its own, or the issue lands
   in invisible limbo. **Closing does not touch the label:** the last state
   stays on the closed issue as a record, so `gh issue list --state closed
   --label status:in-progress` is expected to return most closed issues. Always
   pass `--state open` when you mean the live queue. The one legitimate
   no-status issue is an untriaged Backlog issue, open or closed.
5. Every startable issue has a `## Acceptance criteria` section (exact heading)
   with observable steps. No criteria means not startable.
6. Take the top issue from the **Tiebreaker priority order** below - there is
   exactly one such order, and `issue-workflow.md` implements it rather
   than restating it. If the queue is empty, triage one Backlog issue in, then
   restart, but only within the authorized work batch (see Audits). An empty
   batch ends the run; it does not authorize a new audit or backlog sweep.
7. Claim by self-assigning and swapping the label, then **re-read the issue** -
   `--add-assignee` adds you alongside an existing assignee rather than failing,
   so this is the only way to know you won the race. If you lost, unassign and
   take the next issue.
8. Commits and PR bodies use `Refs koniz-dev/flutter-starter#N`. `Fixes`,
   `Closes`, and `Resolves` are banned: auto-closing on merge destroys the
   verification gate. It is checked by
   [`scripts/check_issue_refs.sh`](scripts/check_issue_refs.sh) as part of the
   G2 gate. No workflow on `main` runs it any more: an adopter's commits
   reference their own tracker (koniz-dev/flutter-starter#621). Run it before
   pushing: `$M/scripts/check_issue_refs.sh --range origin/main..HEAD`.
9. Ship via feature branch + PR (`CONTRIBUTING.md` naming, Conventional
   Commits), wait for the checks the PR actually gets (see "Which checks a PR
   gets" below), merge `--squash --delete-branch`. `main` is protected:
   Quality gate and the five Strip jobs are required status checks, enforced
   for admins too, so a direct push or a merge on a red PR is rejected. No
   review is required and the other checks (Docs check, Action pins, ...) are
   not required, so reading them is still the session's job.
10. Done means closed AND evidence-backed. One issue at a time.
11. **Dependabot PRs** (`chore(deps)` / `chore(ci)`, from `.github/dependabot.yml`
    on `main`) have no issue and their commits carry no `Refs`. They are
    handled like this, and the refs check is not relaxed for them:
    - **Merge only a PR that needs no code change.** A bump that breaks the
      build, needs regenerated code, or changes behaviour (a new enum value, a
      removed option) gets an issue; the work ships as an ordinary PR that
      `Refs` that issue, and the Dependabot PR is closed as superseded.
      Precedent: #679 split into #692-#694; #707 and #709 superseded by #708
      and #710.
    - **Checks:** the Quality gate and every Strip job green on the current
      head (`gh pr update-branch` first if `main` moved under it), plus the
      `security` phase - a dependency bump is a G3 risk surface - covering
      publisher and lockfile hash. A PR touching `android/` or a native plugin
      also gets `build.yml` dispatched on its branch (#680). The release
      jobs refuse to build without an API URL (#1215), so pass a throwaway
      one unless the repository variable is set:
      `gh workflow run build.yml --ref <branch> -f platform=android -f
      environment=staging -f ssl_pinning=off -f
      base_url=https://api.build-smoke.invalid`.
      Do not wait on `gh pr checks --watch`: Dependabot attaches its own
      `.github/dependabot.yml` status, which stays pending, so the watch
      never returns (#700). Poll until every other check has a conclusion.
    - **Squash message:** the maintainer writes the body, so it carries
      `Refs koniz-dev/flutter-starter#<N>` where `<N>` is the issue the bump
      belongs to, or else the Dependabot PR's own number (a PR is linkable
      under the same `#N`; it holds the changelog and the checks). Check it
      with `check_issue_refs.sh --body-file` before merging:

      ```bash
      printf 'Refs koniz-dev/flutter-starter#700\n' > /tmp/body.txt
      $M/scripts/check_issue_refs.sh --body-file /tmp/body.txt
      gh pr merge 700 --squash --delete-branch --body-file /tmp/body.txt
      ```

    - **No issue, no evidence directory.** The PR and its security comment are
      the record. A bump that needed an issue follows the normal G1-G4 path.
12. **Changelog and releases.** An adopter learns what changed from the
    starter's GitHub Releases, not from `main`: their copy of `main` carries
    only the `**Starter version:** vX.Y.Z` line at the top of
    `docs/guides/migration/upgrading-this-starter.md`.
    - Any merged change an adopter could notice (a moved file, a new
      dependency floor, a behaviour change, a new lint) gets an entry under
      `## [Unreleased]` in [`history/starter-changelog.md`](history/starter-changelog.md)
      in the same session that merges it. A **Breaking** entry says what the
      adopter has to change.
    - To release: rename `[Unreleased]` to `[X.Y.Z] - <date>` here, bump the
      marker on `main` through an ordinary PR, then run
      `$M/scripts/release_starter.sh vX.Y.Z --dry-run <commit>`, then the
      same without `--dry-run`. `<commit>` is the `main` commit the changelog
      section describes (default `origin/main`); pass it whenever `main` may
      move between writing the notes and publishing. The script refuses
      unless that commit is on `origin/main` and its marker and the changelog
      heading agree, and publishes the section as the release notes, tagged
      there.

**Canonical epic list:
[`scripts/bootstrap-issue-labels.sh`](scripts/bootstrap-issue-labels.sh)**
(`$M/scripts/bootstrap-issue-labels.sh --list-epics`). Never re-type the epic
list anywhere else - humans, sessions, and any issue-filing integration read it
from that script so the three cannot drift.

The same script also owns the **path -> epic** map:
`$M/scripts/bootstrap-issue-labels.sh --list-map` answers "which epic owns this
diff". Every tracked path maps to exactly one epic, enforced by
[`scripts/check_epic_coverage.dart`](scripts/check_epic_coverage.dart) in the G2
gate. If no epic fits a change, that is a taxonomy gap: file it,
do not force the nearest label - the parallelism rule below keys on that label.

## Acceptance verification

### Scope test: would an adopter notice?

This is a starter template, not an app that ships. A criterion proves the
**mechanism** is correct; it is not there to prove the *product* runs. So before
writing one, ask: **would an adopter notice if this were missing?** If answering
it needs a physical device, a custom CA, an Apple certificate, a reachable
backend or store credentials, that answer belongs to the adopter's app, not to
this repository - prove the mechanism at tier 1 or tier 2 here and hand the
residual over. Precedent: koniz-dev/flutter-starter#48, #59, #62 and #108 each
sat blocked for months of calendar time on exactly that (a real device, a custom
CA, an Apple cert, on-device storage inspection) after the mechanism had already
been proven, and all four closed with the residual assigned to the adopter.

Run `$M/scripts/run_acceptance.sh <issue-number>` from the main checkout. It
runs the format check, `flutter analyze`, `flutter test`, and the golden-tagged
acceptance tests, and tees every log and captured PNG straight into the
evidence worktree's `docs/verification/issue-<N>/` (`$E`, see Evidence
discipline). Nothing it writes lands in the main checkout.

Three tiers exist here:

- **Tier 1 - `flutter test`.** Unit and widget tests on the host VM. Widget
  tests pump real screens via [`test/helpers/pump_app.dart`](test/helpers/pump_app.dart)
  and assert against [`lib/core/constants/ui_keys.dart`](lib/core/constants/ui_keys.dart).
  This is the workhorse.
- **Tier 2 - acceptance goldens.** Tests under `test/acceptance/` tagged
  `golden`, using [`test/acceptance/acceptance_helpers.dart`](test/acceptance/acceptance_helpers.dart).
  [`dart_test.yaml`](dart_test.yaml) skips the `golden` tag by default, so CI,
  `.githooks/pre-push`, and plain `flutter test` ignore them; the acceptance
  runner opts in with `--run-skipped --tags golden`. Goldens are **evidence, not
  a CI gate** - a golden regression will not fail CI, by design.
- **Tier 3 - not drivable here.** Route to `status:needs-uat`.

## Evidence

### Evidence discipline

- Persist artifacts as **committed files** under `docs/verification/issue-<N>/`
  on the orphan **`evidence` branch**, never on `main`: `main` is what an
  adopter gets from "Use this template" (koniz-dev/flutter-starter#619). Keep a
  worktree of it at `$E` (`git worktree add ../flutter-starter-evidence
  origin/evidence`, recipe in that branch's README); `run_acceptance.sh` writes
  there directly. Add anything else the criteria need, commit, and push
  (`git -C $E push origin HEAD:refs/heads/evidence --no-verify`) **before** the
  closing comment, linking
  `https://github.com/koniz-dev/flutter-starter/blob/evidence/docs/verification/issue-<N>/<file>`.
  That branch has no Flutter project, so commit and push there with
  `--no-verify`. Terminal scrollback is not evidence.
- **Nothing on `main` points back here.** Code comments, docs and test names
  say *why* the code is the way it is; they never cite an issue
  (`koniz-dev/flutter-starter#N`, a bare `#N`, an issue URL) or the evidence
  branch. Those belong in commit messages and PR bodies. `check_deliverable.sh`
  fails on the cited forms (koniz-dev/flutter-starter#629).
- **Open every screenshot yourself** and confirm it shows the asserted behavior
  before writing PASS. A zero exit from `run_acceptance.sh` is an input, not a
  verdict; the script prints that reminder on success on purpose.
- **Never relay a subagent's PASS you have not inspected.** If a subagent says a
  screenshot proves something, open that screenshot. A subagent's confidence is
  not evidence and its context is not retrievable later.
- Name the artifact that proves each criterion, one row per criterion. "All
  criteria pass, see logs" is not a PASS summary.
- **Account for the standing goldens.** `run_acceptance.sh` copies every PNG
  under `test/acceptance/goldens/` into the evidence directory, so a non-visual
  issue still ships six screenshots that prove nothing about it. Do not cite
  them. Say so explicitly in the closing comment, backed by a checksum showing
  they are the repository's unchanged goldens:

  ```bash
  shasum -a 256 test/acceptance/goldens/*.png $E/docs/verification/issue-<N>/*.png \
    | sort | tee $E/docs/verification/issue-<N>/goldens-checksums.txt
  ```

  Matching pairs mean the run did not change them and no criterion rests on
  them. A mismatch is a golden regression and needs explaining, not ignoring.
- If a criterion cannot be driven, say which one and why, and route to
  `status:needs-uat` with the exact human steps and what PASS would look like.

## Loop Protocol

Four roles in [`agents/`](agents/) (linked into the checkout's `.claude/agents/` by `scripts/install.sh`): `planner`, `implementer`,
`qa`, `security`. Each role's `tools:` frontmatter scopes its write lane.

**Reviewer roles file issues, they do not fix them.** `qa` and `security` are
declared without `Edit` or `Write`; their output is a filed issue in Backlog.

Caveat, stated plainly: `tools:` gating is coarse. Withholding `Edit`/`Write`
removes the obvious path, but every role needs `Bash` to call `gh`, and `Bash`
can write files. The write lane is therefore enforced by instruction as much as
by capability. If a reviewer role ever edits code, that is a protocol violation
to be caught in review, not something the harness will block.

### Phase order

```
planner  ->  implementer  ->  review (pre-merge, surface-gated)  ->  merge
         ->  qa  ->  security (risk-gated)  ->  close or hand off
```

`security` runs only when the diff touches `lib/core/security/`,
`lib/core/storage/`, `lib/core/network/`, `.env*`, dependency versions, or
anything auth-related. Otherwise skip it.

#### Pre-merge review

A fix verified only against its own issue's criteria can still break the
next thing over. The 2026-10-30 audit traced about 7 of its 69 findings to
fixes merged in the cycle before it, among them a red `main`
(koniz-dev/flutter-starter#935) and a hook that failed every commit in a
monorepo (#936). All of them were visible in the diff. So before merging, a
PR whose diff touches any of these surfaces gets an adversarial review:

- the `security` risk surfaces above, plus `lib/features/auth/` and
  `lib/core/session/`;
- `.githooks/`, `scripts/`, `tool/`, `bricks/`, `.github/workflows/`,
  `fastlane/`.

The reviewer is a fresh subagent (`qa` or `general-purpose`, no worktree
isolation). Its brief holds the PR number, the issue and the diff, but **not
the implementer's own verdict**. It is asked what the change breaks beyond
its criteria: other callers and request shapes, other platforms and shells
(macOS bash 3.2, a monorepo, an adopter's repo rather than the template),
whether each new test fails without the fix, and anything a workflow that
does not run on PRs would catch only after merge.

What it finds gets one of two answers:

- **Fix it on the same branch** when it is a defect of this change.
- **File it** when it is pre-existing or outside the issue's scope.

The PR body names the review and its outcome. A docs-only diff is exempt.

#### Who invokes each phase

No role invokes another role - none of them can. The phase order is driven by
**the session that owns the loop**:

- **Orchestrated run** (a top-level session dispatching role subagents): that
  session is the owner. It dispatches `planner`, then `implementer`, then `qa`
  on the merged change, then `security` if G3 holds. It is also the only party
  that can see two implementers at once, so it enforces Parallelism. This is how
  `qa` came to file koniz-dev/flutter-starter#88 and #89.
- **Solo run** (one session working an issue end to end, no subagents): there is
  nobody to dispatch, so the implementer **performs the `qa` checklist itself**
  before closing, as the last step of G4. The checklist is in
  [`agents/implementer.md`](agents/implementer.md) ("Self-QA
  before closing") and is a copy of steps 2 and 3 of
  [`agents/qa.md`](agents/qa.md).

Self-QA is the weaker of the two - the same session that wrote the PASS is
auditing it. Prefer a separate `qa` pass on anything non-trivial. What is never
acceptable is skipping both and closing anyway.

### Gate table

What must be true before the next phase starts:

| Gate | Before entering | Must be true |
|---|---|---|
| G1 | implementer | Issue has a `## Acceptance criteria` section with observable steps; scope fits one `epic:*`; issue is `status:in-progress` and assigned to this session (re-read confirmed) |
| G1b | merge | The fix completion record below is present, including related docs and caller impact; the PR's checks are green; if the diff touches a pre-merge review surface, the review ran, its defects are fixed on the branch or filed, and the PR body says so |
| G2 | qa | Change is merged to `main`; commits carry `Refs owner/repo#N` and no `Fixes`/`Closes`/`Resolves` (`$M/scripts/check_issue_refs.sh`); `./scripts/dev/audit_template.sh` exits 0; `dart run $M/scripts/check_epic_coverage.dart` and `$M/scripts/check_deliverable.sh HEAD` exit 0 |
| G3 | security | G2 held and the diff touches a risk surface listed above |
| G4 | close | Every criterion has a named artifact under `docs/verification/issue-<N>/` on the `evidence` branch; every PNG was opened and inspected by the closing session; evidence is committed and pushed; a `qa` pass or the self-QA checklist has run, including the fix completion record |
| G5 | needs-uat | The blocking criterion is genuinely in tier 3; the comment states the human steps and what PASS means |

A gate that does not hold is not a judgment call. Stop and route.

**The one exception to G4: an issue whose premise is false.** A bug that does
not exist has nothing to verify, so demanding evidence would force a fabricated
PASS table. Close it `--reason "not planned"` with a comment showing *why* the
premise fails - the file and line that already behave correctly, or the command
whose output contradicts the report - and no `docs/verification/` directory.
That is the only close without evidence, and the comment is what makes it
auditable. Precedents: koniz-dev/flutter-starter#25 and #84.

### Escalation

- **QA failure returns to the implementer, not the planner.** QA files an issue
  and comments on the original; the implementer picks it up. The planner is only
  re-entered if the acceptance criteria themselves were wrong or unachievable.
- **Security finding** files a separate issue with `epic:core-security` and
  severity from Audits below, stating the concrete threat or exposure. Security
  wording alone does not make a P1. The reviewer never edits code.
- **Scope explosion** (change would span two epics): comment a proposed split,
  set `status:blocked`, unassign. Back to the planner.
- **Missing or unobservable criteria**: `status:blocked` with a comment naming
  what is missing. Back to the planner. Never guess the intent.
- **Lost claim race**: unassign, take the next issue, no comment needed.
- **Stale claim** (a session died holding `status:in-progress`): any role may
  release it - unassign, swap `status:in-progress` back to `status:todo`, and
  comment whether the work had already merged, so the next implementer does not
  redo it. Recipe: "Release a stale claim" in
  [`issue-workflow.md`](issue-workflow.md). Only release a claim you
  have reason to believe is dead; a live claim belongs to its holder.

### Fix completion

Every fix carries a short **Fix completion record** in the PR body and its
final evidence README. It is required by G1b and G4, not an optional follow-up:

| Field | Required content |
|---|---|
| Contract and impact | What observable behavior changes; affected direct callers, provider overrides, error paths and supported platforms. Record the search paths/symbols and the affected callers, or why none are affected. |
| Documentation | Search related README, API/Dartdoc, guides, examples and generated/golden counterparts. Update every affected instruction in the same PR. For no change, name the checked paths/symbols and explain why their instructions remain correct; bare “N/A” is insufficient. |
| Compatibility | Public signatures, defaults, persisted data, configuration, generated slices and copied recipes. An adopter-visible change gets a changelog entry in this session; a breaking change also needs migration instructions with the fix. |
| Regression verification | For a behavior bug, a focused test/reproducer fails on the old behavior and passes with the fix. Add adjacent cases relevant to the actual risk: failure/retry, overlap/disposal, session changes, rename/strip or platform/shell. Select applicable cases with reasons; do not mechanically require all cases for every fix. Documentation-only and other low-impact changes can use an executable doc check or a precise inspection instead of artificial tests. |
| Review and evidence | Actual commands, commit/tree, results, artifact links, independent review when surface-gated, and any unverified limit. Review correctness beyond the original acceptance criteria, within the impacted boundary. |

A regression or stale instruction **introduced by this fix** is part of the
same work: correct it before merge/closure. The owning issue stays open; split
only when required by the epic rule, link the child and keep the parent open
until the introduced defect is resolved. An unrelated pre-existing P2/P3 goes
to Backlog and does not enlarge the current batch. Confirmed P0/P1 findings are
reported immediately and handled within the bounded escalation below.

Run the required gates once per final source tree. Repeat the affected checks
when code/docs change or a failure leaves uncertainty; do not rerun an unchanged
full suite merely to obtain a second green result. Existing G2/post-merge
acceptance requirements remain in force; those are separate stages, not a new
audit. Read actual CI scope rather than equating a skipped job with a full test.

**Maintainer-only documentation:** edits confined to Markdown on this orphan
branch use a direct maintainer commit, issue references, document/link and
consistency checks, and evidence before closure. They do not change the template
and do not require a main PR, Flutter audit, acceptance goldens or a new release.
This exception does not cover main documentation, executable maintainer scripts,
or changes that weaken the existing application test/security gates.

### Audits

The quality target is **fit for the documented supported use, with verified
changes and bounded known risks**, not an empty repository-wide backlog or proof
that no undiscovered defect exists. Test counts and coverage are gate evidence;
they are not a claim of complete correctness.

#### Finding threshold and severity

File a finding only with a reproducible failing behavior or a concrete,
inspectable code/doc contradiction, expected behavior, supported conditions,
adopter impact and verification steps. Deduplicate first. Hypothetical concerns,
style preferences and “could be cleaner” are observations, not bug issues.
A copied instruction that fails is a real defect; a cosmetic typo is not P1.

| Priority | Threshold |
|---|---|
| P0 | Confirmed credential exposure/exploitable compromise in supported use, or imminent irreversible data loss requiring immediate containment. |
| P1 | A supported core flow is reproducibly blocked without a reasonable workaround; cross-session/user isolation fails; or a concrete reachable security/data-integrity failure requires a fix before release. Name the flow/threat and its conditions. |
| P2 | A reproducible defect with limited impact or a reasonable workaround, including a broken secondary flow or executable documentation recipe that does not meet P0/P1. |
| P3 | Minor documentation, usability or maintenance defects with no demonstrated failure of a supported core flow or security/data-integrity guarantee. |

Severity follows demonstrated impact, not the directory, the word “security”,
the existence of a test, or the desire to justify another audit. Real credential
exposure must never be downgraded to P2/P3. Vendor/device behavior outside the
shipped contract is recorded as a limit, not invented as a failed host test.

#### Scope and budget

Before a deep audit starts, record in its evidence README: baseline commit,
trigger, supported flows/invariants to inspect, included and excluded paths,
known issue IDs, and a wall-clock budget. Default budget: **90 minutes total
for audit/review work, at most three read-only lanes and two passes**. The second
pass is only a targeted recheck of P0/P1 fixes and their affected boundaries;
there is no automatic second repository-wide sweep. Time spent implementing
agreed fixes and running required gates is separate, and does not authorize
more discovery. A user can explicitly set a different scope or budget.

Freeze the **work batch** as the issue IDs selected after that initial pass
(or the IDs the user explicitly asked to fix). P0/P1 and defects introduced by
the current changes may be added with a recorded reason. Newly discovered,
unrelated P2/P3 findings are filed in Backlog, not automatically promoted to
`status:todo` or pulled into this batch. When told “continue”, continue the
existing batch; do not interpret it as a request for another broad audit.
An empty batch ends work even if unrelated backlog items remain.

P0/P1/P2 findings get separate issues. P3 findings go into one list issue per
audit, with `type:task`, `epic:docs` or `epic:tooling-ci` by majority and
`priority:P3`; each item has its location, evidence and observable criterion.
Use the exact `## Acceptance criteria` heading. Promote an item that becomes
substantial into its own linked issue. The historical individual P3 issues
remain valid; do not reopen or reorganize them just to follow this format.

#### Stop and reopen

A batch is complete when its agreed issues are verified/closed, required gates
pass on the final tree, each fix has its completion record and related docs,
and no known unresolved P0/P1 remains in scope. Lower-priority backlog can
remain. State the baseline, completed scope and residual risks, then **stop**.
Do not open another audit to prove that stopping was justified.

If the initial pass finds no P0/P1, there is no follow-up deep audit. If it
finds P0/P1, fix them and perform the one targeted second pass. If that pass
still exposes P0/P1, contain/report the remaining risk and propose a specifically
scoped next investigation for the user; do not silently begin a third pass or
claim the risk is resolved. Budget exhaustion also ends discovery with an
explicit incomplete scope and remaining risks; it is not a PASS and does not
cancel necessary containment or verification of fixes already in progress.

A new deep audit needs either an explicit user request or a documented material
risk change (new auth/session/storage/network behavior, a new executable tool,
a major SDK/dependency migration, or a real regression/security incident).
Start with the changed boundary. A version tag, release publication, docs-only
update, routine bug fix or the mere discovery of P2/P3 is **not** itself a
trigger. Release readiness checks existing gates, migration/docs and known
blockers; it does not restart a broad audit. Once a batch is complete, “continue”
alone is not authorization to reopen it; report completion and wait for new
scope.

### Tiebreaker priority order

**This list is the only definition of the order.** `issue-workflow.md`
implements it in its queue selector and does not restate it; nothing else may
paraphrase it. When two candidate issues compete:

1. `priority:P0` over anything else.
2. Unblocks another issue over standalone.
3. Lower `priority:*` number.
4. `type:bug` over `type:feature` over `type:task`.
5. Lower issue number (oldest first).

Levels 1, 3, 4 and 5 are mechanical and the selector sorts by them. Level 2 is
not - no label records "unblocks #N" - so the selector prints the ranked
candidates instead of picking blindly, and the session applies level 2 by
reading them.

### Parallelism

- **Never two implementers in the same `epic:*`.** Merge conflicts in a Clean
  Architecture slice are expensive and the loop cannot arbitrate them.
- One implementer per issue, one issue per implementer. Always.
- `qa` and `security` may run concurrently with each other on the same merged
  change - they only read and file.
- `qa` on issue A may run concurrently with `implementer` on issue B provided
  the epics differ.
- `planner` may run concurrently with anything; triage only writes labels and
  issue bodies.
- Only one session at a time may hold a `status:in-progress` claim on a given
  issue. The claim-then-re-read step in step 7 above is what enforces this.
