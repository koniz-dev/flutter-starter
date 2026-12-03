# Deployment summary

Short checklist before shipping a build from this starter.

## Before you tag or upload

- [ ] Version and build number bumped (`pubspec.yaml`, platform-specific rules).
- [ ] `BASE_URL` / environment matches the target (staging vs production).
- [ ] Release signing configured (Android keystore, iOS certificates/profiles).
- [ ] Store listings, privacy policy, and data safety forms updated (store consoles).
- [ ] [Security checklist](../guides/security/checklist.md) reviewed for production.

## Automation

- **Quality gate:** [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml) — format, analyze, unit tests, and a total line coverage floor (`COVERAGE_MIN_TOTAL`).
- **Coverage (optional cadence):** [`.github/workflows/coverage.yml`](../../.github/workflows/coverage.yml).
- **Dependency updates:** [`.github/dependabot.yml`](../../.github/dependabot.yml) opens weekly PRs for pub packages and GitHub Actions, with minor and patch bumps grouped into one PR per ecosystem. The code generation stack (`build_runner`, `flutter_riverpod`, `riverpod*`, `freezed*`, `json_annotation`, `json_serializable`) is grouped separately and can include majors, because pub moves those packages together. A major there means regenerating the committed generated files. A 0.x minor bump (for example 0.1 → 0.2) can still arrive in the minor-and-patch group, although pub treats it as breaking. `patrol` is excluded because it must be bumped together with the `patrol_cli` version pinned in [`e2e-android.yml`](../../.github/workflows/e2e-android.yml). That exclusion stops a bump of `patrol` alone; when another package's update requires a newer `patrol`, Dependabot moves it anyway, and `test/tooling/dependabot_config_test.dart` fails that PR until the `patrol_cli` pin moves with it. `flutter_launcher_icons` is held on 0.13.x: 0.14.x aborts on a palette (8-bit colormap) PNG logo, which `scripts/dev/setup_branding.sh` would hand it. To stop the PRs, delete `dependabot.yml` (or one of its `updates:` entries). Security updates are a separate repository setting (Settings → Code security).
- **Android toolchain floors:** a new Flutter stable can raise the Gradle, Android Gradle Plugin or Kotlin versions it accepts. [`.github/workflows/build.yml`](../../.github/workflows/build.yml)'s "Android on JDK 25" job builds a debug APK on the tested SDK in [`.github/flutter-version`](../../.github/flutter-version) on every PR that touches `android/`, and weekly in the template repository (a repository created from the template skips the scheduled run: to get it in your own repository, remove `&& github.event.repository.is_template` from that job's `if:` and from the expected value in `test/tooling/android_floor_schedule_test.dart`; or dispatch the workflow with platform `android` and read that job, not the run's conclusion, since the same run also starts the release build, which needs your API URL and fingerprints). It therefore catches a floor your own Android changes break, not one a new stable raises. That early warning comes from [`latest-stable.yml`](../../.github/workflows/latest-stable.yml), which installs the newest stable weekly and runs `tool/check_android_toolchain.dart` plus an Android build; its schedule also runs only in the template repository (drop `|| github.event.repository.is_template` from its `if:` to schedule it in yours, or dispatch it). See the [SDK policy](../guides/flutter-sdk-policy.md) for moving the pin. When it goes red on a floor, raise the version it names - Gradle in `android/gradle/wrapper/gradle-wrapper.properties`, AGP and Kotlin in `android/settings.gradle.kts` - and `androidToolchainFloors` in `tool/check_android_toolchain.dart` to match.
- **Pinned actions:** every `uses:` in `.github/workflows/` names a full commit SHA followed by its release (`actions/checkout@<sha> # v7.0.1`), never a tag. A tag can be moved to another commit by whoever controls the action's repository, and the deploy workflows hand that commit your store, hosting and signing secrets. Dependabot's GitHub Actions updates bump the SHA and the comment together. `dart run tool/check_action_pins.dart` (run under `flutter test` by `test/tooling/workflow_action_pins_test.dart`) parses every workflow and every composite action (`action.yml`) under `.github/` and fails on an unpinned `uses`, however the key is spelled, so pin any action you add the same way. A container image a job or service runs (`container:`, `services.<name>.image`) must likewise be pinned by digest (`postgres:16@sha256:<64 hex>`). The version comment is not taken on trust: the **Action pins** check (`.github/workflows/action-pins.yml`, on any PR touching `.github/`) resolves each tag through the GitHub API and fails when the SHA is not that release's commit, which is what a pin to a commit pushed only to a fork of the action looks like.
- **Workflow lint:** the same workflow's **Workflow lint** job runs [actionlint](https://github.com/rhysd/actionlint), which type-checks every workflow and runs shellcheck on each `run:` script, on any PR touching `.github/`. Quote expansions such as `"$GITHUB_OUTPUT"` in the steps you add; a `# shellcheck disable=` needs the reason on the line above it.
- **Deploy:** [Deployment hub](README.md) lists Android/iOS/web workflows — usually **manual** until you wire secrets and triggers.

## Deeper guides

- [Deployment hub](README.md)
- [Android deployment](android-deployment.md)
- [iOS deployment](ios-deployment.md)
- [Fastlane README](../../fastlane/README.md)
