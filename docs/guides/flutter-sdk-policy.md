# Tested Flutter SDK and upstream compatibility

[`.github/flutter-version`](../../.github/flutter-version) is the source of the
exact tested Flutter release. The shared
[setup action](../../.github/actions/setup-flutter/action.yml) reads it, installs
that stable release and verifies the active SDK. Quality gate, Strip, docs,
coverage, Android/iOS/Web builds, deploy and developer smoke workflows use it.
The numeric SDK floors in `pubspec.yaml` describe dependency compatibility;
they do not mean every newer SDK has been validated against the committed lock.

## Local setup

From the repository root, read the release to install:

```bash
./scripts/dev/check_flutter_version.sh --print
```

Install that exact release using the official Flutter SDK archive or your SDK
manager, then put its `bin` directory first on `PATH` for this shell. This does
not require replacing another project's global SDK. Check before resolving
dependencies or running the local gate:

```bash
./scripts/dev/check_flutter_version.sh
flutter pub get
./scripts/dev/audit_template.sh --ci
```

The checker fails on a different/unrecognized SDK without modifying project
files. `--print` does not need Flutter installed. On Windows use Git Bash for
the shell commands. The audit's `--ci` mode still requires a clean committed
tracked tree; commit intentional migration changes before the final audit.

An older SDK can satisfy the package floor while rewriting SDK-pinned lock
entries. Switch to the tested release before deciding whether a lock diff is a
project change. Do not commit an accidental downgrade or revert an intentional
SDK migration into an unrelated feature.

## Lint package compatibility

The `very_good_analysis` constraint remains `^11.0.0` so the declared Dart 3.13
floor can resolve its compatible lint release. The tested Dart 3.14 lock uses
11.1.0, which requires Dart 3.14 and enables `future_sync_value`. The committed
lockfile therefore records Dart 3.14 even though another compatible graph can
resolve on Dart 3.13. Use the exact tested SDK for contribution gates; do not
raise the lint constraint to `^11.1.0` without also reviewing the declared SDK
floor and adopter migration. Dependabot ignores version proposals at 11.1.0
and above for this package until that intentional floor migration; remove the
matching ignore entry when raising the floor. Manual lock updates on the pinned
SDK still require the normal gates. See the
[patch migration notes](migration/upgrading-this-starter.md#v600-to-v601).

## Latest stable compatibility

[`latest-stable.yml`](../../.github/workflows/latest-stable.yml) intentionally
floats the stable channel. Its job is named **Latest stable compatibility
(host + Android)**, with no pull-request trigger and no `Quality gate` name.
It runs weekly in the template repository; forks skip the schedule unless they
remove the template guard. Manual dispatch works in either repository.

The job records the tested and actual SDK, runs the full local CI audit
(dependency resolution, codegen drift, formatting, analyzer, randomized tests,
full-library coverage/floor and tracked-tree checks), then checks Android
toolchain floors and builds a debug APK on JDK 25. An audit failure retains its
exit status and log artifact. It neither publishes nor deploys an app. Its
conclusion is independent of pinned PR validation: a green canary cannot replace
the required Quality gate; a red canary reports an upstream compatibility gap
without changing the SDK used by unrelated PRs.

Run it from Actions → Latest stable compatibility → Run workflow, or:

```bash
gh workflow run latest-stable.yml --ref main
```

## Upgrade the tested release

1. Inspect the canary outcome and Flutter release notes. Install the proposed
   exact release in a separate SDK directory/shell and update only
   `.github/flutter-version` as the version source.
2. Run the checker and `flutter pub get`. Inspect and commit intentional
   `pubspec.lock`, analyzer, native project and other SDK migrations. A new
   dependency floor must agree in `pubspec.yaml` and the lock; do not relax
   constraints or discard migrations to make the gate green.
3. Regenerate annotated code with `dart run build_runner build -d` and
   localizations with `flutter gen-l10n`. Review the generated diffs and fix
   changed APIs/lints. Include native Gradle/AGP/Kotlin/Pods migrations when
   required by the new SDK.
4. Commit the reviewed migration, run the clean-tree full local audit and all
   current-head PR checks on the proposed release. Exercise the Android build,
   the Strip/rename variants and any affected platform build/smoke workflows.
   The default local audit alone omits CI coverage/randomization checks.
5. Dispatch latest-stable compatibility and record its actual SDK/outcome;
   it may already be testing a newer release than the proposed pin. Merge the
   version and migration together only after the pinned gate passes, and
   document changes adopters must apply.

Keep the upstream canary floating after an upgrade. Do not fix a canary failure
by quietly unpinning the primary setup or making the canary a required PR job.
