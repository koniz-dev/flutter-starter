# Common Patterns

Common usage patterns and best practices.

## Overview

This guide covers common patterns used throughout the Flutter Starter project.

---

## Result Pattern

All repository and use case methods return `Result<T>` for type-safe error handling.

### Basic Usage

This example handles a user lookup, not UI sign-in. Widgets sign in with `ref.read(authNotifierProvider.notifier).login(email, password)` and observe `AuthState`; a login use case alone does not update the router session.

```dart
final result = await getUserUseCase();
result.when(
  success: (user) {
    // Handle success
    handleSuccess(user);
  },
  failureCallback: (failure) {
    // Handle failure
    if (failure is AuthFailure) {
      showError('Authentication failed');
    } else if (failure is NetworkFailure) {
      showError('Network error');
    }
  },
);
```

### Pattern Matching

```dart
result.when(
  success: (data) => handleSuccess(data),
  failureCallback: (failure) {
    switch (failure) {
      case ServerFailure(:final message, :final code):
        print('Server error: $message (code: $code)');
        break;
      case NetworkFailure(:final message):
        print('Network error: $message');
        break;
      case AuthFailure(:final message):
        print('Auth error: $message');
        logout();
        break;
      default:
        print('Error: ${failure.message}');
    }
  },
);
```

---

## Dependency Injection Pattern

All dependencies are provided via Riverpod providers.

### Accessing Providers in Widgets

```dart
class MyWidget extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useCase = ref.read(getCurrentUserUseCaseProvider);
    // Use useCase...
  }
}
```

### Accessing Providers in Other Providers

```dart
final myProvider = Provider<MyService>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return MyService(repository);
});
```

### Using ref.read vs ref.watch

- Use `ref.read` for one-time access (e.g., in callbacks)
- Use `ref.watch` for reactive access (e.g., in providers)

```dart
// One-time access
final useCase = ref.read(getCurrentUserUseCaseProvider);

// Reactive access (rebuilds when provider changes)
final repository = ref.watch(authRepositoryProvider);
```

---

## Storage Patterns

### Using Regular Storage

