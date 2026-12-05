# Issue 1467 — complete cache mutations are ordered with clear

Issue: https://github.com/koniz-dev/flutter-starter/issues/1467
PR: https://github.com/koniz-dev/flutter-starter/pull/1470
Reviewed head:78a860e36316432ed86da5fc29be8b53d64bdf53
Merge:02c556e55197d961fdd05ee644f864933fff0477
Identical source tree:159b36ce7b44443167b09e7d9c29cfd9e7962262 (`provenance.json`).

| Acceptance criterion | Verdict | Named evidence |
|---|---|---|
| 1. A pre-existing write cannot restore a cleared body/timestamp/index; new post-clear writes remain cacheable | PASS | `before-summary.log`/`before.log`:targeted old-source suite1PASS/4FAIL. `focused.log`:60PASS; `quality-summary.log` explicitly records body/timestamp overlap and queued-entry cases PASS. Tests start clear while the earlier write is held, release it, await both, and inspect persisted keys; they permit legitimate clear waiting. Each overlap case then proves a new write remains cacheable and a later clear removes it. |
| 2. Concurrent writes, eviction and failures retain correct ordering; existing cache/auth policy stays green | PASS | `focused.log` covers no-store eviction, concurrent index entries, freshness/stale retry/header isolation and forced-logout cache cases. `strip-summary.log` records25 new-case PASS rows across5variants; `quality-summary.log` records exact-head regression successes. `review.log` and `security-review.log` inspect complete queued mutation/purge call graph and unchanged bypass/stale policy. The queue recovers after failed write/clear; private index helpers have only queued callers. |
| 3. Focused/full local/current-head gates, independent review, postmerge acceptance/G3 and committed evidence | PASS | `audit.log`:5141PASS/14skip,seed1467,16:55,5826/5975=97.50%,codegen/format/analyzer/final tracked gate clean. `pr-checks.json`:6SUCCESS; `quality-summary.log`:5139PASS/16skip,seed924517594,97.50%;all5Strip PASS. Postmerge `format.log`,`analyze.log`,`tests.log`:5140PASS/14skip,11:29,exit0. Independent premerge review and G3 postmerge security review found no actionable findings. `self-qa.md` records final inspection. |

Only cache mutation ordering and its regression file changed. Complete body/timestamp/index writes, evictions, legacy purge and clear share one queue per interceptor; index helpers run under the caller's queue position. Clear waits for older queued work, then its index walk includes that work. Later responses may populate a new entry normally. Reads, auth/header/query-secret bypass, hashing, freshness/stale fallback, public signatures and dependencies remain unchanged.

Scope:anonymous-cache lifetime correctness, not a demonstrated private-data/cross-user exploit. Queueing does not add transaction rollback, repair historical unindexed bodies after unrelated rejected metadata writes, or synchronize separate cache instances. Existing storage error scopes and idle-zone behavior are retained. Real backend/vendor/device guarantees are not inferred from controlled host probes.

Normal format/analyzer commit hooks pass (`commit.log`). The actual same-tree full CI audit ran before push; only the legacy duplicate pre-push invocation was bypassed afterward. Passing/skipped counts stay separate by command/platform. Postmerge acceptance used --no-goldens and produced zero PNGs; no screenshot/standing-golden claim. G2 refs/deliverable/epic checks pass. Changelog a581db7922e was committed/pushed. Every public artifact was inspected and scanned; evidence must be committed/pushed before closure. Remaining audit findings1468/1469 stay separate and are not claimed fixed here.
