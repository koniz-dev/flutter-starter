# Issue 1419 verification

Issue: https://github.com/koniz-dev/flutter-starter/issues/1419

Merged PR: https://github.com/koniz-dev/flutter-starter/pull/1427

Merged commit: `fb4ac949338f29dfc7472c46defb64ac60f5ad83`.

Login accepts every non-empty password unchanged and delegates account validity to the backend. Registration retains its existing eight-character minimum.

## Acceptance criteria

| Criterion | Result | Named evidence |
| --- | --- | --- |
| 1. Short passwords reach LoginUseCase exactly, including whitespace | PASS | `focused-tests.log`: four passing cases for `x`, `short`, ` x ` and one space; the tests verify exact arguments and one call. `regression-before.log` shows all four fail with the original validator. |
| 2. Empty input prevents a call; rejected short passwords render localized backend errors | PASS | `focused-tests.log`: empty-password validation with `verifyNever`, plus real-repository rejection tests in English and Vietnamese. Both short-password rejection cases fail before the fix in `regression-before.log`. |
| 3. Registration retains its minimum and prevents the register call | PASS | `focused-tests.log`: registration's short-password test asserts both the minimum-length message and `verifyNever`. |
| 4. Onboarding distinguishes login from registration | PASS | `onboarding-policy.md` is the exact merged-source paragraph; source identity is recorded in `provenance.json`. |
| 5. Focused tests, analyzer and local/PR gates pass | PASS | `focused-tests.log` (29 passed); `local-audit.log` (4,979 passed, 14 skipped); post-merge `format.log`, `analyze.log`, `tests.log` (4,979 passed, 14 skipped, exit 0); `pr-checks.json` (all seven actual PR checks successful); `ci-quality.log` (97.24% coverage against 94%). |

## Verification and provenance

- Ran the six regressions against the original validator before the production change: six expected failures, then 29 focused passes after the change.
- Ran `AUDIT_SKIP_CODEGEN=1 ./scripts/dev/audit_template.sh --reporter expanded --timeout=5m` before pushing. No annotated source changed. CI separately passed its generated-code check.
- Ran the normal local pre-commit checks (`commit-checks.log`). The duplicate pre-push host test invocation was omitted after the successful full audit of the same committed tree.
- Every PR check passed at reviewed head `aad21ce3587987f3688b864af77b91c5d360136a`. Local validation used Flutter 3.47.0 / Dart 3.13.0; CI used Flutter 3.50.1.
- `provenance.json` records identical Git trees for that reviewed head and the squash-merged source. `pr.json` records the merge.
- Ran the maintainer acceptance harness after merge: `run_acceptance.sh 1419 --no-goldens`. Its format, analyzer and full host suite all passed.
- `issue-refs.log`, `deliverable.log` and `epic-coverage.log` record the post-merge repository gates.
- Independent pre-merge review found no actionable findings (`premerge-review.md`). The implementing session performed post-merge self-QA and security assessment (`security-review.md`); this is not a separate post-merge QA agent verdict.

## Self-QA

Each criterion above has a named artifact. Inspected the artifacts' relevant assertions, expected pre-fix failures and final command results. Full passing logs are shortened with explicit omission markers; the CI run links preserve the remote checks. The post-merge source remains clean.

No golden layer ran and no standing PNG was copied into this directory. No criterion rests on a screenshot. No criterion requires human UAT for the starter mechanism. The issue retains its single `status:in-progress` label when closed, per the maintainer lifecycle.
