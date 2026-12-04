# Issue 1463 - P3 findings from the fourth audit cycle

PR 1464 was merged as squash commit 424abe78648 on main and verified on that commit with Flutter 3.50.1.

| Box | Artifact |
|---|---|
| macOS diagnosis misfire with replacement stores | `focused-tests.log`: `on macOS with replacement stores a failure keeps its error and the retry`. It failed against the old `main.dart` before merge, which the reviewer also confirmed. |
| Brick README / adding-features name both tests | `bricks/feature_clean/README.md` and `docs/api/examples/adding-features.md` at 424abe78648 |
| Dialogs overflow at large text with the keyboard up | `focused-tests.log`: `the add dialog fits and Add stays reachable ...` (3 sizes), `the delete dialog keeps its actions reachable ...`, `the clear-all dialog keeps Clear reachable ...` |
| Task detail rows overflow at 3.0x | `focused-tests.log`: `the detail rows fit at 320dp and 3.0x text` / `360dp and 2.0x` |
| Redirect sanitizer guards untested | `focused-tests.log`: `a protocol-relative / a relative redirect target is ignored`; `mutations.log`: each fails when its guard line is deleted |
| Listener-list copy untested | `focused-tests.log` (`session_generation_listeners_test`); `mutations.log`: both fail when the loop iterates `_listeners` directly |
| adding-features after a rename | `adding-features.md`: the re-sort and format note before the snippets |
| `--remove-bricks` leftovers | `focused-tests.log`: the `strip_markers_test` cases (real config files, plus CRLF); `strip-runs.txt`: both strip variants analyze and test clean, and the required Strip jobs passed on the PR head |
| Stripped prose and golden headers | `strip-runs.txt` (required Strip jobs); `fork-and-customize.md` and `tool/golden/*/lib/core/routing/app_routes.dart` at 424abe78648 |

Full suite: `tests.log` (5128 passed, 14 skipped, exit 0); `analyze.log`. No PNG was produced (`--no-goldens`).
