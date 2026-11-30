# Issue 1430 verification

PR: https://github.com/koniz-dev/flutter-starter/pull/1431

Reviewed/tested head: `39054dc00911be5df4b4c1c5d52275435a0c14a5`.
Merged main: `5b25ce3ed757ff76a57e0b4c0010a4646f826b72`.
Their trees are identical (`provenance.json`).

The original dispatch never reached Patrol: inaccessible KVM caused the action
to select software CPU emulation, which emulator 37.3.10.0 refused. The fixed
workflow enables KVM device permissions, waits for udev to apply them, checks
access and disables the software fallback.

| Acceptance criterion | Verdict | Named evidence |
|---|---|---|
| 1. Enable KVM before emulator startup; fail actionably when unavailable. | PASS | `before.log` captures the original causal error. `focused.log` executes the actual workflow preflight on a host without KVM and observes the intended error/exit 1 before privilege changes. `native-jobs.json` records the successful KVM step; `kvm.log` records acceleration enabled and emulator boot completion. |
| 2. Dispatch runs the backend-free native target and every collected test succeeds. | PASS | `e2e.log` contains downloaded Patrol output from run 46437327650: usable-login and auth-to-home tests, Total: 2 / Successful: 2 / Failed: 0 / Skipped: 0. The summary guard was rerun against the downloaded artifact. `native-jobs.json` binds the run to the reviewed head. |
| 3. Preserve strict summary rejection and pass workflow/local/PR gates. | PASS | `focused.log`: 11 summary-guard regressions pass, including empty/failed/skipped sets. `pins.log`: all 58 pins match release tags. `action-jobs.json`, `pr-checks.json`, `ci-jobs.json` and `strip-jobs.json`: all 8 PR checks pass; Quality and Strip executed the full checks rather than the docs-only skip. `audit.log`, `format.log`, `analyze.log`, `tests.log`: local and postmerge gates. |

Local audit: 4,979 tests passed / 14 existing skips, Flutter 3.47.0 /Dart 3.13.0.
Codegen was omitted locally because no annotated source changed; CI checked it.
The duplicate pre-push suite was omitted only after the completed audit; the
normal pre-commit hook also passed on the reviewed tree (`commit.log`).

CI Quality: 4,978 passed / 16 skipped, Flutter 3.50.1, seed 3215547065,
97.24% total line coverage against the 94% floor, generated code unchanged and
tracked tree clean. CI adds a coverage-import helper test; its two extra skips
are existing XML parse tests because xmllint is absent (`ci-skips.log`). The
other 14 skips are the existing golden suites and define-specific tests. These
host skips are separate from native Patrol, which executed both tests with 0
skips. Five strip variants passed analysis and their suites (`strip-results.log`).

Independent review found a race between triggering udev and immediately checking
permissions. Adding `--settle` resolved it; final-head review found no remaining
actionable defects (`review.log`). The implementation follows the [emulator action KVM setup](https://github.com/ReactiveCircus/android-emulator-runner#running-hardware-accelerated-emulators-on-linux-runners) and the [udevadm trigger completion barrier](https://www.freedesktop.org/software/systemd/man/latest/udevadm.html#--settle). The device rule applies to the ephemeral
hosted runner. Workflow token permissions and application credential handling
are unchanged. Public logs contain no production credential; native auth uses
the demo path visible in the artifact.

Postmerge acceptance passed format, analyze and 4,979 tests / 14 skips (exit 0).
Root self-QA completed: each criterion has named inspected evidence, metadata
heads and source trees match, all gate verdicts are successful, status remains
in-progress, credential-signature scan is clear and no PNGs were copied.
The separate security phase is not triggered by this workflow-only diff: it
changes no application auth, network, storage, security, dependency or deploy
credential surface. The independent workflow review covered the ephemeral
runner KVM permissions; evidence logs were reviewed for credentials. No golden layer ran (`--no-goldens`), no standing PNGs were
copied and no criterion depends on a screenshot. Native proof here covers the
existing two-test target; expanded lifecycle/task proof belongs to issue 1422.

The adopter-facing changelog was committed and pushed on maintainers as
`1c3df6f9e42` in this session.
