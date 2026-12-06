# Upgrading This Starter

This guide helps you upgrade your Flutter starter project to newer versions and
handle breaking changes.

**Starter version:** v6.0.1

That line records which release of the starter this copy of the template came
from. It is not your app's version (`version:` in `pubspec.yaml` is yours), and
nothing updates it in your project, so it keeps telling you where you started.
Each release is a tag on the upstream repository with notes on
[its releases page](https://github.com/koniz-dev/flutter-starter/releases), listing every change you may have to make.

`scripts/dev/migration/` **does not exist** in this repository - it is the
convention this guide proposes for migration scripts you or a future release
may add.

## Overview

This starter follows [Semantic Versioning](https://semver.org/):
- **MAJOR** version: Breaking changes
- **MINOR** version: New features (backward compatible)
- **PATCH** version: Bug fixes (backward compatible)

## Version Upgrade Process

### Step 1: Check Current Version

Your starting point is the **Starter version** line at the top of this file,
not `pubspec.yaml`:

```bash
grep -m1 'Starter version' docs/guides/migration/upgrading-this-starter.md
```

Every release is tagged upstream, so you can list and diff what changed since
yours (`v3.0.2` below stands for the version that line shows):

```bash
git remote add upstream https://github.com/koniz-dev/flutter-starter.git
git fetch upstream --tags
git log --oneline v3.0.2..upstream/main      # every upstream commit since
git diff --stat v3.0.2 upstream/main -- lib  # what changed in the code
```

Then read the [release notes](https://github.com/koniz-dev/flutter-starter/releases) from your version onwards. Your own
`CHANGELOG.md` records your project's releases, not the starter's.

### Step 2: Review Breaking Changes

Before upgrading, always check:
1. **[The starter's release notes](https://github.com/koniz-dev/flutter-starter/releases)** - Every release, with what you have to change for each breaking one
2. **Migration Guides** - This document and version-specific guides
3. **Dependencies** - Check for dependency updates

### Step 3: Backup Your Project

Commit or stash your work first: the upgrade should start from a clean
working tree, and a branch records commits, not uncommitted changes.

```bash
# Uncommitted work: commit it, or set it aside (`git stash pop` brings it back)
git stash push --include-untracked -m "before upgrading to vX.Y.Z"

# Mark the commit you are upgrading from. `git branch` does not switch
# branches, so the working tree stays as it is.
git branch backup-before-upgrade

# Or create a full backup, uncommitted files included
cp -r . ../flutter_starter_backup
```

### Step 4: Update Dependencies

```bash
# Install the exact tested SDK from .github/flutter-version
./scripts/dev/check_flutter_version.sh

# Update dependencies
flutter pub upgrade

# Or raise one constraint (pub upgrade never changes pubspec.yaml constraints)
flutter pub add flutter_riverpod:^3.4.3
```

### Step 5: Run Migration Scripts (if any)

No migration scripts ship with this starter today; `scripts/dev/migration/`
does not exist. When a release adds one, its release notes name the script and
you run it from the repository root:

```bash
# Only if the release notes say a script exists
ls scripts/dev/migration/ 2>/dev/null || echo "no migration scripts in this version"
```

### Step 6: Fix Breaking Changes

Follow the breaking changes section below for your target version.

### Step 7: Test Your Application

```bash
# Run tests
flutter test

# Run on device
flutter run

# Check for linter errors
flutter analyze
```

## Breaking Changes by Version

### v6.0.0 to v6.0.1

This patch updates the tested lockfile to `go_router` 18.1.5, `material_ui`
1.12.0 and `very_good_analysis` 11.1.0. The tested Flutter 3.50.1 / Dart 3.14.0
SDK, declared Dart 3.13 / Flutter 3.47 dependency floors and app version are
unchanged. The lockfile now requires Dart 3.14 because of the lint package;
use the pinned SDK to reproduce the tested dependency graph.

`very_good_analysis` deliberately keeps its `^11.0.0` constraint: Dart 3.13 can
resolve the compatible 11.0.0 lint release, while the pinned SDK uses the
committed 11.1.0 release. Resolving on an older SDK changes the lockfile and does
not reproduce the pinned gates. See the [SDK policy](../flutter-sdk-policy.md).

On the pinned SDK, the new `future_sync_value` lint may flag synchronous values
in your code. Run `dart fix --apply --code=future_sync_value` and inspect the
diff, then run the usual format, analyzer and test gates. `Future.syncValue`
already exists on Dart 3.13. Keep `Future.value` when its argument can itself be
a Future: that constructor also flattens asynchronous results. The patch changes
only constructions the lint identified as synchronous, preserving public APIs.

`material_ui` 1.12.0 also changes the default Material 3 dialog, modal-sheet and
drawer scrim fallback from 54% to 32% opacity using `ColorScheme.scrim`, and
exposes drawers with dialog semantics. Review your own visual/semantics baselines
if they assert those defaults. The starter does not override the new defaults.

### v5.0.3 to v6.0.0

This major release includes API removals and behavior changes. Keep your app's
`pubspec.yaml` version; the starter marker is independent. Install the exact
Flutter SDK named by `.github/flutter-version` (3.50.1 for this release), then
resolve the committed lockfile with `flutter pub get`. Review the upstream tag
diff before porting changes into a customized app.

#### Removed APIs and storage contracts

- Remove `secureStorageService:` from calls to `ApiClient`. Tokens come from
  `authInterceptor.tokenStore`.
- Replace reads or overrides of `iStorageServiceProvider` with
  `storageServiceProvider` for the concrete default store, or
  `keyValueStoreProvider` for the preferences contract.
- `StorageMigrationService.storageService` and `.secureStorageService` now
  expose `IStorageService`. Keep your own adapter reference for concrete-only
  methods. For replacement backends, follow the complete initialization and
  provider recipe in the [storage migration guide](../features/storage-migration-guide.md).
- Replace `performanceInterceptorProvider` reads with an explicitly constructed
  `PerformanceInterceptor(performanceService: ref.watch(performanceServiceProvider))`
  if you need a separate interceptor. For the default client, override
  `performanceServiceProvider` in `createAppContainer`; the client creates its
  own interceptor. See the [performance guide](../performance/optimization-guide.md).

#### Stable performance names

Every `State` using `PerformanceScreenMixin` must override `screenName`, for
example `String get screenName => 'checkout';`. The getter no longer falls back
to a runtime type that release obfuscation can change. Repository and use case
mixins now use `performanceErrorType(Failure)`; override that method to give
custom failures stable names. Avoid personal identifiers in trace attributes.

#### Custom HTTP chains and release configuration

The default `ApiClient` already installs the new cache fallback order. If you
assemble Dio interceptors yourself, register `cache.staleFallback` after retry,
logging and performance interceptors, and before `ErrorInterceptor`. A stale
response now arrives after retries have failed (about 7 to 8.5 seconds with the
default backoff); a successful retry takes precedence.

Pinned releases reject malformed `API_SSL_FINGERPRINTS` at startup. Supply
SHA-256 values containing 64 hexadecimal digits after removing optional colons,
without the `SHA256 Fingerprint=` prefix. Debug and profile behavior is unchanged.
See the [security implementation guide](../security/implementation.md).

If you replace the Dio transformer, wrap it in `UnreadableBodyTransformer`.
An unreadable JSON response now reports `UNREADABLE_RESPONSE` with its HTTP
status; transient refresh errors keep their original cause. Update code that
previously matched `UNKNOWN_NETWORK_ERROR` for those cases. A rejected refresh
ends the session even when its response body cannot be parsed.

#### Existing generated features and copied recipes

Updating the generators does not rewrite slices you generated earlier. Compare
your notifier with a freshly generated slice: watch `sessionEpochProvider` in
`build()`, invalidate the load token on rebuild, and guard each asynchronous
completion with `ref.mounted`, the captured session epoch and the request token.
This prevents a previous session or an older overlapping request from publishing
state. Port the generated provider tests as well; see
[adding features](../../api/examples/adding-features.md).

Review copied storage migrations for strict legacy reads and checked write/removal
results before advancing the schema. Copied UI auth guards must observe session
state; copied session-timeout trackers must check elapsed time on resume. These
recipes and other adopter actions are detailed in the
[release notes](https://github.com/koniz-dev/flutter-starter/releases).

Some unused localization getters were removed. If your app uses one, restore its
key in every ARB file and regenerate localizations. Locale resolution now retains
the device region, so compare supported language choices by `languageCode`.
Tests replacing `OptimizedImage.debugPreloader` must accept its new named `image`
argument. Review the release notes for the full list of affected getters and
image helper changes.

#### Verification and coverage configuration

If you customized the total coverage floor in `ci.yml`, move that value to
`COVERAGE_MIN_TOTAL` in `scripts/test/quality_gate_config.sh`. CI and the local
full gate read that shared file; an environment override no longer changes the
floor. The weekly per-layer workflow has its own configuration.

Run `./scripts/dev/check_flutter_version.sh`, then
`./scripts/dev/audit_template.sh --ci --seed 1475` after porting the changes.
Also exercise your backend, native signing and any vendor adapters in your app's
own environment. On macOS, configure signing and Keychain entitlements as
explained in [getting started](../onboarding/getting-started.md).

### v4 to v5 (starter v5.0.0)

The [v5.0.0 release notes](https://github.com/koniz-dev/flutter-starter/releases/tag/v5.0.0)
list every breaking change with what it asks of you. Three of them need more
than copying the changed files:

1. **Add the standalone UI packages.** Material and Cupertino widgets now come
   from `material_ui` and `cupertino_ui`, which are new dependencies, not
   version bumps: `flutter pub get` does not add them. Add both to
   `pubspec.yaml`, then switch your imports as described under
   [Standalone UI libraries](#standalone-ui-libraries-on-flutter-350):

   ```yaml
   dependencies:
     cupertino_ui: ^1.1.6
     material_ui: ^1.11.0
   ```

2. **Move iOS to the UIScene lifecycle - both halves.** `ios/Runner/AppDelegate.swift`
   conforms to `FlutterImplicitEngineDelegate` and registers plugins in
   `didInitializeImplicitFlutterEngine`, and `ios/Runner/Info.plist` gains a
   `UIApplicationSceneManifest` entry whose scene delegate is
   `FlutterSceneDelegate`. If you have a custom `AppDelegate`, carry your code
   into the new shape **and** copy the `UIApplicationSceneManifest` block from
   the starter's `Info.plist`; the AppDelegate change alone is incomplete. See
   [iOS deployment](../../deployment/ios-deployment.md).
3. **Give release builds an API URL.** `scripts/ci/build_all.sh` and the
   manual `build.yml` refuse a staging or production build without
   `BASE_URL_STAGING` / `BASE_URL_PRODUCTION` (or `build.yml`'s `base_url`
   input); there is no `api.example.com` fallback any more.

#### Standalone UI libraries on Flutter 3.50

The starter imports Material widgets from `package:material_ui/material_ui.dart`
and Cupertino widgets from `package:cupertino_ui/cupertino_ui.dart`. Both are
explicit dependencies. Update custom widgets, theme extensions and design-token
implementations to use the same imports: SDK and standalone `ThemeData`,
`ColorScheme` and other design-library types have different identities.

Keep using `AppLocalizations.delegate` for application strings. For a standalone
`MaterialApp`, add `...GlobalMaterialLocalizations.delegates` from `material_ui`;
this includes the matching Material, Cupertino and framework widget delegates.
The starter configures the SDK generator through the `header` in `l10n.yaml`.
It binds the generated global-delegate names to the two standalone delegate
adapters in `lib/core/localization/`, so
`AppLocalizations.localizationsDelegates` also supplies the correct UI types.
Keep this header when regenerating translations with `flutter gen-l10n`; do not
edit the generated files. Its relative imports survive package renaming. If you
move the generated output directory, update those paths too.

An explicit delegate list works as well:

```dart
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const delegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
```

Check third-party UI packages during migration. A legacy widget that reads the
old Material theme/localizations may need the temporary compatibility bridge in
`MaterialApp.builder`; a bridge does not convert public API argument types.
See the [Flutter migration guide](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)
for package interoperability details. The starter does not install a bridge for
widgets that do not need one.

### Already current: riverpod_generator 4 and Freezed 4

The starter generates code with `riverpod_generator` 4, `riverpod_annotation`
4 and `freezed` 4. Code carried over from an older copy needs two changes:

- **Generated providers are no longer `const`.** An alias such as
  `const AuthNotifierProvider authNotifierProvider = authProvider;` no longer
  compiles ("Const variables must be initialized with a constant value");
  declare it `final`. Anything that put a generated provider inside a `const`
  list or constructor call needs the same change.
- **Freezed no longer accepts `final` on a constructor parameter.** Dart 3.13
  removed that syntax, so `@unfreezed` can no longer make a single field
  immutable that way.

After pulling the upgrade, regenerate:
`dart run build_runner build --delete-conflicting-outputs`.

### Already current: Riverpod 3 and `failureCallback:`

Both changes below are **already in this starter** - `pubspec.yaml` depends on
`flutter_riverpod` 3.x, and `Result.when` in
`lib/core/utils/result.dart` takes `failureCallback:`. They are kept here for
anyone carrying code from an older copy of the template.

#### Riverpod 3.0 Migration

**Change:** Riverpod 2.x to 3.0

**Before:**
```dart
final counterProvider = StateNotifierProvider<CounterNotifier, int>(
  (ref) => CounterNotifier(),
);
```

**After:**
```dart
final counterProvider = NotifierProvider<CounterNotifier, int>(
  CounterNotifier.new,
);
```

**Migration Steps:**
1. Replace `StateNotifierProvider` with `NotifierProvider`
2. Replace `StateNotifier` with `Notifier`
3. Update `build()` method signature
4. Leave `ref.read(provider.notifier)` call sites as they are: they work unchanged with `Notifier`

**Script:** none ships; the steps above are manual.

#### Result Pattern Update

**Change:** `Result.when`'s failure parameter is `failureCallback:`

**Before:**
```dart
result.when(
  success: (data) => ...,
  failure: (failure) => ...,
);
```

**After:**
```dart
result.when(
  success: (data) => ...,
  failureCallback: (failure) => ...,
);
```

**Migration Steps:**
1. Find all `result.when(` occurrences
2. Replace `failure:` with `failureCallback:`

**Script:** none ships; the steps above are manual.

## Migration Scripts

### Creating Migration Scripts

There are no migration scripts in this repository yet, and no
`scripts/dev/migration/` directory. The convention below is what to follow if
you add one - create the directory as part of that change.

**Example Script Structure:**
```dart
// scripts/dev/migration/migrate_to_v3.0.0.dart
import 'dart:io';

void main() {
  print('Migrating to v3.0.0...');
  
  // 1. Update dependencies
  _updateDependencies();
  
  // 2. Update code patterns
  _updateCodePatterns();
  
  // 3. Update configuration
  _updateConfiguration();
  
  print('Migration complete!');
}

void _updateDependencies() {
  // Update pubspec.yaml
  final pubspec = File('pubspec.yaml');
  // ... update logic
}

void _updateCodePatterns() {
  // Find and replace code patterns
  // ... update logic
}
```

### Running Migration Scripts

```bash
# Make script executable (after you have created it)
chmod +x scripts/dev/migration/migrate_to_v3.0.0.dart

# Run script
dart scripts/dev/migration/migrate_to_v3.0.0.dart

# Or with Flutter
flutter pub run scripts/dev/migration/migrate_to_v3.0.0.dart
```

## Common Upgrade Scenarios

### Scenario 1: Minor Version Update (e.g., 1.0.0 → 1.1.0)

**Steps:**
1. Update dependencies: `flutter pub upgrade`
2. Review the starter's changelog for new features
3. Test your application
4. No breaking changes expected

### Scenario 2: Major Version Update (e.g., 1.0.0 → 2.0.0)

**Steps:**
1. Backup your project
2. Review breaking changes in the starter's changelog
3. Update dependencies: `flutter pub upgrade`
4. Run migration scripts (if available)
5. Fix breaking changes manually
6. Update your code to use new APIs
7. Run tests: `flutter test`
8. Test on device: `flutter run`
9. Fix any issues

### Scenario 3: Flutter SDK Update

**Steps:**
1. Follow the [tested SDK upgrade procedure](../flutter-sdk-policy.md#upgrade-the-tested-release); update the explicit version source and install that release.
2. Check for breaking changes in Flutter release notes
3. Update dependencies: `flutter pub upgrade`
4. Fix any Flutter SDK breaking changes
5. Test your application

### Scenario 4: Dependency Update

**Steps:**
1. Check dependency changelog
2. Update in `pubspec.yaml`
3. Run: `flutter pub get`
4. Check for breaking changes
5. Update code if needed
6. Test your application

## Automated Upgrade Checklist

Use this checklist for each upgrade:

- [ ] **Backup Project**
  - [ ] Create backup branch
  - [ ] Commit current state

- [ ] **Review Changes**
  - [ ] Read the starter's changelog
  - [ ] Review breaking changes
  - [ ] Check dependency updates

- [ ] **Update Dependencies**
  - [ ] Update Flutter SDK (if needed)
  - [ ] Update dependencies: `flutter pub upgrade`
  - [ ] Check for conflicts

- [ ] **Run Migration Scripts**
  - [ ] Check for available scripts
  - [ ] Run migration scripts
  - [ ] Verify script results

- [ ] **Fix Breaking Changes**
  - [ ] Update deprecated APIs
  - [ ] Fix compilation errors
  - [ ] Update tests

- [ ] **Test Application**
  - [ ] Run linter: `flutter analyze`
  - [ ] Run tests: `flutter test`
  - [ ] Test on device: `flutter run`
  - [ ] Test on multiple platforms

- [ ] **Update Documentation**
  - [ ] Update your project's README
  - [ ] Update code comments
  - [ ] Document any custom changes

## Version-Specific Guides

What each release changes - every breaking change with what you have to do -
is in its notes on the
[releases page](https://github.com/koniz-dev/flutter-starter/releases); start
from the release after the **Starter version** at the top of this file. A
release that needs more than its notes can say gets a guide in this directory,
listed here; none has needed one yet.

## Troubleshooting Upgrades

### Issue: Dependency Conflicts

**Solution:**
```bash
# Check dependency tree
flutter pub deps

# Resolve conflicts manually in pubspec.yaml
# Use dependency_overrides if necessary
```

### Issue: Compilation Errors

**Solution:**
1. Check error messages
2. Review breaking changes
3. Update code to use new APIs
4. Check migration guides

### Issue: Tests Failing

**Solution:**
1. Update test mocks
2. Update test expectations
3. Check for API changes
4. Review test documentation

### Issue: Runtime Errors

**Solution:**
1. Check logs for errors
2. Review breaking changes
3. Update error handling
4. Test on clean project

## Best Practices

### 1. Stay Up-to-Date

- Regularly check for updates
- Review the starter's changelog
- Test updates in a separate branch

### 2. Incremental Upgrades

- Don't skip major versions
- Upgrade one version at a time
- Test after each upgrade

### 3. Use Version Control

- Commit before upgrading
- Create backup branches
- Tag stable versions

### 4. Document Custom Changes

- Keep track of custom modifications
- Document why changes were made
- Consider contributing back

### 5. Test Thoroughly

- Run all tests
- Test on multiple platforms
- Test critical user flows

## Getting Help

If you encounter issues during upgrade:

1. **Check Documentation**
   - Review this guide
   - Check the starter's changelog
   - Review migration guides

2. **Search Issues**
   - Check GitHub issues
   - Search for similar problems

3. **Ask for Help**
   - Create a GitHub issue
   - Provide error messages
   - Include version information

## Related Documentation

- [The starter's release notes](https://github.com/koniz-dev/flutter-starter/releases) - Every release, including what each breaking change asks of you
- [Getting Started](../onboarding/getting-started.md) - Initial setup
- [Understanding the Codebase](../onboarding/understanding-codebase.md) - Architecture overview
- [Common Tasks](../features/common-tasks.md) - Common development tasks
