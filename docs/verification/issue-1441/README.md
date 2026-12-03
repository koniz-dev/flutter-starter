# Issue 1441 — connection-owned realtime cleanup

Issue: https://github.com/koniz-dev/flutter-starter/issues/1441
PR: https://github.com/koniz-dev/flutter-starter/pull/1443
Reviewed head:11e12dff85f9d702be3ecac5f3d224da6c5168c8
Merge:0e1a5e46e684cfb6eaa28e9b581b97eed7498a17
Identical source tree:8a940af9dd9ab85df036290b9622f59b7fae7a11 (`provenance.json`).

| Acceptance criterion | Verdict | Named evidence |
|---|---|---|
| 1. Disconnect detaches old incoming events; reconnect accepts only current peer while public stream stays reusable | PASS | `before-summary.log`/`before.log` show old current+retired and old-context+new-context failures. `focused-lifecycle-summary.log`, `quality-summary.log`, `strip-summary.log` show the new lifecycle cases passing; tests assert subscription cancellation, silent intentional disconnect and active-only messages. Existing real server remote-close/provider/session behavior is included in85 focused tests (`focused.log`). |
| 2. Attempt-owned HTTP clients close once on all retirement paths without closing newer/default transport | PASS | Eight regression cases in `before-summary.log` all fail on old source; current `quality-summary.log` and40 explicit new-case PASS rows across five Strip variants (`strip-summary.log`) cover normal/remote/error/failed/timed-out/cancelled/superseded/synchronous-failure paths. `review.log` and `security-review.log` confirm per-attempt ownership, idempotence and null/unowned SDK transport. |
| 3. Regressions fail before/pass after, existing real networking and policy behavior remains green | PASS | `before.log`:0 PASS/8 FAIL,exit1; `focused.log`:85 PASS, including real loopback, native TLS pin acceptance/rejection, redirect/release policy, cancellation and provider/session cleanup; `quality-summary.log` new cases pass on exact reviewed head. The assertions and public signatures remain intact. |
| 4. Full local/current-head gates, independent review, postmerge acceptance and committed evidence | PASS | `audit.log`:5060 PASS/14 skips,seed1441,15:18,5740/5893=97.40%, codegen/format/analyzer/tracked gate clean. `pr-checks.json`:6 SUCCESS; `quality-summary.log`:5058 PASS/16 skips,seed1774045600,97.40%; all5Strip PASS. Postmerge `format.log`, `analyze.log`, `tests.log`:5059 PASS/14 skips,09:09,exit0. Independent review and G3 security review found no actionable findings; `self-qa.md` records final checks. |

Only the raw realtime client, its contract documentation and a new lifecycle regression file changed. Each attempt owns a channel, its eventual subscription and its optional pinned/HTTPS-only handshake client. Identity guards and subscription cancellation suppress newly arriving retired-channel events; this does not retract events already published to a subscriber before disconnect. The public stream stays open. The SDK/browser shared default transport is not owned or closed. Existing pinning/HTTPS redirect/proxy policies remain byte-identical, and no auth/token/cache/session wiring, dependency, deploy or RASP implementation changed.

The initial audit used controlled channel/service seams and is recorded separately under audit-2026-12-03-followup. No observed cross-user leak in the default per-session provider is asserted. Real-loopback/TLS host tests prove the mechanism; no real-device/vendor/store/backend guarantee is inferred.

Normal commit format/analyzer hooks pass (`commit.log`). Full same-tree CI audit completed before push; only the legacy duplicate pre-push suite was bypassed afterward. Platform/command-specific passing/skipped counts remain distinct. Postmerge acceptance used --no-goldens, produced zero PNGs and supports no screenshot claim. G2 refs/deliverable/epic checks pass. Maintainer changelog8966a89ee5f was committed/pushed. Evidence is inspected and scanned for credential exposure, and must be committed/pushed before closing. Next independent finding1442 remains pending and is not claimed fixed here.
