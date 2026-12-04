# Issue 1454 - generated feature state resets on every session change

PR 1459 was merged as squash commit 814fdd6e194 on main and verified on that commit with Flutter 3.50.1.

| Criterion | Artifact |
|---|---|
| 1. All three generators reset the provider on a session change, with identical output | `generated-slice.log`: `create_feature.sh notes` on main. `scripts-smoke-runs.txt`: Windows byte-for-byte `.sh` == `.ps1` parity on the final head, and the brick generated after the setup brick (job `all`). |
| 2. The generated test advances the session after a load and expects the initial state; the slice analyzes and passes | `generated-slice.log`: analyze clean, format unchanged, 6 tests pass. Mutation 1 (no `ref.watch`) fails the session-change test; mutation 2 (no epoch check) fails the late-load test. |
| 3. The feature guide states the rule | `docs/api/examples/adding-features.md` at 814fdd6e194 (the scaffold table and the paragraph on `sessionEpochProvider`) |

Full suite: `tests.log` (5111 passed, 14 skipped, exit 0). Also: `analyze.log`, `format.log`. No PNG was produced (`--no-goldens`).
