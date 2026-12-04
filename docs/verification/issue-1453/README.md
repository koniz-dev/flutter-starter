# Issue 1453 - an unsigned macOS build names the missing Keychain entitlement

PR 1458 was merged as squash commit 401888f6702 on main and verified with Flutter 3.50.1. The criteria were amended after the maintainer decided to keep the data-protection Keychain (see the issue comment).

| Criterion | Artifact |
|---|---|
| 1. The data-protection Keychain stays on macOS; iOS options are unchanged | `keychain-options.log`: no `usesDataProtectionKeychain` override in `lib/`, so the plugin default (`true`) applies. The iOS and macOS accessibility options are untouched in the diff. |
| 2. Real unsigned macOS startup names the cause and offers no retry; a host test pins it and keeps the retry for other errors | `macos-unsigned-boot.log`, with the probe source in `macos-unsigned-boot-probe.dart.txt`: `flutter test -d macos` through `AppHarness`, on a fresh container, with no signing identity. The screen reads "configured incorrectly ... keychain-access-groups entitlement ... (errSecMissingEntitlement, -34018)" and `retry shown: false`. `macos-unsigned-boot-generic-screen.log` is an earlier attempt, a cause-chain check that never fired: it shows the generic "Local data could not be prepared ... Try again ... reinstalling" screen with the retry visible, which is the pre-fix behaviour. `focused-tests.log`: `on macOS a Keychain failing with -34018 names the entitlement, no retry` and `... -25308 keeps the retry`, which run the real entrypoint; the first fails without the `main()` call. It also has the unit tests for the diagnosis and the probe. |
| 3. getting-started.md gives the signing steps; the entitlement comments state the consequence | `docs/guides/onboarding/getting-started.md` (Desktop) and `macos/Runner/*.entitlements` at 401888f6702 |
| 4. Gates | `tests.log` (5111 passed, 14 skipped, exit 0), `analyze.log`, `format.log` |

The macOS run used the branch's first commit. The follow-up commit only moved the probe's delete into a `finally` and added host tests, so the -34018 path (the write throws) behaves the same. No PNG was produced (`--no-goldens`).
