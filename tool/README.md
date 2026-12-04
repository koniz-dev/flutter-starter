# Tool (Dart)

Maintenance utilities run with `dart run` from the **repository root**.

## `check_docs.dart`

Documentation integrity checker. Seven checks, all of which had silently rotted:

- **Links and anchors** in every non-ignored `*.md` (less the
  `docCheckExclusions` list in `doc_fences.dart`): every relative path
  resolves inside the repository, and every
  `#fragment` matches a heading slug in the target file (GitHub's slug rules,
  including duplicate `-1` suffixes).
- **Emoji** in `docs/`, `CLAUDE.md` and `.claude/`, per the convention stated in
  `CLAUDE.md`. `README.md` and `CONTRIBUTING.md` are exempt (they predate it).
- **Constructor signatures** (`doc_signatures.dart`): any fenced block preceded
  by `<!-- signature: <source path> <ConstructorName> -->` must list exactly the
  parameters that constructor declares - positional, `[optional]` and
  `{named}`, on one line or many - in order, with the same types, `required`
  markers and defaults. A super- or field-formal (`super.code`) is compared by
  kind, name, `required` and default only, since docs write the reader-facing
  type. Added after `docs/api/core/network.md` documented an `AuthInterceptor` parameter
  that never existed while missing three that did.
- **Symbol existence** (`doc_symbols.dart`): every
  `<!-- symbol: <source path> <identifier> -->` directive must name an
  identifier that file actually declares. Added after
  `docs/architecture/contracts-map.md` -
  the document an adopter follows to swap an implementation - cited
  `tasksControllerProvider` and `FirebaseFeatureFlagsRemoteDataSource`, neither
  of which has ever existed anywhere in the repository.
- **`.env` setup runs** (`doc_env_runs.dart`): in `README.md`,
  `CONTRIBUTING.md` and `docs/`, the first `flutter run` or `flutter build`
  after a `cp .env.example .env` line must pass `--dart-define-from-file`
  (or explicit `--dart-define=` flags). `.env` is not an asset, so a plain run
  ignores the file it just told the reader to fill in. Added after README's
  Quick Start and CONTRIBUTING did exactly that.
- **`--dart-define` keys** (`doc_dart_defines.dart`): every
  `--dart-define=<KEY>=` in a fenced block of any non-ignored `*.md` names a
  key of `DartDefines.values` (`lib/core/config/dart_defines.dart`), the only
  table a define reaches the app through. Added after the security guide
  built production with a key nothing read.
- **`flutter test` paths** (`doc_test_paths.dart`): every path argument of
  `flutter test` in a fenced block of any non-ignored `*.md`
  exists, after joining continued lines and skipping flags, `:line` suffixes and
  placeholders (`<...>`, `path/to`). Added after CONTRIBUTING named a test
  file that did not exist.

