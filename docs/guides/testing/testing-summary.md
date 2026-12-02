# Testing Summary

Quick reference guide for testing in the Flutter Starter project.

## Checklist before opening a PR

Run the local audit for generated code, formatting, analysis and host tests
(no Android/iOS/Web builds):

```bash
./scripts/dev/audit_template.sh
```

Or step by step:

```bash
dart run build_runner build -d         # then: git status shows no *.g.dart / *.freezed.dart change
./scripts/dev/format_dart.sh --check   # or: dart format --set-exit-if-changed lib test integration_test tool examples
flutter analyze
flutter test
```

For the full non-platform **CI Quality gate**, commit your changes first and
use the exact SDK in [`.github/flutter-version`](../../../.github/flutter-version);
see the [SDK policy](../flutter-sdk-policy.md):

```bash
./scripts/dev/check_flutter_version.sh
./scripts/dev/audit_template.sh --ci
./scripts/dev/audit_template.sh --ci --seed 123456789  # reproduce a reported seed
```

This mode installs dependencies, runs codegen, format and analysis, imports
every library for coverage, randomizes the full host suite, enforces the shared
total coverage floor and checks tracked files (including staged edits). It
reports the actual seed and a reproduction command for valid seeds, and
removes its generated coverage helper on exit. `--seed` accepts `random` (the
default) or a positive 32-bit unsigned integer (1..4294967295). Seed 0 disables
shuffling in the runner, so both full gates refuse a run reporting it. No test filters or extra
runner arguments are accepted in `--ci` mode, and `AUDIT_SKIP_CODEGEN=1` is
refused there. SDK migrations or dependency changes must be reviewed and
committed before the full mode can pass. Untracked files are not part of the
tracked-tree check; generated `.g.dart` and `.freezed.dart` outputs are checked
against Git too.

The default command still forwards all arguments to `flutter test` and supports
`AUDIT_SKIP_CODEGEN=1` when no annotated sources changed. It omits randomized
ordering, coverage enforcement and the tracked-tree check. Neither mode runs
platform builds, Patrol, acceptance goldens or per-layer coverage gates.

For local coverage alone, run `./scripts/test/test_coverage.sh`, which
runs `tool/coverage_helper.dart` before `flutter test --coverage` so untested
files count too. See [CONTRIBUTING.md](../../../CONTRIBUTING.md) for the full
contribution flow.

## Quick Start

### Run Tests
```bash
flutter test
```

### Generate Coverage
```bash
./scripts/test/test_coverage.sh --html
```

### E2E Testing (Patrol)
Ensure you have `patrol_cli` installed:
```bash
dart pub global activate patrol_cli 4.9.0
./scripts/test/run_e2e_tests.sh
```

### Analyze Coverage
```bash
./scripts/test/calculate_layer_coverage.sh
```

## Coverage Targets

The manual/weekly per-layer report uses these targets. The full PR gate
separately enforces the shared total floor configured in
[`quality_gate_config.sh`](../../../scripts/test/quality_gate_config.sh) (currently 94%).

| Layer | Target |
|-------|--------|
| Domain | 100% |
| Data | 90%+ |
| Core | 80%+ |
| Presentation | 80%+ |
| **Overall** | **80%+** |

## Test Structure

```
test/
├── acceptance/      # Golden-tagged acceptance tests
├── core/            # Core layer tests
├── docs/            # Checks that the documentation matches the code
├── features/        # Feature layer tests
├── helpers/         # Test utilities
├── shared/          # Shared components
└── tooling/         # Checks on scripts, workflows and tooling

integration_test/    # At the repository root, not under test/: Patrol E2E
```

## Key Files

- **Test Helpers:** `test/helpers/test_helpers.dart`
- **Test Fixtures:** `test/helpers/test_fixtures.dart`
- **Coverage Script:** `scripts/test/test_coverage.sh`
- **Analysis Script:** `scripts/test/calculate_layer_coverage.sh`

## CI/CD

- **Quality gate** reports on every push/PR to `main` ([`.github/workflows/ci.yml`](../../../.github/workflows/ci.yml)). Code-affecting changes run format, analysis, the full host suite in random order, the total coverage floor and tracked-tree checks on one runner.
- Docs-only changes (`**/*.md` and `docs/**`, except Dart files) run only the tests that read markdown. They skip format, analysis, the full suite and coverage enforcement; the job summary records the scope.
- For the full gate, total line coverage must meet `COVERAGE_MIN_TOTAL` in [`quality_gate_config.sh`](../../../scripts/test/quality_gate_config.sh), shared with the local `--ci` audit.
- Acceptance goldens are opt-in and skipped by plain `flutter test` and the default PR host suite.
- Per-layer thresholds (overall ≥80%, domain 100%, data ≥90%, presentation/core ≥80%) run in [`.github/workflows/coverage.yml`](../../../.github/workflows/coverage.yml) (manual **Run workflow** and weekly schedule), not on every PR.
- That workflow uploads to Codecov and writes its table to the run's job summary; it posts no PR comment.

### E2E on GitHub Actions (manual or scheduled)

Patrol E2E **does not block PRs**. To run on CI: open **Actions → [E2E Android (Patrol)](../../../.github/workflows/e2e-android.yml) → Run workflow**. It needs no backend: without `BASE_URL` the login flow signs in through the offline demo account. Integration tests use stable `ValueKey`s from `lib/core/constants/ui_keys.dart`.

The workflow also runs weekly in the template repository. Repositories created
from the template skip the scheduled run unless its repository guard is changed.

## Documentation

- [Testing Guide](guide.md) - Comprehensive testing guide
- [Coverage Guide](test-coverage.md) - Coverage measurement and improvement
- [Test README](../../../test/README.md) - Test directory documentation
- [Repository layout (non-platform)](../onboarding/repository-layout.md) - Where tests and tools live in the tree

## Common Commands

```bash
# Format Dart (same scope as CI — avoids formatting `build/`)
./scripts/dev/format_dart.sh

# Run all tests
flutter test

# Run with coverage, counting untested files as CI does
./scripts/test/test_coverage.sh

# Generate HTML report
./scripts/test/test_coverage.sh --html --open

# Analyze by layer
./scripts/test/calculate_layer_coverage.sh

# Run specific test
flutter test test/features/auth/domain/usecases/login_usecase_test.dart
```

## Best Practices

1. Use AAA pattern (Arrange, Act, Assert)
2. Mock all dependencies
3. Test edge cases
4. Keep tests fast (<100ms)
5. Use descriptive test names
6. Test error scenarios

## Resources

- [Flutter Testing Docs](https://docs.flutter.dev/testing)
- [Mocktail Documentation](https://pub.dev/packages/mocktail)
- [Riverpod Testing](https://riverpod.dev/docs/concepts/testing)


