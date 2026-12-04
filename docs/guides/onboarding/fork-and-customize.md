# Fork and customize

Use this after you copy or fork the template into your own app.

## Minimal path (smallest useful fork)

1. Skim [Repository layout](repository-layout.md) to see which directories matter for your fork.
<!-- strip:strip-tool start -->
2. Remove optional sample modules if you do not need them:
   - Prefer Mason toggles when generating a new app. <!-- strip:bricks line -->
   - Run `dart run tool/strip_sample_features.dart --apply` (see section 3) to remove both **tasks** and **feature_flags** while keeping **auth** and core.
<!-- strip:strip-tool end -->
3. Read [Choose your stack](../../architecture/choose-your-stack.md) to decide what to keep vs swap (network, storage, navigation adapters).
4. Follow sections 1 and 2 below to rename the package, display name and native ids.
5. Turn on Dependabot alerts and security updates for the new repository (section 6). A repository created from a template starts with them off.

## 1. Rename the Dart package

The published package name is `flutter_starter`. Pick a **snake_case** name (e.g. `my_awesome_app`).

<!-- strip:bricks start -->
**Option A — Mason (recommended)**

From the repository root (with [Mason CLI](https://pub.dev/packages/mason_cli) installed):

```bash
dart pub global activate mason_cli 0.1.4
export PATH="$PATH":"$HOME/.pub-cache/bin"   # where pub puts global executables
mason get
mason make flutter_starter_setup
```

`dart pub global activate` installs `mason` into `~/.pub-cache/bin` (on
Windows `%LOCALAPPDATA%\Pub\Cache\bin`), which is often not on `PATH`; the
activate step warns about it, and without the `export` the next line fails
with `mason: command not found`. Add the directory to your shell profile to
keep it, or run the commands as `dart pub global run mason_cli:mason get` and
`dart pub global run mason_cli:mason make flutter_starter_setup` instead.

Answer the prompts for `package_name`, Android `application_id`, iOS `ios_bundle_id`, `app_display_name`, and whether to include optional samples (`tasks`, `feature_flags`).

Run this setup once, before customizing the starter identifiers. It refuses an
already customized package or platform id before generating or changing files.
To correct an id afterwards, use Option B below and the application-id commands
in section 2, substituting your current identifiers for the template defaults.
<!-- strip:bricks end -->

**Option B — Manual** <!-- strip:bricks line -->

1. Change `name:` in `pubspec.yaml`.
2. Replace every `package:flutter_starter/` with `package:<your_package>/` in
   all of these - not only `lib/`, `test/`, `integration_test/` and `tool/`:
   - `examples/` - `flutter analyze` covers it, so a missed file keeps analyze
     red after the rename.
   - `scripts/dev/create_feature.sh` and `scripts/dev/create_feature.ps1` -
     they write the import lines of every feature you scaffold, so a missed
     script produces features that do not compile.
   - `bricks/feature_clean/__brick__/` - the same, for `mason make feature_clean`. <!-- strip:bricks line -->
   - `CONTRIBUTING.md` - its example test imports the package, and your team
     copies it.

   One command for all of them (`perl` behaves the same on macOS and Linux):

   ```bash
   NEW=your_package
   git grep -lz 'package:flutter_starter/' -- lib test integration_test tool \
     examples bricks/feature_clean scripts/dev/create_feature.sh \
     scripts/dev/create_feature.ps1 'docs/*.dart' CONTRIBUTING.md \
     | xargs -0 perl -pi -e "s#package:flutter_starter/#package:${NEW}/#g"
   ```
3. Run `flutter pub get`, then re-sort the imports and reformat - your
   package name sorts differently from `flutter_starter`, so imports may gain
   a `directives_ordering` info, and its different length rewraps some import
   lines, which the pre-commit hook and the Quality gate reject unformatted.
   Re-sort, format and analyze:

   ```bash
   flutter pub get
   dart fix --apply --code=directives_ordering
   ./scripts/dev/format_dart.sh
   flutter analyze   # must exit 0
   ```

   Finish step 2 completely first. If any `package:flutter_starter/` import is
   left, `dart fix` also applies `depend_on_referenced_packages` and adds
   `flutter_starter: any` to `pubspec.yaml` - an unrelated pub.dev package -
   after which `flutter pub get` fails version solving.

   `git grep -n 'package:flutter_starter/' -- '*.dart' '*.sh' '*.ps1'` should
   then list nothing outside `bricks/flutter_starter_setup/`, the setup brick's
   own rename source, if your copy still has it.
4. Search `docs/` for `package:flutter_starter` in fenced code examples and update them if you care about copy-paste accuracy (no rename step rewrites Markdown).

**If you never use Mason:** after renaming, remove **`bricks/`** and **`mason.yaml`** with `dart run tool/strip_sample_features.dart --apply --keep-samples --remove-bricks`. Deleting them by hand breaks `flutter analyze` and `flutter test` because tests import the brick helpers, and leaves dangling documentation links. <!-- strip:bricks line --> <!-- strip:strip-tool line -->
You can also add `--remove-bricks` to whichever strip mode you run; it removes the dependent tests and documentation along with the bricks. <!-- strip:bricks line --> <!-- strip:strip-tool line -->

## 2. Display name and application ids

Option A sets all of these; skip this section if you used it. <!-- strip:bricks line -->
To rename by hand, choose the values and run this from
the repository root once section 1 is done. It rewrites the Dart-side name,
every locale's strings, the Android,
iOS, macOS, Linux, Windows and web runners, the Patrol and fastlane configs,
and the ids FreeRASP checks the running app against - left at the template
values, a wired RASP flags your renamed app as repackaged.

`ANDROID_ID` is also the package of `MainActivity.kt` and the Java Patrol
test runner, so no segment of it may be a Kotlin or Java keyword:
`in.acme.shop`, `com.acme.when` or `com.acme.new` does not compile.

```bash
export NAME='My App'                    # display name
export PACKAGE=my_app                   # the package name from section 1
export ANDROID_ID=com.mycompany.my_app  # Android namespace and applicationId
export APPLE_ID=com.mycompany.myApp     # iOS and macOS bundle identifier
export ORG="${ANDROID_ID%.*}"

# The display name and the template ids, everywhere outside docs/.
git grep -lz -e 'Flutter Starter' -e 'com\.example\.flutter' -- . \
  ':!docs' ':!bricks' ':!LICENSE' ':!.github/workflows/scripts-smoke.yml' \
  | xargs -0 perl -pi -e '
      s/com\.example\.flutterStarter/$ENV{APPLE_ID}/g;
      s/com\.example\.flutter_starter/$ENV{ANDROID_ID}/g;
      s/Flutter Starter/$ENV{NAME}/g'

# The launcher label and Patrol's app name are the display name; in the
# desktop and web runners the bare template name is the binary, window
# and page name. A bare `com.example` (the company and copyright lines)
# becomes ORG; one that starts an id set above, such as an APPLE_ID of
# com.example.myApp, is left alone.
perl -pi -e 's/android:label="flutter_starter"/android:label="$ENV{NAME}"/' \
  android/app/src/main/AndroidManifest.xml
perl -pi -e 's/^(  app_name:) flutter_starter$/$1 $ENV{NAME}/' pubspec.yaml
perl -pi -e 's/flutter_starter/$ENV{PACKAGE}/g; s/com\.example(?!\w|\.\w)/$ENV{ORG}/g' \
  ios/Runner/Info.plist web/index.html web/manifest.json \
  linux/CMakeLists.txt linux/runner/my_application.cc \
  windows/CMakeLists.txt windows/runner/Runner.rc windows/runner/main.cpp \
  macos/Runner/Configs/AppInfo.xcconfig macos/Runner.xcodeproj/project.pbxproj \
  macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme

# MainActivity and the Patrol test runner live in a directory named after
# the Android id, and must stay in the same package.
for src in main/kotlin androidTest/java; do
  mkdir -p "android/app/src/$src/${ANDROID_ID//.//}"
  git mv android/app/src/$src/com/example/flutter_starter/* \
    "android/app/src/$src/${ANDROID_ID//.//}/"
done

flutter gen-l10n
```

Then check nothing is left, and that the app still builds and passes:

```bash
git grep -n -i -e 'flutter starter' -e 'com\.example\.flutter' -- . \
  ':!docs' ':!test' ':!bricks' ':!LICENSE' \
  ':!.github/workflows/scripts-smoke.yml'   # prints nothing
flutter analyze && flutter test
```

`LICENSE` keeps the template's copyright line, as its MIT terms require; add
your own above it. `scripts-smoke.yml` keeps the template name because its
rename jobs check that a rename *from* it worked; they mean nothing after
yours, so delete that workflow or leave it. The `welcome` string in each `lib/l10n/app_*.arb` now reads
"Welcome to My App with Clean Architecture!" - reword it as you like.

<!-- strip:strip-tool start -->
## 3. Strip sample features (optional)

Removing **`tasks`** and **`feature_flags`** gives a smaller tree while keeping **`auth`** and core infrastructure.

Run this before customizing routes, entrypoints or home: the tool replaces
selected files with golden versions. Even committed customizations in those
files can be replaced; a clean commit gives you a recovery point. Review and
commit or stash existing edits first. The tool refuses a dirty Git tree and
modified overwrite targets before deleting anything. `--force` explicitly
bypasses that check and can discard your work. A Git repository with a committed
baseline is required unless you use `--force`.


- **With Mason:** set `include_tasks_sample` and/or `include_feature_flags_sample` to `false` when running `mason make flutter_starter_setup`. <!-- strip:bricks line -->
- **With the strip tool:** from repo root:

```bash
dart run tool/strip_sample_features.dart --apply
flutter pub get
flutter analyze
flutter test
```

Targeted variants:

```bash
# Remove tasks only (keep feature flags)
dart run tool/strip_sample_features.dart --apply --tasks-only

# Remove feature_flags only (keep tasks)
dart run tool/strip_sample_features.dart --apply --feature-flags-only
```

Naming both samples is the same request as naming neither, so
`--apply --tasks-only --feature-flags-only` behaves exactly like a bare `--apply`.

To keep **both** samples and only drop the Mason bricks, use:

```bash
dart run tool/strip_sample_features.dart --apply --keep-samples --remove-bricks
```

All four variants are exercised by [`strip-smoke.yml`](../../../.github/workflows/strip-smoke.yml), which applies each one and then runs `flutter analyze` and `flutter test` over the result.

Then search the kept guides for the removed modules (for example
`git grep -n -i "feature.flag" docs/guides`) and adjust what you find; the strip
does not rewrite prose.

The strip removes itself afterwards - the tool, its golden tree, its workflow
and its tests - since it cannot run twice; `--keep-samples` keeps it.
<!-- strip:strip-tool end -->

## 4. Remove auth sample (advanced)

Follow the canonical [Remove Authentication Feature procedure](../migration/customization-guide.md#remove-authentication-feature).
It covers the session notifier, composition-root restoration, sign-out binding
or action removal, shared test helpers, and documentation consumers. Deleting
only the feature and its tests leaves live dependencies behind.

## 5. Entry documentation

- [Choose your stack](../../architecture/choose-your-stack.md) — Path A vs Path B.
- [Super starter hub](../../architecture/super-starter-hub.md) — full capability map.
- [Contracts and adapter map](../../architecture/contracts-map.md) — swap points.

## 6. Turn on Dependabot alerts

A repository created with "Use this template" gets `.github/dependabot.yml`,
which opens weekly **version update** PRs. It does not get the two settings
that tell you about a **vulnerable** dependency: they belong to the repository,
not to its files, and start off.

In your repository, open **Settings -> Advanced Security** (called *Code
security and analysis* on older layouts) and enable:

- **Dependency graph** - the inventory the other two read. Public repositories
  have it on already.
- **Dependabot alerts** - GitHub compares the dependencies in that graph with
  the GitHub Advisory Database, which covers pub packages, and raises an alert
  under the **Security** tab when a version you resolve has a published
  vulnerability.
- **Dependabot security updates** - for an alert that has a fixed version,
  Dependabot opens a PR that moves to it, without waiting for the weekly
  version updates.

Or, with `gh` logged in as a repository admin:

```bash
gh api -X PUT repos/<owner>/<repo>/vulnerability-alerts
gh api -X PUT repos/<owner>/<repo>/automated-security-fixes
```

What an alert covers: the pub packages in `pubspec.lock`, direct and
transitive. What it does not:

- **GitHub Actions versions.** Keeping the actions in `.github/workflows/`
  current is the job of `dependabot.yml`'s weekly `github-actions` updates,
  and keeping each pin honest is the job of the **Action pins** check (see
  [Deployment summary](../../deployment/summary.md)).
- **Native dependencies** that Flutter plugins add at build time (Gradle,
  CocoaPods, Swift packages). They are not in `pubspec.lock`.
- **Your own code.** An alert is about a published advisory for a version
  you depend on, nothing more.
