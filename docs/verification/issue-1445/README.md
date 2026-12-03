# Issue 1445 - auth-state examples follow sign-in and sign-out

Merged as PR 1448, squash commit 50867e42c76 on main. Verified on that commit with Flutter 3.50.1 (the tested SDK).

| Criterion | Artifact |
|---|---|
| 1. Both examples watch `sessionStatusProvider` / `authNotifierProvider` and analyze clean | `auth-state-examples.log`: the two quote tests (doc block == compiled code in the test) and `every self-contained dart snippet in api-integration.md analyzes with no error or warning`; `analyze.log` |
| 2. A test drives sign-in then sign-out through both and fails against the old snippet | `auth-state-examples.log`: `the documented AuthGuard and userProvider follow sign-in and sign-out` passes; `old-authguard-fails.log` (source `old-authguard-probe.dart.txt`): the same test with the old guard fails, `Found 0 widgets with text "signed in"` |
| 3. `check_docs` and the docs-reading tests pass | `check-docs.log`; `tests.log` (full suite: 5071 passed, 14 skipped, exit 0) |

`run_acceptance.sh 1445 --no-goldens`: no PNG was produced or copied; the change is not visual.
