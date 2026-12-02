# Issue 1421 — replacement stores during startup

Issue: https://github.com/koniz-dev/flutter-starter/issues/1421
PR: https://github.com/koniz-dev/flutter-starter/pull/1437
Reviewed head: ec421520adae524574e8e98afd38bed362a8d9b8
Merge: 11455331e592e69ad79e817e354ca88493a5d783

| Criterion | Verdict | Artifact / observed behavior |
|---|---|---|
| 1 | PASS | `focused.log`: alternate regular/secure stores receive migration reads/writes after awaited async initialization, with default native providers configured to throw if resolved. Real bootstrap restores Vietnamese locale and reaches login; secure init failure renders the retry screen and retry reaches a healthy boot. |
| 2 | PASS | `regressions.log`: 547 cases cover storage migration ordering/recovery/rejected writes/wrong types/downgrades, startup failures, locale/DI and real HTTP auth. `policy-preservation.log`: executors, migration bodies/native stores/token adapter and bootstrap guard unchanged. `before.log`: all four wiring/policy mutations rejected and restored byte-for-byte. |
| 3 | PASS | `recipe.txt`, `docs.log` and compiling snippet test: migration service plus preferences/token/legacy/API-cache overrides, initializer/retry order, strict-read capability and secure token lifecycle, and resource ownership. Public migration store property type guidance is explicit. |
| 4 | PASS | Full local `--ci` audit, actual current-head PR checks, postmerge format/analyze/tests, independent review, issue refs/deliverable/epic guards. |

## Validation and provenance

- Local full CI audit: 5038 pass / 14 skip, seed 1421, coverage 5725/5883 = 97.31% (floor 94%); codegen, format, analyzer and tracked-tree checks pass, helper removed (`audit.log`).
- PR current head: 7/7 checks pass. Quality gate: 5036 pass / 16 skip, seed 2592872123, same coverage; all ten new cases have execution rows in `ci-summary.log`.
- All five Strip variants pass. `strip-summary.log` records 50 new-case PASS rows (nine startup/storage + one recipe per variant) and each actual run total; `strip-jobs.json` identifies the exact head and successful jobs.
- Postmerge acceptance: format and analyzer pass, 5037 tests pass / 14 skipped, exit 0 at 10:03 (`format.log`, `analyze.log`, `tests.log`). The local coverage helper adds one test; platform/CI conditions account for differing skip counts.
- 10 focused and 547 wider regressions pass. Wider command: `flutter test test/core/storage test/core/startup test/core/localization test/core/di/providers_test.dart test/core/di/provider_graph_acyclic_test.dart test/features/auth/integration/auth_flow_test.dart test/docs/storage_wiring_snippets_test.dart --reporter expanded`.
- Docs: 727 links, 13 constructor signatures and 127 symbol directives pass (`docs.log`); the complete importing Dart recipe also compiles.

Independent premerge review (`review.log`) and postmerge G3 security review (`security-review.log`) found no actionable defects. `provenance.json` records identical reviewed/merged tree fb9de264b9f46831584d08b2b34b7c471a7a61c4 and clean tracked files. The native migration executor, migration bodies, stores, token adapter and bootstrap guard are unchanged (`policy-preservation.log`). Tests use recording stores and in-memory feature token/transport stand-ins; they do not verify a vendor vault on a device or a production replacement adapter. Such adapters must satisfy the recipe's conformance requirements.

Self-QA inspected every artifact and matched each criterion to the named evidence. Four source mutations are rejected and restored byte-for-byte (`before.log`). No criterion needs human UAT. Acceptance used --no-goldens: zero PNGs, no standing goldens copied and no screenshot/real-glyph claims. Commit references, deliverable and epic guards pass; live issue has one status:in-progress label and only koniz-dev assigned.

All Flutter/Dart gates used isolated Flutter 3.50.1/Dart 3.14.0; the global SDK remains unchanged. The duplicate legacy pre-push suite was bypassed after full audit on the same committed tree. Maintainers changelog a2cbe638b5c includes the public-property type migration guidance. Excerpts are marked and commands/CI URLs preserve reproducibility.
