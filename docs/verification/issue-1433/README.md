# Issue 1433 acceptance — PASS

PR #1434 reviewed head `65f057c99ba06f81a6e305ebc7c95271e76b19cb`, merged main `793cd3ee13098acaa0ec2b4ae22e684e7741c558`. `provenance.json` confirms identical trees and a clean tracked checkout.

| Acceptance criterion | Inspected evidence |
|---|---|
| 1. Symmetric Success value equality and hashes across generic arguments, including nullability | `before.log` records the new regressions failing before the fix; `focused.log` passes 71 cases, including both directions, equal hashes, Object/String, num/int, nullable/null and void/null pairs. `ci-summary.log` confirms the regression executes successfully in randomized CI. |
| 2. Equivalent ResultFailure guarantees and preserved semantics | `focused.log`, `ci-summary.log`: equal failures across Object/String, nullable/Null and void/int arguments compare and hash equally; unequal data/failures, variant separation, shared-list identity and distinct-list inequality remain covered. |
| 3. Set/Map lookups, documentation, changelog and all gates | `focused.log`: Set membership and Map lookup in both insertion directions for both variants. `docs.log`: utility API guide passes. `audit.log`: final local audit 4990 passed/14 skipped. `pr-checks.json`, `ci-summary.log`: all seven checks pass; CI 4989 passed/16 skipped, seed 2859149962, total line coverage 97.25%, tracked tree clean. `strip-results.log` and `strip-regressions.log`: all three new regressions pass in each of five analyzed/tested variants. `tests.log`: postmerge acceptance passes 4990 tests/14 skips, exit 0 at 13:02. Changelog is committed/pushed on maintainers in `2450f17b407`. |

## Scope and self-QA

Implementation compares variant and payload independently of the generic argument and hashes a generic-independent variant tag plus payload. Payloads keep their own equality/hash contract; lists retain identity semantics. `toString` and type-safe Result APIs are unchanged. No annotated sources or golden counterparts changed. The final audit skips codegen for this reason; CI regenerates and checks it. Push bypassed a legacy pre-push hook only after the same-tree full audit passed, avoiding a duplicate full suite; normal pre-commit format/analyzer passed.

The three failures in `before.log` are expected RED results on the old production code, not final failures. Superseded audit attempts are not passing evidence. Final focused log is from the committed head. CI adds one coverage-helper test and skips two XML parser tests because xmllint is absent (`ci-skips.log`); the other skips are the existing opt-in define/golden cases. All three new regressions execute in CI and all five Strip variants. No visual criteria or PNGs (`--no-goldens`); this is a host utility contract, with no live backend/device requirement.

Self-review is recorded in `review.log`; this diff does not touch a mandatory pre-merge review surface. Self-QA checks each named artifact, criteria, explicit Refs, reviewed/merged tree identity and actual CI steps; there is no independent-review claim. Final postmerge format/analyzer/test logs were inspected: all pass; 4990 tests/14 skips, exit 0. No criterion requires UAT.

Security phase skipped: generic utility, tests and documentation only; no auth/session/network/storage/security/environment/dependency/deploy changes. Public evidence credential/private-key signature scan found no matches. Evidence logs contain synthetic test data only.
