# Issue 1439 — rename-safe bundle and localization fixtures

Issue: https://github.com/koniz-dev/flutter-starter/issues/1439
PR: https://github.com/koniz-dev/flutter-starter/pull/1440
Reviewed head:7bbae3910e4e6bffbc3e7f34d7e4212a4bc832b9
Merge:9766b15102ecef5bb09e730034b1f12f08ad4456
Identical reviewed/merged tree:7dd1950b8f084ce307b824d16fe623b4d488f552 (`provenance.json`).

| Acceptance criterion | Verdict | Named evidence |
|---|---|---|
| 1. Original bundle assertions run; customized native identifiers are recognized after the documented rename | PASS | `focused.log`:18 PASS without skips on the original template. `before-summary.log`: actual documented Option B reproduced12 bundle failures plus1 ARB analyzer failure. `rename-commands.sh`, `rename-provenance.json`, `renamed-focused.log`: fixed bytes on the actual my_app/com.mycompany.myApp tree yield6 PASS and12 intentional already-customized bundle skips. `quality-summary.log` retains current-head original bundle assertion successes. |
| 2. Kept-ARB analyzer still executes after rename and retains used localization keys | PASS | `renamed-focused.log`: all6 ARB cases run, including kept-key analyzer0. `smoke-summary.log` explicitly records the formerly failing kept-key case PASS in both my_app and acme_shop. The existing assertions still verify used keys/getters survive and unused noTasks is removed. The copied config’s app name/root resolve the archived fixture; dependency entries remain unchanged. |
| 3. Actual setup-brick and manual-rename jobs pass on the current fix head | PASS | `smoke-jobs.json`, `smoke-summary.log`: run47006639122 SUCCESS4/4, exact reviewed SHA. Mason and manual each5011 PASS/51 skips; generated-brick slices4 PASS each, manual shell scaffold analyzer0; subsequent Mason strip4286 PASS/55 skips, analyzer0. Windows parity4 PASS and production AAB/web smoke also succeeded. `historical-scripts-smoke-summary.log`/JSON retain the former failing outcomes. |
| 4. Focused, analyzer, full local/current-head gates and postmerge acceptance pass | PASS | `audit.log`:5052 PASS/14 skips, seed1439,17:35,5725/5883=97.31%, codegen/format/analyze/final tracked gate clean. `pr-checks.json`: all6 SUCCESS. `quality-summary.log`:5050 PASS/16 skips, seed4273266970,97.31%; `strip-summary.log`: all5 variants analyzer/test PASS. Postmerge `format.log`, `analyze.log`, `tests.log`:5051 PASS/14 skips,11:55,exit0. `review.log` independent source review and exact committed/remote parity; `self-qa.md` records final inspection. |

## Changes and verification limits

Only two test fixture files changed. The canonical template marker is split into adjacent Dart literals so documented exact-ID replacement cannot rewrite it. The ARB fixture archives HEAD, keeps that package namespace, and rebases the copied package config’s app entry to that name and ../ root. It continues using the existing resolved dependencies. No production rename, app/native identifier, lock, dependency, lint or workflow change was needed.

Before fix, actual extracted documented Option B on base336fc24552f yielded5 PASS/13 FAIL,exit1; after fix6 PASS/12 context skips,exit0. The12 skips are the existing bundle probe’s intentional rule for customized native files, not blanket ARB skips. The original template’s12 bundle assertions still execute. Source hashes and actual customized identifiers are recorded in `rename-provenance.json`; the temporary worktree was removed after validation. An accidental unchanged-fixture rerun was stopped before the final fixed-context run and is not used as evidence.

Actual Scripts smoke used alias ref codex/verify-rename-fixtures-1439 at the identical reviewed PR SHA to avoid a stale cancellation mutex. Runs47005915254,47005920024 and47006016806 were cancelled and excluded from validation; run47006639122 is authoritative. The alias was deleted after completion and log capture. `validation-context.json` records this source parity. Production build smoke uses the workflow’s throwaway signing key, not store credentials; no release/deployment or live backend behavior is claimed.

Full local audit ran before push; only its duplicate legacy pre-push invocation was bypassed after the actual same-tree gate passed. Normal commit format/analyzer hooks passed (`commit.log`). Postmerge acceptance ran with --no-goldens and produced zero PNGs; no criterion relies on screenshots. Platform-specific skipped cases are kept separate from passing counts.

Independent read-only adversarial review found no actionable findings. G3 security phase skipped because this test-only diff touches no auth/network/storage/env/dependency/deploy risk surface. Public artifacts were inspected and scanned for credential exposure. G2 refs/deliverable/epic checks passed. Maintainer changelog e82b60a357f committed and pushed. Self-QA completed before closing; evidence must be committed and pushed before the closing comment.
