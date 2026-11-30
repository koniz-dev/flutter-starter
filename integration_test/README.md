# Integration tests (Patrol)

This directory sits at the **repository root** on purpose: that matches the [Flutter integration-test layout](https://docs.flutter.dev/testing/integration-tests) (`integration_test/` next to `lib/` and `test/`), not inside `lib/`.

End-to-end tests here drive a **real app** on a device or emulator (unlike `test/`, which runs on the host VM).

## Prerequisites

```bash
dart pub global activate patrol_cli 4.9.0
flutter pub get
```

## Running locally

From the repository root:

```bash
./scripts/test/run_e2e_tests.sh
```

Or target one file:

```bash
patrol test --target integration_test/app_e2e_test.dart
```

## Never use `pumpAndSettle` here

Use Patrol's `waitUntilVisible` instead. `pumpAndSettle` cannot work on a device, and this is not a quirk of this app.

`pumpAndSettle` is a `do { pump } while (binding.hasScheduledFrame)` loop ([`widget_tester.dart:721`](https://github.com/flutter/flutter/blob/stable/packages/flutter_test/lib/src/widget_tester.dart)). It exits only on a frame where nothing further is scheduled.

Patrol's `PatrolBinding` extends `LiveTestWidgetsFlutterBinding` (`patrol/lib/src/binding.dart:43`). In that binding, `handleDrawFrame` ends with:

```dart
} else if (framePolicy != LiveTestWidgetsFlutterBindingFramePolicy.benchmark) {
  platformDispatcher.scheduleFrame();
}
```

(`flutter_test/lib/src/binding.dart:2823-2825`)

The `else` branch is taken for every frame the test did not itself pump. On a device, vsync delivers those continuously, so each one schedules the next. A frame is therefore *always* pending, `hasScheduledFrame` is never false, and the loop cannot exit — it runs until the timeout and throws `pumpAndSettle timed out`, no matter how idle the app is.

The one policy that does not re-arm is `benchmark`, and `pumpAndSettle` explicitly rejects it (`widget_tester.dart:700-710`, "hasScheduledFrame is never set to true ... pumpAndSettle() cannot be used"). So there is no frame policy under which this works: either frames are always scheduled, or they are never scheduled.

This is upstream Flutter behaviour, deliberate for live bindings, and not something this repository can remove. The cost is only that device tests must poll instead of waiting for quiescence. **On the host VM (`flutter test`) `pumpAndSettle` is fine**, including on the full app — `test/main_test.dart` pumps `MyApp` and settles as a standing regression guard.

## Stable selectors

Do not rely on translated button labels for critical steps. Use `ValueKey`s from [`lib/core/constants/ui_keys.dart`](../lib/core/constants/ui_keys.dart) (e.g. `e2e_login_submit`, `e2e_home_content`).

The single target registers these flows, with setup that also handles a
previously authenticated installation:

1. **A smoke test** — the app boots to a usable login screen. It is not a token test: reaching a rendered login screen exercises the native Patrol harness, app bootstrap, the Riverpod scope, the router, and localization.
2. **The session lifecycle** — sign in, boot a fresh app container and restore home, sign out, boot again and stay signed out, then sign in again. With no backend configured, the debug build uses the demo account. With `BASE_URL`, it sends the documented sample credentials to that API, which must accept them.
3. **Task CRUD and persistence** — create, edit and complete a task, boot again and verify its title, description and completion, delete it and boot again to verify deletion. The scenario runs twice on the same installation, exercising rerun cleanup as well as a fresh start. <!-- strip:tasks line -->

The shared [app harness](helpers/app_harness.dart) unmounts the root, disposes
the provider container, reloads native preferences and runs production bootstrap
with a new container. This is an in-process persisted boot boundary: Patrol
keeps running in the native process. The secure store is read again through its
native backend. A host regression in
[`test/e2e_app_harness_test.dart`](../test/e2e_app_harness_test.dart) also verifies
fresh container identity, disposal, session restore and logout.

Actions use `SettlePolicy.noSettle` and poll visible outcomes. The harness
restores the test runner's exception handlers after bootstrap so test failures
reach Patrol ([Patrol initialization guidance](https://patrol.leancode.co/documentation)).

Run the same target with either configuration:

```bash
# no backend: signs in through the demo account
patrol test --target integration_test/app_e2e_test.dart

# against your API, reachable from the device
patrol test --target integration_test/app_e2e_test.dart --dart-define=BASE_URL=https://api.example.com
```

Removing tasks deletes its scenario and replaces the target with the common auth flows: `tool/golden/stripped/integration_test/app_e2e_test.dart` for both samples, or `tool/golden/no_tasks/integration_test/app_e2e_test.dart` for tasks only. Removing only feature flags keeps the full target. Update these target copies together when changing common flows. <!-- strip:strip-tool line -->

## CI

The workflow fails the job unless every collected test ran and passed: the summary must report a non-zero `Total:`, `Failed: 0`, `Skipped: 0` and `Successful:` equal to `Total:` ([`scripts/test/check_patrol_summary.sh`](../scripts/test/check_patrol_summary.sh), which `run_e2e_tests.sh` applies locally too). These were real false-green paths: `patrol test` exits 0 on an empty or fully skipped test set, and piping its output without `pipefail` swallowed a genuine failure. A green run here is now meaningful.

Patrol does **not** run on pull requests. Use **GitHub Actions → E2E Android (Patrol) → Run workflow** (see [`.github/workflows/e2e-android.yml`](../.github/workflows/e2e-android.yml)); the template repository also runs it weekly on a schedule, which a repository created from the template skips. It needs no backend: built without `BASE_URL`, the login flow signs in through the offline demo account.

## More context

- [Testing summary](../docs/guides/testing/testing-summary.md)
- [Repository layout](../docs/guides/onboarding/repository-layout.md)
