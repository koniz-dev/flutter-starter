# feature_clean

Generates a new feature module under `lib/features/<feature_name>/` following the starter's conventions:

- `data/` — datasources, models, repository implementations
- `domain/` — entities, repository contracts, use cases
- `presentation/` — screens, providers/notifiers
- `di/` — feature providers/wiring
- `test/features/<feature_name>/` — mirrored tests (optional): a repository test, and a state test showing the screen state resets on every session change

## Usage

From repo root:

```bash
mason get
mason make feature_clean
```

Or non-interactively:

```bash
mason make feature_clean --feature_name profile --class_name Profile --include_tests true
```

Then register the generated route (`routing/<feature>_routes.dart`, see [Adding a New Feature](../../docs/api/examples/adding-features.md)) and update providers as needed. The generated
`<feature>RemoteDataSourceProvider` deliberately throws `UnimplementedError`:
override it with a real datasource before using the slice.

## Variables

| Variable | Default | Effect |
|---|---|---|
| `feature_name` | `profile` | snake_case folder name under `lib/features/` and `test/features/` |
| `class_name` | `Profile` | UpperCamelCase (PascalCase) prefix for the generated classes |
| `include_tests` | `true` | When `true`, generates `<feature>_repository_impl_test.dart` and `<feature>_provider_test.dart`. When `false`, **no** test file is generated — the conditional is on the file name, so no empty file is left behind |

## Guarantees

The generated slice passes this repository's own gates as-is:
`flutter analyze` reports no issues, `dart format --set-exit-if-changed` is
clean, and both generated tests compile and pass.

Four things keep that true:

- A `pre_gen` hook (`hooks/pre_gen.dart`) refuses a `feature_name` that is
  not snake_case or a `class_name` that is not UpperCamelCase, through
  `hooks/input_rules.dart`, before anything is written. It also refuses
  when `lib/features/<feature_name>` or `test/features/<feature_name>`
  already exists, as `scripts/dev/create_feature.sh` does, so an existing
  feature is never overwritten or half-written. After changing
  any file under `hooks/`, run `dart pub get` in `bricks/feature_clean/hooks/`.
- A `post_gen` hook (`hooks/post_gen.dart`) runs
  `dart fix --apply --code=directives_ordering` and `dart format` on the
  generated folders. The templates write imports in the order sorted for
  `flutter_starter`, and both rename paths rewrite that name in them, so after
  a rename to a name that sorts elsewhere (`my_app`, `acme_shop`) the order
  would trip `directives_ordering`.
  `create_feature.sh` and `.ps1` do the same. scripts-smoke generates a
  slice with this brick after each rename and analyzes it with infos fatal.

- `scripts/dev/create_feature.sh`, `scripts/dev/create_feature.ps1` and this
  brick are generated from one verified source, so all three emit identical
  files. Change one, change all three.
- Doc comments are kept short on purpose. `dart format` cannot wrap a comment,
  so a doc line that embeds the class name is the one thing that can breach
  `lines_longer_than_80_chars` for an unusually long `class_name`. If you pick
  one, run `dart format lib/features/<name> test/features/<name>` and check
  `flutter analyze` before committing.
