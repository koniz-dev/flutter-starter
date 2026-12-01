# Issue 1422 verification

PR: https://github.com/koniz-dev/flutter-starter/pull/1429

Reviewed/native-tested head: `bebba6c968a3b517d42f482beca3e99c9c646e3f`.
Merged main: `3033df4e7823094bb5cf7f5c51f10475a90f17da`.
Their source trees match exactly (`provenance.json`).

The target now registers three native flows. Its shared harness unmounts the
root, disposes the provider container, reloads native preferences and boots a
new production container. This is an in-process persisted boot boundary;
Patrol remains in the native process. It is not evidence of killing and
relaunching the OS process. The native run uses the real preference/secure
backends and the backend-free demo sign-in path.

| Acceptance criterion | Verdict | Named evidence |
|---|---|---|
| 1. Login/logout/login and task create/edit/toggle/delete with visible persisted outcomes. | PASS | `native-patrol.log` retains the complete downloaded artifact: session lifecycle plus task CRUD across repeated app boots, including both task iterations. The executed assertions in `integration_test/tasks_scenario.dart` check edited title, description and completion after a boot, then absence after deletion and another boot. `e2e-summary.log` identifies every successful flow. |
| 2. Restore a persisted session and keep a logged-out session signed out. | PASS | `native-patrol.log`: restored-session/persisted-logout flow succeeds, including sign-in again. `ci-e2e-harness.log` records the final host regression passing on the same head; that test checks fresh container identity, disposal, native-cache reload, restored user, logout completion and runner-handler preservation. |
| 3. Clean-install/rerun determinism and strict zero/failure/skip rejection. | PASS | `e2e-summary.log`: both Task persistence iteration 1 and iteration 2 execute in one installation; Total: 3 / Successful: 3 / Failed: 0 / Skipped: 0. `guard-regression.log`: all 11 summary rejection regressions pass. The guard was also rerun successfully on the downloaded artifact. |
| 4. Strip tasks-only references while keeping every variant valid. | PASS | `focused.log` exercises the real task-strip fixture. `strip-results.log` and `strip-jobs.json` record analysis plus suites for all five variants, including the final harness regression in each; task removal deletes its scenario and installs the common session target. |
| 5. Dispatch Android on the implementation branch; every added flow runs without production credentials. | PASS | `native-jobs.json` binds successful run 46538558637 to the reviewed head. `native-patrol.log` names all three executed flows and demo-fill actions. `native-runtime.log` records accelerated emulator startup and the successful summary guard. |

The initial native attempt failed before Patrol because the existing workflow
could not access KVM. That separate infrastructure defect was fixed and
verified in issue 1430 before this branch was rebased and dispatched again.
The successful run above uses that fix; no PASS rests on the failed attempt.

Local final audit: 4,981 passed / 14 existing skips, Flutter 3.47.0 /Dart 3.13.0.
No annotated sources changed, so local codegen was omitted; CI checked generated
code. The duplicate pre-push suite was omitted only after the completed audit
of the same tree. Normal pre-commit checks also passed (`commit.log`).

CI Quality: 4,980 passed / 16 skipped, Flutter 3.50.1, seed 616560041,
97.24% total line coverage against the 94% floor and a clean tracked tree.
CI adds the coverage-import helper test. Its two additional host skips are the
existing XML parse tests without xmllint; the other 14 are configured golden
suites and define-specific tests (`ci-skips.log`). Native Patrol has 0 skips.
All seven PR checks passed; Quality and the five Strip jobs executed full work.

Independent review found that waiting for login visibility could return before
native logout cleanup finished. The helper now waits for the login button to
become enabled. A held-logout regression exercises the real helper across a
disabled-login frame. Restoring the original visibility-only wait fails it
(`logout-mutation.log`). Earlier no-op restart and omitted reload mutations
also fail their lifecycle assertions (`mutation-summary.log`, with context in `before.log`); those expected failures
demonstrate regression strength and are not failed final gates. The final
rebased head was independently reviewed with no remaining findings. Root also
confirmed range-diff parity with the prior reviewed implementation (`review.log`).

Security scope review: native tests use production composition and storage
adapters, while only the host regression substitutes a synthetic remote auth
source/platform channels. No production token, API or store credential is a
prerequisite. Runner error handlers remain authoritative after bootstrap, and
logout completion precedes disposal. The strip tool removes a fixed task-only
path inside its validated root. Evidence logs are reviewed before publication.
This proves these test mechanisms; it does not verify a production backend,
physical-device RASP or store deployment.

Postmerge acceptance passed format, analyze and 4,981 tests / 14 skips (exit 0).
Root self-QA completed: all five criteria have named inspected artifacts, every
run is bound to the reviewed head, source trees match, final tracked status is
clean, and native output retains both iterations and the 3/3 verdict. The auth
test/strip-tool security scope review and credential-signature scan found no
production credential or security regression. Evidence publication follows this
check; closure follows successful publication. This nonvisual verification uses `--no-goldens`: no standing
PNG is copied and no criterion depends on a screenshot.

The adopter-facing changelog was committed and pushed on maintainers as
`893921aa1ee` in this session.
