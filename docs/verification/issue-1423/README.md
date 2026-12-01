# Issue 1423 acceptance — PASS

PR #1432, reviewed head `393e805a8c83986e651b5960b3c5da8ffa56eddd`, merged main `eda40c312634475b449d883df1dfcd61fead78ab`. Trees are identical; tracked checkout clean (`provenance.json`).

| Acceptance criterion | Inspected evidence and result |
|---|---|
| 1. Ephemeral HTTP and assembled auth lifecycle | `focused-summary.log`, `focused.log`, `ci-http-cases.log`: eight cases pass; login → protected request → expired token → refresh/replay → logout runs through real loopback HTTP and production app/client/remote/repository composition. |
| 2. Wire contract and failures/cleanup | Same logs plus `before.log`: version prefix, snake_case fields, bearer headers, user mapping, credential/user/public-cache cleanup asserted. Invalid credentials, malformed fields/JSON, rejected/malformed refresh tested. Wrong refresh field and missing production prefix mutations each fail. |
| 3. Concurrent refresh and logout race | `focused-summary.log`, `review.log`, `before.log`: two 401s share one refresh and replay; held refresh cannot restore a logged-out session. Removing stale-session guard fails with access-v2 remaining. |
| 4. Deterministic barriers and resource ownership | `review.log` and passing focused/full runs: completer barriers, no sleeps; release pending handlers, close server/client/replay pool, dispose container and restore HttpOverrides even on setup failure. |
| 5. Documented command and gates | `docs.log`, `analyze.log`, `format.log`, `audit.log`, `tests.log`, `pr-checks.json`, `strip-results.log`: documented command passes 8 cases; local audit and postmerge acceptance each 4987 passed/14 skipped; CI 4986 passed/16 skipped, seed 4264612976, total coverage 97.25%; all seven PR checks pass. |

## Scope and self-QA

Storage/token ports are in-memory platform stand-ins. One concurrency case observes the production AuthInterceptor superclass to count queued errors; other cases use the default binding. Only scheme/host/port are redirected, preserving the production-built version path. Authenticated bodies are deliberately not cached; an anonymous cached body proves logout cache cleanup. Refresh carries the expired bearer under the existing production contract.

The three failures in `before.log` are expected mutation failures, restored byte-for-byte before final gates. Initial interrupted audit is not used as passing evidence. This proves the host HTTP mechanism, not a production backend or device process restart. No visual criteria and no PNGs were generated (`--no-goldens`). CI/local skip counts differ with SDK/platform tooling; all eight new cases execute in CI.

Self-QA re-opened the named artifacts, checked criterion coverage, identical reviewed/merged trees, explicit Refs, one status label, and all seven actual full PR checks. Independent read-only review of final head found no actionable issues and independently ran the eight cases. Separate pre-existing Result equality defect is tracked by #1433 and is not part of this change.

Security scope: no production implementation, dependencies, environment or deploy changes. Reviewed the fixture and public evidence: only synthetic fixture credentials and loopback/reserved addresses; credential/private-key signature scan found no matches. No real backend credentials were used. No device security claim. Changelog recorded on maintainers in `f84030cc44b`.
