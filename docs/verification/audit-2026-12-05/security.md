# Security-sensitive lane — 2026-12-05

Baseline inspected: bf884a04ebd135d644d425253c3746fa33d62a84.
Read-only lane: no tracked source edits and no issue filing. One ignored focused probe was created and executed; no full Flutter suite was run. Probe session has completed. Main tracked status remains clean.

## Confirmed finding

### P2 — clearCache races a response-body write already in progress

- Epic: core-network.
- Source: lib/core/network/interceptors/cache_interceptor.dart:584 (body write), :587 (timestamp write), :594 (index admission), :643 (only index admission serialized), :682 (clearCache).
- `_cacheResponse` persists the body and timestamp before joining `_serializedIndexUpdate` via `_addToIndex`. `clearCache` joins only that index queue. An older write already processing a response can therefore persist a body, suspend, allow clear to see no indexed key and return, then publish its timestamp/index/rule stamp after the clear. It becomes a valid readable entry again, contrary to this method's whole-cache teardown/lifetime promise.
- Reproduction source: `.git/codex-issue-work/audit-20261205/cache_clear_probe_test.dart`.
- Actual output: `/tmp/flutter-starter-audit-20261205-cache-clear-probe.log`.
- Command: tested SDK3.50.1 `flutter test --reporter expanded .git/codex-issue-work/audit-20261205/cache_clear_probe_test.dart`.
- Actual result:0 PASS/1 FAIL. The fixture starts `onResponse`, pauses its storage write after persisting the body but before timestamp/index; awaits current `clearCache`; releases that same older write. Storage then contains body, timestamp, index and ruleVersion4. Assertion expecting no cached-body key fails. This is an old operation crossing the clear boundary, not an ordinary fresh request beginning after the clear.
- This is a lifetime/clear correctness issue, not a demonstrated authenticated-body or cross-user leak. The default cache still rejects credential-bearing headers/token state on response; those guard paths were inspected and must remain intact.
- Root independently inspected the probe and accepted it as P2.

Acceptance idea: make clear linearize against cache writes already begun. A fix may serialize whole body/timestamp/index mutation and have clear wait, or use an equivalent cancellation/generation mechanism. The new regression should begin clear while the existing write is held, release the writer, then await both and assert no resurrected body/timestamp/index; do not require clear to return before writer release, because legitimate serialization may wait. Confirm a genuinely new post-clear write can cache normally, concurrent writers remain indexed, no nested-queue deadlock occurs, and existing credential/server-policy cache bypass tests stay green.

## Coverage and dedupe

Read latest closed audit issue lists1465,1463,1457 and current source after PR1466, plus relevant existing tests. The new race is not among those checked-off findings. Existing tests cover populated-cache clears, authentication bypass, and index-writer serialization, not this body-before-index window. Root owns final repository-wide dedupe/filing.

Inspected HTTP logging redaction and error stand-ins; optional reporter template; storage logging (not currently mixed into production services); release HTTPS/pinning predicates and owned TLS transports; retry/replay/session-generation guards; Dio cancellation/deadline adaptation; cache admission/read/write/clear and stale fallback. Preserved known/documented web Set-Cookie/Vary visibility limits and custom credential naming policy rather than refile them. Prior unreadable-response/revoked-refresh and generated feature session fixes were considered during dedupe.

No confirmed P0 or P1 finding emerged in this lane. No claim of exhaustive security verification, live-backend/vendor correctness, physical-device/vault behavior or store signing. Source-only suspicions without a concrete reproducer were not promoted to findings. Per the maintainer audit stop rule, absent P0/P1 elsewhere this cycle does not justify another deep cycle automatically.
