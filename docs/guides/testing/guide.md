# Testing Guide

This guide covers testing practices, patterns, and best practices for the Flutter Starter project following Clean Architecture principles.

## Table of Contents

1. [Overview](#overview)
2. [Testing Strategy](#testing-strategy)
3. [Test Structure](#test-structure)
4. [Auth HTTP contract on the host](#auth-http-contract-on-the-host)
5. [Writing Tests](#writing-tests)
6. [Mocking with Riverpod](#mocking-with-riverpod)
7. [Test Fixtures](#test-fixtures)
8. [Coverage Goals](#coverage-goals)
9. [Running Tests](#running-tests)
10. [CI/CD Integration](#cicd-integration)

## Overview

This project follows Clean Architecture, which makes testing easier by:
- **Separation of Concerns**: Each layer can be tested independently
- **Dependency Inversion**: Dependencies are injected, making mocking straightforward
- **Framework Independence**: Business logic is independent of Flutter/Dart frameworks

## Testing Strategy

### Test Pyramid

```
        /\
       /  \      E2E Tests (Few)
      /____\     
     /      \    Integration Tests (Some)
    /________\   
   /          \  Unit Tests (Many)
  /____________\
```

### Test Types

1. **Unit Tests** (70% of tests)
   - Test individual components in isolation
   - Fast execution (<100ms each)
   - Mock all dependencies
   - Examples: Use cases, utilities, mappers

2. **Widget Tests** (20% of tests)
   - Test UI components
   - Test user interactions
   - Test state management
   - Examples: Screens, widgets, providers

3. **Integration Tests** (10% of tests)
   - Test complete flows
   - Test multiple components working together
   - Test error handling scenarios
   - Examples: Auth flow, token refresh, error recovery

## Test Structure

Tests mirror the source code structure:

```
test/
├── acceptance/                 # Golden-tagged acceptance tests
├── core/                       # Core layer tests
│   ├── config/
│   ├── network/
│   ├── storage/
│   ├── utils/
│   └── performance/
├── docs/                       # Checks that the documentation matches the code
├── features/                   # Feature layer tests
│   └── auth/
│       ├── data/
│       ├── domain/
│       └── presentation/
├── helpers/                    # Test utilities
│   ├── test_helpers.dart      # Common test helpers
│   ├── test_fixtures.dart     # Test data factories
│   └── pump_app.dart          # Widget test helpers
├── shared/                     # Shared components tests
└── tooling/                    # Checks on scripts, workflows and tooling

integration_test/               # At the repository root, not under test/: Patrol E2E
```

## Auth HTTP contract on the host

Run the [loopback auth fixture](../../../test/features/auth/integration/auth_flow_test.dart)
without a backend, emulator or production credentials:

```bash
flutter test test/features/auth/integration/auth_flow_test.dart
```

The fixture binds an ephemeral IPv4 loopback port and sends real HTTP through
the app's `ApiClient`, auth data sources, repository and session wiring. Only
platform storage is replaced with in-memory stores. Dio's destination origin
becomes the fixture's; the `/v1` path assembled by the production factory is
preserved. It checks login, a protected request, expired-token
refresh and replay, logout, field/header mapping and credential/cache cleanup.
Additional cases cover concurrent 401s, logout while refresh is held open,
rejected credentials, invalid auth fields, malformed JSON and a rejected or
unreadable refresh response.

The concurrent case uses an `AuthInterceptor` subclass that calls `super` and
counts when the single-flight guard has processed both 401s. It changes no auth
decisions; the other flows use the default interceptor binding. Completer
barriers control the race boundaries without sleeps. Teardown releases held
responses, closes both Dio pools and the server, disposes the container and
restores the test binding's HTTP override.

This verifies the default wire contract and lifecycle against a local server.
An adopter still needs to check their own API's responses against the
[auth wire format](../../api/features/auth/models.md#wire-format).

## Writing Tests

### AAA Pattern

Follow the **Arrange-Act-Assert** pattern:

```dart
test('should return User when login succeeds', () async {
  // Arrange
  const user = User(id: '1', email: 'test@example.com', name: 'Test');
  when(() => mockRepository.login(any(), any()))
      .thenAnswer((_) async => const Success(user));

  // Act
  final result = await loginUseCase('test@example.com', 'password');

  // Assert
  expect(result.isSuccess, isTrue);
  expect(result.dataOrNull, user);
  verify(() => mockRepository.login('test@example.com', 'password')).called(1);
});
```

### Test Naming Convention

Use descriptive test names that explain what is being tested:

```dart
// Good
test('should return User when login succeeds', () {});
test('should return AuthFailure when credentials are invalid', () {});
test('should cache user and token after successful login', () {});

// Bad
test('login test', () {});
test('test1', () {});
test('works', () {});
```

### Testing Use Cases

Use cases are the core business logic and should have **100% coverage**:

```dart
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/domain/entities/user.dart';
import 'package:flutter_starter/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_starter/features/auth/domain/usecases/login_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// `test/helpers` is not part of the package: import it relatively. This
// path assumes the test sits two levels below test/; adjust the `../` count.
import '../../helpers/test_helpers.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  group('LoginUseCase', () {
    late LoginUseCase loginUseCase;
    late MockAuthRepository mockRepository;

    setUp(() {
      mockRepository = MockAuthRepository();
      loginUseCase = LoginUseCase(mockRepository);
    });

    test('should return User when login succeeds', () async {
      // Arrange
      const user = User(id: '1', email: 'test@example.com', name: 'Test');
      when(
        () => mockRepository.login(any(), any()),
      ).thenAnswer((_) async => const Success(user));

      // Act
      final result = await loginUseCase('test@example.com', 'password');

      // Assert
      expectResultSuccess(result, user);
      verify(
        () => mockRepository.login('test@example.com', 'password'),
      ).called(1);
    });

    test('should return failure when login fails', () async {
      // Arrange
      const failure = AuthFailure('Invalid credentials');
      when(
        () => mockRepository.login(any(), any()),
      ).thenAnswer((_) async => const ResultFailure<User>(failure));

      // Act
      final result = await loginUseCase('test@example.com', 'wrongpassword');

      // Assert
      expectResultFailure(result, failure);
      verify(
        () => mockRepository.login('test@example.com', 'wrongpassword'),
      ).called(1);
    });
  });
}
```

### Testing Repositories

Test repository implementations with mocked data sources:

```dart
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:flutter_starter/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_starter/features/auth/data/models/auth_response_model.dart';
import 'package:flutter_starter/features/auth/data/models/user_model.dart';
import 'package:flutter_starter/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class MockAuthLocalDataSource extends Mock implements AuthLocalDataSource {}

void main() {
  setUpAll(() {
    registerFallbackValue(const UserModel(id: '0', email: 'x@example.com'));
  });

  group('AuthRepositoryImpl', () {
    late AuthRepositoryImpl repository;
    late MockAuthRemoteDataSource mockRemoteDataSource;
    late MockAuthLocalDataSource mockLocalDataSource;

    setUp(() {
      mockRemoteDataSource = MockAuthRemoteDataSource();
      mockLocalDataSource = MockAuthLocalDataSource();
      repository = AuthRepositoryImpl(
        remoteDataSource: mockRemoteDataSource,
        localDataSource: mockLocalDataSource,
      );
    });

    test('should return User and cache data when login succeeds', () async {
      // Arrange
      const authResponse = AuthResponseModel(
        user: UserModel(id: '1', email: 'test@example.com', name: 'Test'),
        token: 'access_token',
        refreshToken: 'refresh_token',
      );
      when(
        () => mockRemoteDataSource.login(any(), any()),
      ).thenAnswer((_) async => authResponse);
      when(() => mockLocalDataSource.cacheUser(any())).thenAnswer((_) async {});
      when(() => mockLocalDataSource.cacheToken(any())).thenAnswer((_) async {});
      when(
        () => mockLocalDataSource.cacheRefreshToken(any()),
      ).thenAnswer((_) async {});

      // Act
      final result = await repository.login('test@example.com', 'password');

      // Assert
      expect(result.isSuccess, isTrue);
      verify(
        () => mockRemoteDataSource.login('test@example.com', 'password'),
      ).called(1);
      verify(() => mockLocalDataSource.cacheUser(any())).called(1);
      verify(() => mockLocalDataSource.cacheToken('access_token')).called(1);
    });
  });
}
```

### Testing Providers (Riverpod)

Test Riverpod providers with provider overrides:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/di/auth_providers.dart';
import 'package:flutter_starter/features/auth/domain/entities/user.dart';
import 'package:flutter_starter/features/auth/domain/usecases/login_usecase.dart';
import 'package:flutter_starter/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockLoginUseCase extends Mock implements LoginUseCase {}

void main() {
  group('AuthNotifier', () {
    late MockLoginUseCase mockLoginUseCase;

    setUp(() {
      mockLoginUseCase = MockLoginUseCase();
    });

    test('should hold the user once login succeeds', () async {
      // Arrange
      const user = User(id: '1', email: 'test@example.com', name: 'Test');
      when(
        () => mockLoginUseCase(any(), any()),
      ).thenAnswer((_) async => const Success(user));

      final container = ProviderContainer(
        overrides: [
          loginUseCaseProvider.overrideWithValue(mockLoginUseCase),
        ],
      );
      addTearDown(container.dispose);

      // Act - `login` returns Future<void>; the outcome lands in AuthState.
      await container
          .read(authNotifierProvider.notifier)
          .login('test@example.com', 'password');

      // Assert
      final state = container.read(authNotifierProvider);
      expect(state.user, user);
      expect(state.isLoading, isFalse);
    });
  });
}
```

### Testing Widgets

Test widgets with Riverpod providers:

```dart
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/di/auth_providers.dart';
import 'package:flutter_starter/features/auth/domain/entities/user.dart';
import 'package:flutter_starter/features/auth/domain/usecases/login_usecase.dart';
import 'package:flutter_starter/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

// `test/helpers` is not part of the package: import it relatively. This
// path assumes the test sits two levels below test/; adjust the `../` count.
import '../../helpers/pump_app.dart';

class MockLoginUseCase extends Mock implements LoginUseCase {}

void main() {
  group('LoginScreen', () {
    late MockLoginUseCase mockLoginUseCase;

    setUp(() {
      mockLoginUseCase = MockLoginUseCase();
    });

    testWidgets('should display email and password fields', (tester) async {
      // Arrange & Act
      await pumpApp(
        tester,
        const LoginScreen(),
        overrides: [
          loginUseCaseProvider.overrideWithValue(mockLoginUseCase),
        ],
      );

      // Assert
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.byType(ElevatedButton), findsOneWidget);
    });

    testWidgets('should call login when form is submitted', (tester) async {
      // Arrange
      const user = User(id: '1', email: 'test@example.com', name: 'Test');
      when(
        () => mockLoginUseCase(any(), any()),
      ).thenAnswer((_) async => const Success(user));

      await pumpApp(
        tester,
        const LoginScreen(),
        overrides: [
          loginUseCaseProvider.overrideWithValue(mockLoginUseCase),
        ],
      );

      // Act
      await tester.enterText(
        find.byType(TextFormField).first,
        'test@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'password');
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();

      // Assert
      verify(() => mockLoginUseCase('test@example.com', 'password')).called(1);
    });
  });
}
```

## Mocking with Riverpod

### Creating Mocks

Use `mocktail` for creating mocks (no code generation required):

```dart
import 'package:flutter_starter/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_starter/features/auth/domain/usecases/login_usecase.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockLoginUseCase extends Mock implements LoginUseCase {}
```

### Overriding Providers

Override providers in tests:

```dart
final container = ProviderContainer(
  overrides: [
    loginUseCaseProvider.overrideWithValue(mockLoginUseCase),
    authRepositoryProvider.overrideWithValue(mockRepository),
  ],
);
```

### Using Overrides in Widget Tests

```dart
await pumpApp(
  tester,
  const LoginScreen(),
  overrides: [
    loginUseCaseProvider.overrideWithValue(mockLoginUseCase),
  ],
);
```

## Test Fixtures

Use test fixtures for creating test data:

```dart
import '../../helpers/test_fixtures.dart';
// `test/helpers` is not part of the package: import it relatively, with the
// `../` count matching where your test file sits.

// Create test entities
final user = createUser(
  id: '1',
  email: 'test@example.com',
  name: 'Test User',
);

// Create test models
final userModel = createUserModel(
  id: '1',
  email: 'test@example.com',
);

// Create test failures
final failure = createAuthFailure(message: 'Invalid credentials');
```

See `test/helpers/test_fixtures.dart` for all available fixtures.

## Coverage Goals

### Layer-Specific Goals

| Layer | Target | Priority | Enforced by |
|-------|--------|----------|-------------|
| **Domain** | 100% | Critical | `coverage.yml` (`COVERAGE_MIN_DOMAIN`) |
| **Data** | 90%+ | High | `coverage.yml` (`COVERAGE_MIN_DATA`) |
| **Core** | 80%+ | High | `coverage.yml` (`COVERAGE_MIN_CORE`) |
| **Presentation** | 80%+ | Medium | `coverage.yml` (`COVERAGE_MIN_PRESENTATION`) |
| **Shared** | 80%+ | Medium | Not enforced; a goal only |

[`coverage.yml`](../../../.github/workflows/coverage.yml) runs on manual
dispatch and weekly, **not on pull requests**, so a PR can lower a layer
below its target without failing. These are targets to keep, not a merge gate.

### Overall Target

- **Per pull request:** the Quality gate in
  [`ci.yml`](../../../.github/workflows/ci.yml) fails when total line coverage
  drops below `COVERAGE_MIN_TOTAL` in the shared
  [`quality_gate_config.sh`](../../../scripts/test/quality_gate_config.sh) (currently 94%). This is the only coverage
  number a PR is held to.
- **Weekly / manual:** `coverage.yml` also checks the total, against its own,
  lower `COVERAGE_MIN_TOTAL` (80%), alongside the per-layer numbers above.

See [Test coverage](test-coverage.md) for how the two workflows differ and how
to change either threshold.

### Critical Components (100% Required)

- All use cases
- Error mappers
- Configuration loaders
- Critical utilities

## Running Tests

### Run All Tests

```bash
flutter test
```

### Run Tests with Coverage

```bash
./scripts/test/test_coverage.sh
```

Like CI, it runs `tool/coverage_helper.dart` first, so a file no test imports
still counts. Coverage collected without the helper leaves such files out and
reads higher than the gate.

### Generate HTML Coverage Report

`--html` needs `genhtml`, from lcov (`brew install lcov` or
`sudo apt-get install lcov`); without it the script stops and says so.

```bash
./scripts/test/test_coverage.sh --html
```

### Analyze Coverage by Layer

```bash
./scripts/test/calculate_layer_coverage.sh
```

### Run Specific Test File

```bash
flutter test test/features/auth/domain/usecases/login_usecase_test.dart
```

### Run the browser tests

A few tests cover behaviour only a browser has, and are marked
`@TestOn('browser')`, so `flutter test` skips them on the VM. **No workflow
runs them**: run them yourself when you change what they cover. Today that is
`ssl_pinning_web_test.dart`, which guards a web build sending no request at all
when SSL pinning is configured (`lib/core/network/ssl_pinning.dart`):

```bash
flutter test --platform chrome test/core/network/ssl_pinning_web_test.dart
```

### Run Tests Matching Pattern

```bash
flutter test --name "login"
```

## CI/CD Integration

### GitHub Actions

The Quality gate reports automatically on pushes and pull requests targeting
**`main`** (see [`.github/workflows/ci.yml`](../../../.github/workflows/ci.yml)):

- One job (**Quality gate**) reports for every PR. Code-affecting changes run **format → analyze → host tests** on a single Ubuntu runner; docs-only changes run only the markdown-reading tests. The job summary records the scope.
- In branch protection, require **Quality gate**.

Platform builds are **not** part of that PR gate by default; use [`.github/workflows/build.yml`](../../../.github/workflows/build.yml) (**Run workflow**) when you want Android/iOS/Web compile checks on CI. It needs the URL of your API: fill in its `base_url` input, or set `BASE_URL_STAGING` / `BASE_URL_PRODUCTION` as a repository variable or secret.

### Coverage Enforcement

For code-affecting changes, **Quality gate** fails when total line coverage
drops below `COVERAGE_MIN_TOTAL` in
[`quality_gate_config.sh`](../../../scripts/test/quality_gate_config.sh), shared
with `./scripts/dev/audit_template.sh --ci`, after checking the tested SDK with
`./scripts/dev/check_flutter_version.sh`. The [SDK policy](../flutter-sdk-policy.md)
explains the shared version source and separate latest-stable canary. See the
[local full-gate command and seed reproduction](testing-summary.md#checklist-before-opening-a-pr).
Docs-only changes (`**/*.md` and `docs/**`, except Dart files) skip coverage
enforcement and the full host suite. Layer and overall thresholds (e.g.
overall **≥80%**) are enforced in
[`.github/workflows/coverage.yml`](../../../.github/workflows/coverage.yml)
via manual runs and a weekly schedule, separately from the default per-PR
gate. That workflow uploads to Codecov and writes its table to the run's job
summary.

For the full picture, see [Testing summary](testing-summary.md).

### Viewing Coverage

1. **Local**: Run `./scripts/test/test_coverage.sh --html --open`
2. **CI**: Run the **Coverage Analysis** workflow and read its job summary, or use Codecov if configured
3. **Codecov**: https://codecov.io/gh/[your-repo] (when the repo is connected)

## Best Practices

### 1. Test Independence

Each test should be independent and not rely on other tests:

```dart
// Good
setUp(() {
  mockRepository = MockAuthRepository();
  loginUseCase = LoginUseCase(mockRepository);
});

// Bad - relies on previous test state
test('test 1', () {
  // modifies global state
});

test('test 2', () {
  // depends on test 1's modifications
});
```

### 2. Test Edge Cases

Always test edge cases:

- Empty inputs
- Null values
- Invalid data
- Network errors
- Timeout scenarios
- Boundary conditions

### 3. Use Descriptive Assertions

```dart
// Good
expect(result.isSuccess, isTrue, reason: 'Login should succeed with valid credentials');
expect(user.email, 'test@example.com');

// Bad
expect(result.isSuccess, isTrue);
```

### 4. Keep Tests Fast

- Mock external dependencies
- Avoid real network calls
- Avoid real file I/O
- Use in-memory storage for tests

### 5. One Assertion Per Test (When Possible)

```dart
// Good - focused test
test('should return User with correct id', () {
  expect(user.id, '1');
});

// Less ideal - multiple concerns
test('should return correct User', () {
  expect(user.id, '1');
  expect(user.email, 'test@example.com');
  expect(user.name, 'Test');
});
```

### 6. Test Error Scenarios

Always test error handling:

```dart
test('should return NetworkFailure when network error occurs', () async {
  when(() => mockRepository.login(any(), any()))
      .thenAnswer((_) async => const ResultFailure(NetworkFailure('No internet')));

  final result = await loginUseCase('test@example.com', 'password');

  expectResultFailureType(result, NetworkFailure);
});
```

## Common Patterns

### Testing Result Pattern

```dart
// Using test helpers
expectResultSuccess(result, expectedUser);
expectResultFailure(result, expectedFailure);
expectResultFailureType(result, NetworkFailure);
```

### Testing Async Operations

```dart
test('should handle async operation', () async {
  // Use async/await
  final result = await someAsyncOperation();
  expect(result, isNotNull);
});
```

### Testing Widget Interactions

```dart
testWidgets('should handle user input', (tester) async {
  await pumpApp(tester, const MyWidget());
  
  // Enter text
  await tester.enterText(find.byType(TextFormField), 'input');
  
  // Tap button
  await tester.tap(find.byType(ElevatedButton));
  
  // Wait for async operations
  await tester.pumpAndSettle();
  
  // Assert
  expect(find.text('Expected Result'), findsOneWidget);
});
```

## Troubleshooting

### Tests Failing Because of Providers

**Problem**: `Bad state: No ProviderScope found`

The widget under test reads a provider (a `ConsumerWidget`, a `Consumer`, a
`ref.watch`) but was pumped without a `ProviderScope` above it.

**Solution**: Pump it with `pumpApp` (`test/helpers/pump_app.dart`), which
wraps it in a `ProviderScope`, or wrap it in one yourself.

**Problem**: a provider reaches real platform code in the test, for example a
`MissingPluginException` from storage, or a real network call.

**Solution**: Override the provider that does it:

```dart
await pumpApp(
  tester,
  const MyWidget(),
  overrides: [
    requiredProvider.overrideWithValue(mockValue),
  ],
);
```

### Tests Timing Out

**Problem**: Tests taking too long or timing out

**Solution**:
- Check for real network calls (should be mocked)
- Check for infinite loops
- Use `tester.pumpAndSettle()` with timeout
- Mock async operations properly

### Coverage Not Increasing

**Problem**: Coverage percentage not increasing after adding tests

**Solution**:
- Ensure tests are actually executing the code
- Check that assertions are passing (failing tests may not count)
- Verify the code path is being hit
- Check coverage report for specific files

## Additional Resources

- [Flutter Testing Documentation](https://docs.flutter.dev/testing)
- [Mocktail Documentation](https://pub.dev/packages/mocktail)
- [Riverpod Testing](https://riverpod.dev/docs/concepts/testing)
- [Clean Architecture Testing](https://blog.cleancoder.com/uncle-bob/2012/08/13/the-clean-architecture.html)


