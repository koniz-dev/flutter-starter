# Issue 1472 — post-strip localized title smoke

PR1473, reviewed head ffd7a6ae8cb749909c7d249e4dcdc8f8cebabd51; merged main d51830d9a1a23c702b92ea7892240a6d66af8002. Both trees8ce88a6e1684e70888dce8e292e757c498c39ed5. Tested SDK Flutter3.50.1/Dart3.14.0; global SDK unchanged.

The post-strip stage executes real app-title tests instead of the obsolete literal-title grep. Four locales assert the renamed display name on the Title widget; a distinct localization delegate verifies that the actual callback reads the active localization. The full post-strip analyzer and test suite run afterward.

| Criterion | Named evidence and observed result |
|---|---|
| 1. Verify current localized title and renamed names; reach remaining gates | before-post-strip-smoke.log preserves the old actual failure. post-strip-results.log records actual renamed/stripped analyzer success,5title tests PASS and full4371PASS/55SKIP. ci-smoke-jobs.json: all4jobs SUCCESS on the exact fix head. |
| 2. Meaningful workflow/title regressions | before.log: new workflow guard fails against the old script. mutations.log: missing callback, fixed callback and incorrect Vietnamese title each fail intended assertions, not compilation; files restored byte-for-byte. focused.log:21PASS. strip-title-summary.log: actual5title cases +1workflow guard pass in each of5strip variants (renamed and brickless included). |
| 3. Local/PR/manual gates, independent review, postmerge acceptance and evidence | audit.log/audit-status.json:5149PASS/14SKIP,seed1472,exit0,97.50%,clean source. ci-quality-results.log/ci-quality-jobs.json:5147PASS/16SKIP,seed150290739,97.50%. pr-checks.json:8SUCCESS. ci-smoke-results.log: all actual Windows/Mason/manual/build paths complete, including the formerly blocked post-strip suite. review.log: fresh committed-source and actual PR/remote parity review, no actionable findings. tests.log/acceptance-status.json: postmerge5148PASS/14SKIP in14:37,actual exit0,format/analyzer pass; self-qa.md and artifact-inspection.json record final inspection. |

## Scope and verification limits

Before and after logs distinguish the former failed stage from the new successful one; the failed/interrupted local gate attempt is not called PASS. The separate complete local rerun has its actual exit status in audit-status.json. Main/reviewed source trees match, and G2 refs/deliverable/epic checks pass. G3 is skipped for workflow/localized-title tests only (security-scope.log); no auth/network/storage/security/.env/dependency version change.

This verifies the app's Title widget and callback on the host VM. It does not claim a native task switcher/browser screenshot, physical device, live backend, vendor adapter or distributable store build. Build-all uses runner-only throwaway signing/configuration. --no-goldens: no criterion depends on screenshots.

## Postmerge and self-QA

Postmerge format/analyzer/tests pass,5148PASS/14SKIP in14:37,actual exit0; final main head and tracked source unchanged. Maintainer changelog686ca96b9cb pushed. Self-QA inspected each criterion and its named artifacts; all JSON parses,zeroPNGs and credential-pattern scan0matches. Evidence must be committed/pushed before closing, retaining the final status label.