The `.env`-run, `--dart-define` and test-path checks find fenced blocks
through `doc_fences.dart`: a fence closes only on a line of its opening
character, at least as long, with nothing else on it, so a ```` ``` ```` line
inside a `~~~` or four-backtick block is content.

```bash
dart run tool/check_docs.dart               # all checks
dart run tool/check_docs.dart --links       # links and anchors only
dart run tool/check_docs.dart --emoji       # emoji only
dart run tool/check_docs.dart --signatures  # constructor signatures only
dart run tool/check_docs.dart --symbols     # symbol existence only
dart run tool/check_docs.dart --env-runs    # .env setup runs only
dart run tool/check_docs.dart --dart-defines  # --dart-define keys only
dart run tool/check_docs.dart --test-paths  # flutter test paths only
```

Exits 1 and prints `file:line` for every problem. CI runs it whole as
**Docs check** (`.github/workflows/docs-check.yml`) on any PR touching
markdown. Every check except the emoji one also runs under `flutter test` -
links and anchors (`test/docs/doc_links_test.dart`), signatures
(`doc_signatures_test.dart`), symbols (`doc_symbols_test.dart`), `.env` runs
(`doc_env_runs_test.dart`), `--dart-define` keys (`doc_dart_defines_test.dart`)
and test paths (`doc_test_paths_test.dart`) - so `scripts/dev/audit_template.sh`
and the **Quality gate** fail on them too, a markdown-only PR included (the
gate runs the tests that read markdown). That is deliberate: a constructor
gaining a parameter, or an identifier deleted from `lib/`, is a `lib/` change
Docs check never sees. Only the emoji check is Docs check's alone.

### The `symbol:` directive

```markdown
<!-- symbol: lib/core/di/providers.dart apiClientProvider -->
<!-- symbol: lib/core/network/api_client.dart ApiClient.responseCache -->
```

One directive per asserted identifier: a top-level name, or `Type.member` for a
member. It takes no fenced block and says
nothing about the shape of the declaration - only that the name is declared in
that file. Accepted forms: `class` in every modifier spelling, `mixin`, `enum`,
`extension`, `extension type`, `typedef`, a top-level
`final`/`const`/`late`/`var`, and a top-level function. For `Type.member`: a
named or factory constructor, method, getter, setter or field written directly
in that type's body - not an inherited member, and not a call inside a method
body.

Two properties worth knowing:

- **Generated output counts.** `goRouterProvider` and `authProvider`
  exist only in a `.g.dart`, so a
  checker that skipped generated files would skip the identifiers an adopter is
  most likely to get wrong. Name the `.g.dart` path.
- **Inline code spans are not scanned, deliberately.** The swap map's cells mix
  identifiers, paths and prose; a heuristic would either miss the phantom or
  drown the author in false positives. The directive is verbose and exact,
  which is the right trade for a document whose whole job is being exact.

Directives inside a fenced block are ignored, so this section does not check
itself.

<!-- strip:strip-tool start -->
`strip_sample_features.dart` deletes any directive naming a path it removed,
so a stripped tree does not fail `test/docs/doc_symbols_test.dart` over a
feature that is no longer there.
<!-- strip:strip-tool end -->

<!-- strip:strip-tool start -->
## `check_action_pins.dart`

Fails when a workflow under `.github/workflows/`, a composite action
(`action.yml` / `action.yaml`) anywhere under `.github/`, or a local action a
workflow reaches through `uses: ./<path>` (wherever it lives) runs an action
that is not pinned to a full commit SHA followed by its release as a comment
(`uses: owner/repo@<40-hex sha> # vX.Y.Z`). Local `./` actions and
`docker://...@sha256:` images are exempt. Container images (`jobs.<id>.container`, `services.<name>.image`, and a
Docker action's `runs.image: docker://...`) must be pinned by digest
(`<image>@sha256:<64 hex>`); a Docker action built from its own `Dockerfile` is
accepted, and that Dockerfile's `FROM` lines are not checked. File names are matched case-insensitively (`Release.YML`,
`Action.yml`), since a case-insensitive runner file system loads them. It parses the YAML, so a `uses` key
written in a flow mapping, quoted, or as `uses :` is checked like any other. The
version must be the line's own comment and a plain release tag (`v1.2.3`,
`1.2`, `v1.2.3-rc.1`; no `/`, `..`, `?` or `#`): in a flow mapping, put `uses` last
(`- {name: x, uses: owner/repo@<sha>} # vX.Y.Z`), since a `#` inside another
key's value is not a comment.

```bash
dart run tool/check_action_pins.dart
```

Exits 1 and prints `file:line: uses: <target>` for every unpinned action, and
for every `uses: ./<path>` that has no `action.yml` / `action.yaml`.
`test/tooling/workflow_action_pins_test.dart` runs it under `flutter test`, so
the Quality gate enforces it.

```bash
dart run tool/check_action_pins.dart --verify-tags
```

Also resolves each version comment's tag in `owner/repo` through `gh api`
(annotated tags peeled) and fails when the pinned SHA is not that tag's commit,
for example a commit pushed only to a fork of the action. Exits 1 on a
mismatch or a missing tag, 2 when the API cannot be asked. It needs `gh`
logged in, so it is not part of `flutter test`; the **Action pins** workflow
(`.github/workflows/action-pins.yml`) runs it on any change under `.github/`.

## `strip_sample_features.dart`

