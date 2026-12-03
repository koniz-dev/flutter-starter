# Issue 1424 — tested SDK and independent compatibility

Issue: https://github.com/koniz-dev/flutter-starter/issues/1424
PR: https://github.com/koniz-dev/flutter-starter/pull/1438
Reviewed head: f04a4e3a6817446da8c0c8b1833d795c44ae2523
Merge: 336fc24552f58ca2374b1126c3481c2c4049762f
Identical source tree: 87cb543774b7557ec66e7f9b2f9a097d9763fa60 (`provenance.json`).

| Acceptance criterion | Verdict | Evidence |
|---|---|---|
| 1. One explicit tested SDK satisfying the current package and lock | PASS | `version-source.txt`, `sdk-check.log`, `sdk-focused.log`, `audit.log`, `ci-quality-final-summary.log`: shared source3.50.1; setup reads, installs and verifies it; dependency resolution/codegen/analyzer/full test gates leave tracked files unchanged. |
| 2. Separate scheduled/manual latest-stable compatibility | PASS | `compatibility-workflow.txt`, `canary-jobs.json`, `canary-summary.log`: weekly/manual only, template-only schedule, separate name and no replacement of Quality gate. Actual postmerge run46999724161 SUCCESS, including host gate and Android debug build. Floating stable resolved3.50.1 in this run. |
| 3. Discoverable version source and upgrade procedure | PASS | `sdk-policy.txt`, `docs.log`: exact source, local isolated SDK/PATH, lock/codegen/native review and full pinned validation plus actual canary outcome. Docs check747 links,13 signatures,127 symbols. |
| 4. Workflow guards and adoption guidance agree | PASS | `focused.log`84 PASS, `before.log`4 mutations rejected/restored; `pr-checks.json`, `strip-final-summary.log`55 SDK guard passes across five variants; `hooks-final-summary.log`, `hooks-local.log` all real hook cases pass. `runtime-source-parity.json` supports Windows/build_all/manual Android/Patrol reuse. Known unrelated rename-fixture failures are explicitly recorded below and tracked in1439. |
| 5. Current-head pinned checks and real compatibility outcome | PASS | `pr-checks.json`11 SUCCESS and3 expected manual-only build skips; `ci-quality-final-summary.log`5050 pass/16 skip,97.31%; `canary-jobs.json` and `canary-summary.log` actual SUCCESS,5050 pass/16 skip,97.31%, seed1949899523; postmerge `format.log`, `analyze.log`, `tests.log`5051 pass/14 skip,exit0. |

## Verification scope and limits

Local full audit:5052 pass/14 skip, seed1424,5725/5883=97.31%; codegen, format, analyzer, final tracked-file gate complete. Acceptance used --no-goldens: zero PNG files and no screenshot claim. Difference in local/remote counts reflects platform-specific cases; no skipped test is reported as executed.

Runtime manual runs46899746806/46899747361/46899879053/46899746381 used697fb604. SDK/workflow/app/native/integration/lock/build/scaffold sources are byte-identical at reviewedf04; `runtime-source-parity.json` records Git objects. Only the hook workspace fixture changed afterward and its current-head CI was rerun. Patrol executed3/3,0 skipped; Android release/debug, Windows parity and build_all AAB/web succeeded. Per-layer coverage passed. No store deployment, real signing, live backend or real-device security property is claimed.

The complete Scripts smoke run46899746806 FAILED: Windows and build_all passed, Mason had1 ARB fixture failure and manual rename had12 bundle fixture failures plus1 ARB failure. These are pre-existing, independently tracked in1439; the11 new SDK guards passed in both renamed contexts. This record does not claim those whole rename suites passed. Their fixture defects do not affect the shared SDK mechanism proved here.

The first local audit exposed a missing direct canary env-asset check, was stopped, and is NOT PASS (`initial-audit-summary.log`). It was corrected without weakening the guard. The first remote hook fixture unlocked VGA11.0.0 to11.1.0 and produced53 diagnostics (`hooks-initial-failure.log`, `workspace-lock-repro.json`). Preserving the committed graph removes them (`workspace-preserved-lock-analyze.log`), with versions/sources/hashes/SDK constraints still compared. The final local/current-head hook gates pass. Application dependencies, lint rules and production hook behavior were not changed.

Independent premerge review and postmerge G3 security review ran and found no actionable findings (`review.log`, `security-review.log`). Self-QA ran separately before closing; see `self-qa.md`. Changelog committed/pushed on maintainers as3a240cb92c8. Public evidence was checked for credential exposure. Source and acceptance tracked trees were clean.
