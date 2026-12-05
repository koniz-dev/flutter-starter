# Issue 1468 — generated newest-load state

PR [1471](https://github.com/koniz-dev/flutter-starter/pull/1471), reviewed head c68e3002a078d2d32695ca522aaa228cf6742eed, merge 0d525156fe2aef8965cee70ec71e93c86739101e. Both trees are1fe5da54a1bb0f68576c3372873c33b64fd8382c. Isolated tested Flutter3.50.1/Dart3.14.0; global SDK unchanged.

The notifier captures a new load token alongside its session epoch. It only publishes if mounted and both identities still match. Rebuilds invalidate pending tokens. This changes state publication, not request cancellation. All three generators emit matching providers and seven provider tests.

| Acceptance criterion | Named artifacts and observed result |
|---|---|
| 1. Newest success/error/loading remains authoritative | before.log: actual generated overlap tests fail4/4 on the old provider (existing2session tests pass). fresh.log: actual Bash generation analyzed cleanly and all11feature tests pass, including older success/error vs newest entity, older success vs newest failure and older completion vs newest pending. focused.log executes actual rendered templates through a durable host regression. |
| 2. Three generators match; session/disposal protections remain | focused.log:8generator/parity tests pass, including provider/test byte parity. ci-smoke-results.log: Windows actual Bash/PowerShell output identical, analyzer clean,11tests pass/domain5of5; real Mason after setup rename and manual rename each analyzer/format/11tests pass, including all7provider cases. ci-strip-results.log: new3host regressions pass across all5strip variants, including renamed and brickless adopters. |
| 3. Gates, independent review, actual generation smoke, postmerge evidence | audit.log: full local5144PASS/14SKIP seed1468 coverage5826/5975=97.50%, clean tracked tree. ci-quality.log/ci-jobs.json: current-head5142PASS/16SKIP seed2699740721,97.50%. pr-checks.json: all7SUCCESS. review.log: fresh independent source/PR parity review, no actionable findings. tests.log: postmerge5143PASS/14SKIP in10:52, exit0; format.log/analyze.log exit0. security-review.log: independent merged-session-boundary G3, no findings. G2 artifact checks pass; self-qa.md records final inspection. |

## Manual smoke limitation, retained explicitly

ci-smoke-jobs.json records overall run47513744702 as **failure**, not PASS. Build-all, Windows and manual-rename jobs succeed. Mason's renamed whole suite passes5103/51skipped, and its generated feature analyzes/formats cleanly and passes all11tests before a later post-strip assertion fails. smoke-preexisting-title-failure.log preserves that failure: workflow line331 still greps a literal title removed by baseline PR1466. The following post-strip pub-get/analyzer/tests never run in that job. Independently confirmed in review.log and filed as separate P2 [1472](https://github.com/koniz-dev/flutter-starter/issues/1472), next in priority. Criterion3's changed generation paths received actual execution; no wider manual-smoke PASS is claimed. All five primary PR strip jobs pass independently. No production backend/device/store verification is claimed.

## Postmerge and self-QA

Postmerge format/analyzer/tests exit0;5143PASS/14SKIP,10:52. See tests.log, format.log and analyze.log. G2 refs/deliverable/epic checks pass; security-review.log finds no actionable session/privacy regression. Maintainer changelog1a9735ef184 pushed. Self-QA and credential-pattern scan completed in self-qa.md and artifact-inspection.json. This nonvisual issue uses --no-goldens: zero PNGs, no standing goldens copied, no screenshot claim.
