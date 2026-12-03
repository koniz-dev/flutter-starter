# Issue 1450 - an unreadable refresh rejection ends the session

PR 1451 was merged as squash commit 99b75e7d36a on main. It was verified on that commit with Flutter 3.50.1.

The baseline is in `baseline-fails.log`: the new tests were run against the `lib/` from before the fix (ea6076478d5). All 11 fail.

| Criterion | Artifact |
|---|---|
| 1. The transformer attaches the status, so a 401 with body `Unauthorized` maps to `ServerException(UNREADABLE_RESPONSE, 401)` | `focused-tests.log`: `a JSON-typed 200 / 401 / 503 body that does not parse ...` (asserts `statusCode == status`) |
| 2. An unreadable 400, 401 or 403 refresh ends the session | `focused-tests.log`: `HTTP unreadable 400 / 401 / 403 refresh terminates the session and clears cached bodies` (loopback HTTP, real ApiClient) |
| 3 (amended). An unreadable 503 keeps the session; an unreadable 200 ends it | `focused-tests.log`: `HTTP 503 refresh whose JSON body does not parse keeps the session ...`; `HTTP unreadable 200 refresh terminates the session ...` |
| 4. The transformer doc no longer claims the status is unknown | `lib/core/network/unreadable_body_transformer.dart` at 99b75e7d36a, `docs/api/core/network.md` refresh table; `analyze.log` |
| 5. The localized message for unreadable failures is pinned | `focused-tests.log`: `an unreadable body reads as unreadable unless its status says rejected or rate limited` |

The pre-merge review added two more cases: `HTTP 401 whose JSON body does not parse still refreshes and replays` and `HTTP replay rejected with an unreadable 401 ends the session`. A login 401 with an unreadable body reads as invalid credentials.

The full suite is in `tests.log`: 5090 passed, 14 skipped, exit 0. No PNG was produced (run with `--no-goldens`).