Removes sample **`tasks`** and **`feature_flags`** modules (and related tests) and **copies rewired sources from `tool/golden/<variant>/`**: `stripped/` when both samples go (mirrors files under `lib/` and `integration_test/`), `no_tasks/` or `no_feature_flags/` when only one does (mirror files under `lib/core/routing/`). Keeps **auth** and core infrastructure.

Guards: after file operations the script scans `lib/`, `test/`, `integration_test/`, and `examples/` for leftover imports of the removed modules and exits with code **3** if any remain.

Localization keys go with the sample that read them. A key that something read
through an `AppLocalizations` before the strip, and that no kept Dart file
names in any `.key` access after it, is removed with its `@key` metadata from
every ARB file in the `arb-dir` of `l10n.yaml` (default `lib/l10n`), and
`flutter gen-l10n` regenerates the localizations. Keys nothing read before the
strip are left alone, and so is a key any kept file still names, even as an
unrelated `items.add`. If `flutter gen-l10n` cannot run, the strip says so and
adds it to the commands it prints at the end.

```bash
dart run tool/strip_sample_features.dart --apply
flutter pub get
flutter analyze
flutter test
```

`--keep-samples` removes neither sample. On its own it does nothing; with
`--remove-bricks` it is how a fork that keeps `tasks` and `feature_flags` drops
the Mason bricks. It cannot be combined
with `--remove-tasks` or `--remove-feature-flags`.

`--remove-bricks` can be added to any mode. It deletes `bricks/`,
`mason.yaml` and the tests that exercise the bricks (`brick_input_rules`,
`setup_brick_*`, `mason_state_ignored`), removes the `mason` dev_dependency
from `pubspec.yaml` (so `pubspec.lock` changes on the next `flutter pub get`)
and the bricks-only entries in `.gitignore` and `analysis_options.yaml`, and
drops the `strip:bricks` passages that link into them, so the links that are
left still resolve. Deleting the two directories by hand leaves those links
dangling, and `check_docs --links` fails.

### Markers

Prose in a file the strip keeps that documents something the strip removes is
marked in place rather than listed in the script, so the two cannot drift.
Unbalanced markers are a hard error, reported before anything is deleted.

Prose about the feature-flags sample sits between `<!-- strip:feature-flags start -->` and
`<!-- strip:feature-flags end -->`, and the tasks sample uses
`strip:tasks`. Each block goes only when its sample does. For a single line,
such as a table row where a marker line would end the table, put
`<!-- strip:<tag> line -->` anywhere on the line.
`test/tooling/strip_sample_prose_test.dart` fails if a kept markdown file
names a sample's symbol outside such a marker, in the full tree and in every
strip variant.

Prose about the Mason bricks uses `strip:bricks` and goes with
`--remove-bricks`.

### Golden tree

Edit **`tool/golden/<variant>/`** when a stripped baseline should change (e.g. new `AppRoutes`, `main` bootstrap). `stripped/` mirrors files under `lib/` (`lib/core/routing/`, `lib/features/home/`, `lib/main.dart`) and `integration_test/`; `no_tasks/` and `no_feature_flags/` mirror files under `lib/core/routing/` only. Every file in a variant overwrites the same path under the project root. The tree is **excluded from** `flutter analyze` via `analysis_options.yaml` so it does not conflict with the real `lib/`.

CI runs **Strip smoke** (`.github/workflows/strip-smoke.yml`): apply strip on a fresh checkout, then `flutter analyze` and `flutter test`. It runs on its own only in the template repository; in a repository created from the template, run it from the Actions tab when you change the strip tool or its goldens.
<!-- strip:strip-tool end -->

See also [Fork and customize](../docs/guides/onboarding/fork-and-customize.md) and [Contracts map](../docs/architecture/contracts-map.md) (stripped vs full starter).
The Mason brick is under [`bricks/`](../bricks/). <!-- strip:bricks line -->

<!-- strip:strip-tool start -->
## After stripping

- **Patrol:** Golden `integration_test/` targets **auth → home** (`#e2e_home_content` on `HomeScreen`). Run `patrol test --target integration_test/app_e2e_test.dart` after strip.
- Re-run **`flutter analyze`** and **`flutter test`**; the script’s guard should catch most stale imports.
<!-- strip:strip-tool end -->