Read app preferences through `keyValueStoreProvider` (`IKeyValueStore`), as the
shipped features do. It is the provider the [storage replacement
recipe](../core/storage.md#replace-storage-including-startup-migrations) overrides, so code written this way follows a
swap; code that reads the concrete `storageServiceProvider` keeps writing to
`SharedPreferences`. Each write returns `false` when the store rejects it.

```dart
final storage = ref.read(keyValueStoreProvider);

// Store values
await storage.setString('theme', 'dark');
await storage.setInt('user_id', 123);
await storage.setBool('notifications_enabled', value: true);

// Retrieve values
final theme = await storage.getString('theme');
final userId = await storage.getInt('user_id');
final notificationsEnabled = await storage.getBool('notifications_enabled');
```

### Using Session Token Storage

The auth repository owns credential persistence during login and refresh.
Inside an auth integration, use `ITokenStore` rather than platform key strings:

```dart
final tokenStore = ref.read(tokenStoreProvider);
final accessToken = await tokenStore.getAccessToken();
final refreshToken = await tokenStore.getRefreshToken();
```

Never print these values. End a session with `AuthRepository.logout()` (through
the auth controller/sign-out action from UI), which also clears the cached user
and HTTP cache and attempts server revocation.

### Storage Keys Pattern

Keep application constants for non-session values only:

```dart
class StorageKeys {
  static const String userId = 'user_id';
  static const String theme = 'theme_mode';
}

await storage.setString(StorageKeys.theme, 'dark');
final theme = await storage.getString(StorageKeys.theme);
```

---

## Configuration Patterns

### Accessing Configuration

```dart
import 'package:flutter_starter/core/config/app_config.dart';

void setupServices() {
  final baseUrl = AppConfig.baseUrl;
  // No need to read AppConfig.apiTimeout: ApiClient already applies it to
  // every request as an end-to-end deadline.
  
  if (AppConfig.enableLogging) {
    logger.info('App started with base URL: $baseUrl');
  }
  
  if (AppConfig.enableAnalytics) {
    analytics.initialize();
  }
}
```

### Environment-Specific Behavior

```dart
void configureApp() {
  if (AppConfig.isDevelopment) {
    // Development-specific setup
    enableDebugMenu();
    enableVerboseLogging();
  } else if (AppConfig.isStaging) {
    // Staging-specific setup
    enableBetaFeatures();
  } else if (AppConfig.isProduction) {
    // Production-specific setup
    disableDebugFeatures();
    enableProductionMonitoring();
  }
}
```

---

## Extension Patterns

### Context Extensions

```dart
// Access theme
final theme = context.theme;
final colors = context.colorScheme;

// Access screen size
if (context.isMobile) {
  return MobileLayout();
} else if (context.isTablet) {
  return TabletLayout();
} else {
  return DesktopLayout();
}

// Show snackbars
context.showSnackBar('Operation successful');
context.showErrorSnackBar('Operation failed');
context.showSuccessSnackBar('Success!');

// Navigation is NOT part of ContextExtensions: this app routes with go_router,
// so the helpers live in NavigationExtensions
// (lib/core/routing/navigation_extensions.dart).
context.goToHome();
context.pushRoute(AppRoutes.register); // a constant, never a literal path
context.popRoute();
```

### String Extensions

```dart
// Email validation
if (emailController.text.isValidEmail) {
  // Email is valid
} else {
  showError('Invalid email address');
}

// Phone validation
if (phoneController.text.isValidPhone) {
  // Phone is valid
}

// String manipulation
final capitalized = 'hello world'.capitalizeWords; // "Hello World"
final noSpaces = 'hello world'.removeWhitespace; // "helloworld"
```

### DateTime Extensions

```dart
final now = DateTime.now();

if (now.isToday) {
  print('Today');
} else if (now.isYesterday) {
  print('Yesterday');
} else if (now.isTomorrow) {
  print('Tomorrow');
}

final dateStr = now.toDateString(); // "2024-01-15"
final timeStr = now.toTimeString(); // "10:30:45"
final dateTimeStr = now.toDateTimeString(); // "2024-01-15 10:30:45"

final start = now.startOfDay;
final end = now.endOfDay;
```

---

## Best Practices

### 1. Always Use Result Pattern

```dart
// Good
final result = await useCase();
result.when(
  success: (data) => handleSuccess(data),
  failureCallback: (failure) => handleFailure(failure),
);

// Bad
try {
  final data = await useCase();
  handleSuccess(data);
} catch (e) {
  handleError(e);
}
```

### 2. Use Providers for Dependency Injection

```dart
// Good
final useCase = ref.read(getCurrentUserUseCaseProvider);

// Bad
final repository = AuthRepositoryImpl(...);
final useCase = GetCurrentUserUseCase(repository);
```

### 3. Handle Errors Appropriately

```dart
// Good - Type-safe error handling
result.when(
  success: (data) => ...,
  failureCallback: (failure) {
    if (failure is NetworkFailure) {
      // Handle network error
    } else if (failure is AuthFailure) {
      // Handle auth error
    }
  },
);

// Bad - Generic error handling
result.when(
  success: (data) => ...,
  failureCallback: (failure) => showError('Error occurred'),
);
```

### 4. Keep Session Credentials Behind Their Contract

Use `ITokenStore` for session credential access and the auth repository for
session transitions. Reserve `SecureStorageService` for non-session secrets:

```dart
final tokenStore = ref.read(tokenStoreProvider);
final accessToken = await tokenStore.getAccessToken();
```

### 5. Leverage Extensions

```dart
// Good - Use extensions
if (email.isValidEmail) { ... }
context.showSnackBar('Message');

// Bad - Don't duplicate logic
final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
if (emailRegex.hasMatch(email)) { ... }
ScaffoldMessenger.of(context).showSnackBar(SnackBar(...));
```

### 6. Use Constants for Keys

```dart
class StorageKeys {
  static const String theme = 'theme_mode';
}

final saved = await storage.setString(StorageKeys.theme, 'dark');
if (!saved) throw const CacheException('Preference write failed');
```

---

## Testing Patterns

### Testing Use Cases

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_starter/features/auth/domain/usecases/login_usecase.dart';
import 'package:flutter_starter/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/domain/entities/user.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late LoginUseCase useCase;
  late MockAuthRepository mockRepository;

  setUp(() {
    mockRepository = MockAuthRepository();
    useCase = LoginUseCase(mockRepository);
  });

  test('should return user when login succeeds', () async {
    // Arrange
    const email = 'user@example.com';
    const password = 'password123';
    const user = User(id: '1', email: email, name: 'John');
    
    when(() => mockRepository.login(email, password))
        .thenAnswer((_) async => const Success(user));

    // Act
    final result = await useCase(email, password);

    // Assert
    expect(result.isSuccess, true);
    expect(result.dataOrNull, user);
    verify(() => mockRepository.login(email, password)).called(1);
  });
}
```

---

## Related APIs

- [Result API](../core/utils.md#result) - Result type documentation
- [Storage APIs](../core/storage.md) - Storage services
- [Extensions](../core/utils.md#extension-methods) - Result extension methods


