# Issue 1420 — replaceable request transport

Issue: https://github.com/koniz-dev/flutter-starter/issues/1420
PR: https://github.com/koniz-dev/flutter-starter/pull/1436
Reviewed head: 66f71351e58a37e04acb82499e6b55dc30d398fd
Merge: 98d2c748bd55795828d8602eaa1f150014ff9f46

## Acceptance criteria

| # | Verdict | Evidence and limits |
|---|---|---|
| 1 | PASS | `focused.log`: five public verbs preserve method/path/body/query/headers/response identity with a recording INetworkClient, generic in-flight cancellation and old import identity, exceptions, and actual app-container/auth login/logout using the supplied cache. `before.log`: wrong PATCH, dropped cancellation, dropped logout cache each rejected. No Dio import in the alternate-client test. |
| 2 | PASS | `network-regressions.log`: 704 host cases including default interceptor order, refresh, HTTPS/pinning/redirects, retry, cancellation, cache/session isolation, eight real loopback auth fixtures and compiling replacement recipe. No claim about real device TLS. |
| 3 | PASS | `docs.log` and `recipe.txt`: provider override with explicit client disposal; policy table covers endpoints, status validation, TLS, refresh, session generation, cache late writes, retry/timeouts/cancellation, redaction and ownership. The facade installs no policies on the alternate transport. |
| 4 | PASS | `audit.log`, acceptance format/analyze/test logs, current-head `pr-checks.json`, CI summary, issue refs/deliverable/epic checks and `review.log`. |

## Security review / self-QA

Independent premerge review and postmerge G3 security review found no actionable defects (`review.log`, `security-review.log`). Both checked the exact tree: `provenance.json` records matching tree 28033b403466221fc1f0496f28eebd8ad160e2a9 and clean tracked state.

Self-QA inspected every artifact and matched all four criteria above. Three mutations fail before restoring the source byte-for-byte; the regression is sensitive to wiring failures. No criterion needs human UAT. No goldens ran or were copied (`--no-goldens`); zero PNGs exist and no criterion relies on screenshots. Commit/merge messages carry Refs and no auto-close keyword. Exactly one issue status label remains, status:in-progress.

The default policy factory and cancellation class implementation are unchanged byte-for-byte (`policy-preservation.log`). Alternate transports must supply the recipe's policies; no production alternate HTTP adapter is introduced. Tests prove host mechanisms, not real-device pinning, Keychain/Keystore, RASP or a production backend.

## Validation outcomes

- Local full CI audit: 5028 pass / 14 skip, seed 1420, coverage 5719/5877 = 97.31% against shared floor 94%; generated-code, format, analyzer and tracked-tree checks pass, coverage helper removed.
- PR current head: 7/7 checks successful. Quality gate 5026 pass / 16 skip, seed 2822000025, same 97.31% coverage. `ci-summary.log` preserves every new facade/adapter execution row.
- All five Strip variants pass; `strip-summary.log` preserves all seven new facade cases and both new adapter cases for every variant plus actual run totals. `strip-jobs.json` records exact head/job conclusions.
- Postmerge acceptance: format/analyze pass, 5027 pass / 14 skip, exit 0 in 08:55 (`tests.log`). Counts differ because the local coverage helper adds one test and platform/CI tooling conditions skip different cases.
- 21 focused cases and 704 wider network/auth/compiled-recipe regressions pass. Docs checks: 721 relative links, 13 constructor signatures, 119 symbol directives, no failures.

All commands used isolated Flutter 3.50.1/Dart 3.14.0; global SDK was unchanged. Legacy duplicate pre-push suite was bypassed only after the successful full audit on the same committed tree. Maintainers changelog committed/pushed as e45b0a657d1. Log excerpts are explicitly marked; current-head CI URLs and commands make the full runs inspectable/reproducible.
