# Issue 1455 - the migration guide checks every write before deleting

PR 1460 was merged as squash commit 928fdb07e27 on main, and verified on that commit with Flutter 3.50.1.

| Criterion | Artifact |
|---|---|
| 1. Every mutation that a removal or a version stamp depends on is checked, through a documented helper | `guide-greps.log`: only the "Bad" example and the test-setup writes still call `storage.set*`/`remove` directly. Every pattern uses `requirePersisted`, which is defined next to `readLegacy` (see `guide-tests.log`: `the guide quotes the helpers ...`). |
| 2. The guide's Step 1 migration, quoted, run over a store that rejects `new_key`: it throws, `old_key` stays, the version stays at 2; the test fails against the old snippet | `guide-tests.log`: `a rejected write fails the migration, keeps the source key and leaves the schema version alone`; `old-snippet-fails.log`: the same test with the old body fails. |
| 3. `canMigrate` reads through `readLegacy` | `guide-greps.log`: `final requiredKey = await readLegacy(storage, 'required_key');` |

Full suite: `tests.log` (5115 passed, 14 skipped, exit 0). Also `analyze.log`. No PNG was produced (`--no-goldens`).
