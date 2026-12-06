# Compatible dependency updates and v6.0.1 — issue 1479

Published stable/latest release: https://github.com/koniz-dev/flutter-starter/releases/tag/v6.0.1

PR 1480 merged as `95d99d576bbdcd565068f8fca3ccdcfb68c992fd`, tree `fd0bffd3cfef8d84acb9220105feffefa7af24c7`, identical to reviewed/audited head `65ceea5912011254d9cc41a7d65b1761a7acb997`. Main, remote tag and published notes match. See [provenance](provenance.json), [release source](release-source.json) and [published verification](published-release.json).

## Acceptance criteria

| Criterion | Result | Inspected evidence |
|---|---|---|
| 1. Two target versions, provenance, retained lint and floors | PASS | [Archive/publisher verification](dependency-provenance.json), [compatibility](compatibility-summary.json), [merged source](commit-provenance.log) |
| 2. Compatible lint bound/ignore; guard and analyzer pass; source unchanged | PASS | [SDK-floor rejection of incompatible proposal](sdk-floor-failure.log), [focused guard/config/UI checks](focused.log), [analyzer](analyze.log), [source/doc impact](impact.log), [compatibility](compatibility-summary.json) |
| 3. Caller/doc record, migration/default notes and release marker | PASS | Fix completion record below, [impact search](impact.log), [documentation checker](docs.log), [release notes](release-notes.expected.md), [tagged release verification](published-release.json) |
| 4. Independent review, gates, G3, acceptance and superseded proposal | PASS | [Review](review.log), [nine PR checks](pr-checks.json), [full local audit](audit.log), [audit exit](audit-status.json), [CI summary](ci-summary.json), [G3](security-review.log), [acceptance exit](acceptance-status.json), [tests](tests.log), [original PR](superseded-pr.json) |
| 5. Exact-commit dry-run, stable/latest publication, clean main | PASS | [Dry-run](release-dry-run.log), [comparison](dry-run-verification.json), [publish output](release-publish.log), [release verification](published-release.json) |

## Fix completion record

- **Contract/impact:** update go_router 18.1.4 → 18.1.5 and material_ui 1.11.1 → 1.12.0. No transitive version changes. lib/test/tool/bricks/scripts/native source and the tested SDK pin match v6.0.0; public application APIs and app version remain unchanged. Independent review found the router source delta is Dartdoc only, and checked the changed Material boundary against callers/themes.
- **Documentation:** searched README, CONTRIBUTING, CLAUDE, pubspec, SDK policy, migration guide and Dependabot config. SDK policy and patch guide now document the lint cap/deferral and the Material 3 scrim fallback (54% → 32%) / drawer semantics defaults. App source has no barrierColor/scrim/Drawer override. Existing README already requires the pinned SDK. The marker and all affected docs shipped with this same PR; maintainer release notes are dated 2026-12-07.
- **Compatibility:** keep declared and locked Dart 3.13, Flutter >=3.47, app version 1.0.0+1 and lint11.0.0. Bound lint to >=11.0.0 <11.1.0 and ignore 11.1+ Dependabot proposals until an intentional SDK-floor migration. The tested SDK remains Flutter3.50.1/Dart3.14.0. No lint rule or SDK-floor check was disabled. No application API migration is required; adopter visual/semantics baselines asserting changed library defaults need review.
- **Regression verification:** incompatible lint11.1 was rejected by the existing SDK-floor guard; the user explicitly selected deferral. The final graph passed 15 SDK-floor/Dependabot checks and 58 focused UI tests. Full local audit: 5,162 passed /14 skipped, seed1479, coverage5,832/5,980=97.52%, actual exit0 and unchanged tracked tree. Post-merge acceptance: 5,161 passed /14 skipped in08:22; format/analyze/tests exit0. The audit's coverage helper accounts for its one additional test and was removed afterward.
- **Review/evidence:** fresh independent dependency/config review and post-merge scoped G3 both found no actionable findings on the exact reviewed/merged tree. Official publishers, live metadata and downloaded archive hashes were independently checked. All9 current-head checks succeeded; all five Strip jobs actually ran analyzer and tests (not documentation-only skips). [CI summary](ci-summary.json) names each actual result. Parent self-QA inspected the diff and artifacts. See [self-QA](self-qa.md).

## Verification limits and earlier attempts

This batch is issue1479 only and contains no broad audit. The lint API/resolver scratch probe on Dart3.13 is not a full minimum-SDK application gate. Primary verification uses the pinned SDK. No native plugin/platform/toolchain changes triggered a native build. No device, store, live-backend, broad third-party vulnerability absence or pixel-baseline result is claimed. Acceptance uses --no-goldens: zero PNGs; no standing goldens copied or cited.

The initial three-package attempt was stopped after its SDK-floor failure; [status](first-audit-interrupted-status.json) records exit143, not a completed full-suite verdict. After the user selected the compatible split, a run hit disk exhaustion and was stopped: [failure](environment-failure.log), [status](audit-disk-full-status.json). Regenerable artifacts and an unused clean agent-only SDK checkout were removed; active/global SDK and application/evidence data were preserved: [recovery](environment-recovery.json). Seven affected environment tests then passed. A launcher briefly selected the global SDK and its clean-tree guard stopped on lock drift: [status](audit-launch-sdk-error-status.json). That drift was restored and the private runner pinned before the final complete green audit. These attempts did not weaken checks or create new source changes.

Original grouped PR1478 is closed, with compatible updates merged in PR1480 and lint11.1 deferred. Once evidence is pushed and this issue closes, the work batch ends; no further audit is triggered by publication.
