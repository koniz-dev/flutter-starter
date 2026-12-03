# Issue 1447 - P3 findings from the second 2026-12-03 audit cycle

PR 1452 was merged as squash commit 9e1aea690b2 on main and verified on that commit with Flutter 3.50.1. Each behaviour test listed below failed with its fix reverted; the pre-merge reviewer checked this, and the session did the same while writing the fixes.

| Box | Artifact |
|---|---|
| Add-task dialog keeps its input on a failed create | `focused-tests.log`: `a failed create keeps the add dialog open with what the user typed and the failure, and blocks a second tap meanwhile`; `a successful create closes the add dialog` |
| Accessible buttons read as disabled when `onPressed` is null | `focused-tests.log`: `AccessibleButton / AccessibleIconButton with a null onPressed reads as disabled` |
| A rejected language write is reported | `focused-tests.log`: `LanguageSwitcher: a rejected write says the choice was not saved`, `... a stored write shows nothing`, `LanguageSelectionScreen: ...` (the message is in the newly chosen language, Vietnamese) |
| `FeatureFlagBuilder` falls back to `defaultValue` on error | `focused-tests.log`: `on error renders the flag default (true)` / `(false)` |
| Deployment summary | `docs-greps.log`: `floats on stable` is gone |
| Customization guide | `docs-greps.log`: core dependencies listed as required; `BrandTokens` and `AppTheme.light` |
| common-patterns | `docs-greps.log`: uses `keyValueStoreProvider` |
| Performance override and the dead provider | `docs-greps.log`: `overrideWith` in all three comments; no `performanceInterceptorProvider` left; `focused-tests.log`: `performance_providers_test` |
| Option B formats the tree | `docs-greps.log`: step 3 runs `format_dart.sh`, and scripts-smoke checks it; `scripts-smoke-run.txt`: `manual-rename` dispatched on the branch, success |
| Unreadable 5xx is retried and served stale | `focused-tests.log`: `a 5xx unreadable body is retried like a readable 5xx`, `a 503 unreadable body falls back to the stale cache entry`, plus the 4xx negatives |

Full suite: `tests.log` (5099 passed, 14 skipped, exit 0). Also clean: `analyze.log`, `format.log` and `check-docs.log`. No PNG was produced (`--no-goldens`).
