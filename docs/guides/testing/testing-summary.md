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

CI additionally randomizes test order, enforces its total coverage floor and
checks that tracked files stay unchanged; the default local audit omits these
three checks. For local coverage, run `./scripts/test/test_coverage.sh`, which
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
separately enforces the total floor configured in `ci.yml` (currently 94%).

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
- For the full gate, total line coverage must meet `COVERAGE_MIN_TOTAL` in [`ci.yml`](../../../.github/workflows/ci.yml).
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


