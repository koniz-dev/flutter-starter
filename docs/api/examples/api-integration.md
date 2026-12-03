# API Integration Patterns

Patterns for integrating with APIs and handling responses.

## Overview

This guide covers common patterns for making API requests, handling responses, and managing errors.

---

## Making API Requests

### Using ApiClient Directly

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/di/providers.dart';
import 'package:flutter_starter/core/network/api_client.dart';

class UserService {
  UserService(this.apiClient);

  final ApiClient apiClient;

  Future<Map<String, dynamic>> getUserProfile(String userId) async {
    final response = await apiClient.get('/users/$userId');
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateUserProfile(
    String userId,
    Map<String, dynamic> data,
  ) async {
    final response = await apiClient.put(
      '/users/$userId',
      data: data,
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> deleteUser(String userId) async {
    await apiClient.delete('/users/$userId');
  }
}

// Provider
final userServiceProvider = Provider<UserService>((ref) {
  final apiClient = ref.read(apiClientProvider);
  return UserService(apiClient);
});

// Usage, from anything holding a WidgetRef (a ConsumerWidget's build, say)
Future<Map<String, dynamic>> loadProfile(WidgetRef ref) {
  return ref.read(userServiceProvider).getUserProfile('123');
}
```

### Replace the HTTP transport

Keep feature datasources and override the request facade at the composition
root. The default constructor supplies the Dio policy stack; a replacement must
supply the policies below through its own implementation. The same cache port
is required explicitly so the existing auth repository can clear it on logout.

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_starter/core/contracts/network_contracts.dart';
import 'package:flutter_starter/core/di/providers.dart';
import 'package:flutter_starter/core/network/api_client.dart';

List<Override> transportOverrides({
  required INetworkClient Function(Ref ref) createClient,
  required IHttpResponseCache responseCache,
  required void Function(INetworkClient client) disposeClient,
}) {
  return [
    apiClientProvider.overrideWith((ref) {
      final client = createClient(ref);
      ref.onDispose(() => disposeClient(client));
      return ApiClient.withTransport(
        networkClient: client,
        responseCache: responseCache,
      );
    }),
  ];
}
```

In `main.dart`, pass this override list to `createAppContainer(overrides: ...)`.
Its existing auth module bindings are applied first. `networkClientProvider`
remains an alias of the facade, so `AuthRemoteDataSourceImpl` and the auth
repository use the supplied client/cache without a new datasource. The factory
receives `Ref` to obtain the same token, refresh, session and logging ports as
other app services. The resource owner supplies disposal; `INetworkClient` has
no close method. `ApiClient.dio` throws `UnsupportedError` for this constructor.

| Policy | Responsibility of the replacement |
|---|---|
| Endpoint and wire contract | Resolve `AppConfig.baseUrl` plus the API version and request path; encode bodies/JSON headers and decode responses. Reject non-success HTTP statuses with appropriate core exceptions before a feature parses the body. |
| HTTPS and pinning | Preserve the native staging/production HTTPS requirement on every redirect, configured fingerprints and origin restrictions. The reusable `SslPinning` helpers are documented in [Network APIs](../core/network.md); browser TLS remains browser-owned. |
| Credentials and refresh | Use the same `tokenStoreProvider`, delegate refresh to `tokenRefresherProvider`, coalesce concurrent 401s, exclude auth endpoints from refresh recursion and replay only authorized origins. |
| Session termination | Use the shared `sessionGenerationProvider` (`core/session/session_providers.dart`) so logout/replacement invalidates pending refresh and cache writes. Failed refresh must clear credentials, cached user and HTTP bodies and notify `sessionTerminationSinkProvider`. |
| HTTP cache | Pass the exact cache used by the client as `responseCache`. Make `clearCache()` evict these bodies; the existing repository awaits it before remote logout. Prevent late writes from restoring another session's data. Preserve the default exclusion of authenticated bodies, or equivalent session isolation. A stateless client can supply an explicit cache implementation with nothing to clear. |
| Retry and time budgets | Preserve bounded retry for safe/idempotent requests and the configured per-attempt/total timeouts, including backoff and refresh/replay. |
| Cancellation | Observe `NetworkRequest.cancellation`, stop the underlying request and every retry/replay, and report `REQUEST_CANCELLED`. The handle is in the contract file, so the adapter needs no Dio type. |
| Observability | Preserve the app's configured logging/performance behavior with credential, query and body redaction. Own and release connection pools and other resources. |

This recipe injects an already policy-aware client; it does not provide a
production HTTP adapter. The default Dio stack retains these policies and its
regression tests. A replacement should carry its own conformance tests for the
same guarantees. Returning a core `AppException` keeps its classification;
`NetworkError` is normalized to `NetworkException` with its code and diagnostic
description preserved.

### With Query Parameters

```dart
final response = await apiClient.get(
  '/users',
  queryParameters: {
    'page': 1,
    'limit': 10,
    'sort': 'name',
  },
);
```

### With Custom Headers

```dart
final response = await apiClient.get(
  '/users',
  headers: {'Custom-Header': 'value'},
);
```

---

## Error Handling

### Handling API Errors

```dart
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/network/api_client.dart';

Future<void> makeApiCall(ApiClient apiClient) async {
  try {
    await apiClient.get('/endpoint');
    // Handle success
  } on ServerException catch (e) {
    // Handle server error (4xx, 5xx)
    print('Server error: ${e.message}, Status: ${e.statusCode}');
  } on NetworkException catch (e) {
    // Handle network error (no connection, timeout)
    print('Network error: ${e.message}');
  } on Exception catch (e) {
    // Handle other errors
    print('Error: $e');
  }
}
```

### Using Result Pattern

```dart
final result = await useCase();
result.when(
  success: (data) {
    // Handle success
    print('Success: $data');
  },
  failureCallback: (failure) {
    // Handle different failure types
    if (failure is ServerFailure) {
      print('Server error: ${failure.message}');
    } else if (failure is NetworkFailure) {
      print('Network error: ${failure.message}');
    } else {
      print('Error: ${failure.message}');
    }
  },
);
```

### Comprehensive Error Handling

```dart
Future<void> handleOperation() async {
  final useCase = ref.read(someUseCaseProvider);
  final result = await useCase();

  result.when(
    success: (data) {
      // Handle success
      context.showSuccessSnackBar('Operation successful');
    },
    failureCallback: (failure) {
      // Handle different failure types
      String message;
      IconData icon;

      switch (failure.runtimeType) {
        case ServerFailure:
          message = 'Server error. Please try again later.';
          icon = Icons.error_outline;
          break;
        case NetworkFailure:
          message = 'Network error. Check your connection.';
          icon = Icons.wifi_off;
          break;
        case AuthFailure:
          message = 'Authentication failed. Please login again.';
          icon = Icons.lock_outline;
          _handleLogout();
          break;
        case ValidationFailure:
          message = failure.message;
          icon = Icons.warning_amber;
          break;
        default:
          message = failure.message;
          icon = Icons.error;
      }

      // Show error to user
      context.showErrorSnackBar(message);
      
      // Log error for debugging
      if (AppConfig.isDebugMode) {
        print('Error: ${failure.message}, Code: ${failure.code}');
      }
    },
  );
}
```

---

## Retry Logic

### Implementing Retry

```dart
Future<Result<T>> executeWithRetry<T>(
  Future<Result<T>> Function() operation, {
  int maxRetries = 3,
  Duration delay = const Duration(seconds: 1),
}) async {
  var attempts = 0;
  while (true) {
    final result = await operation();
    attempts++;

    // Only a network failure is worth another try, and only while attempts
    // remain; success and every other failure are returned as they are.
    if (result.failureOrNull is! NetworkFailure || attempts >= maxRetries) {
      return result;
    }
    await Future<void>.delayed(delay * attempts);
  }
}

// Usage
final result = await executeWithRetry(() => getUserUseCase());
```

---

## Authentication Flow

### Complete Login Flow

Use the notifier for UI sign-in. The use case alone persists credentials but does not publish the user to `authNotifierProvider`; the router reads that published session through `sessionStatusProvider`.

Labels and the required-field prompt are plain strings here to keep the example short; authentication failures use the shared localizer. Under `lib/features/**/presentation/`, `test/tooling/text_literal_guard_test.dart` fails on a bare `Text('...')`: take the string from `context.l10n`, as in [Adding a New Feature](adding-features.md).

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/localization/failure_localizations.dart';
import 'package:flutter_starter/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_starter/shared/extensions/context_extensions.dart';
import 'package:material_ui/material_ui.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      context.showErrorSnackBar('Please fill in all fields');
      return;
    }

    await ref.read(authNotifierProvider.notifier).login(email, password);
    if (!mounted) return;

    final failure = ref.read(authNotifierProvider).failure;
    if (failure != null) {
      context.showErrorSnackBar(
        failure.localizedMessage(AppLocalizations.of(context)!),
      );
    }
    // The router observes the published user and redirects on success,
    // including a preserved deep-link destination. Do not force Home here.
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: authState.isLoading ? null : _handleLogin,
              child: authState.isLoading
                  ? const CircularProgressIndicator()
                  : const Text('Login'),
            ),
          ],
        ),
      ),
    );
  }
}
```

### Check Authentication Status

Whole routes are already gated by the router redirect, which reads `sessionStatusProvider`. For a widget that shows one thing to a signed-in user and another to everyone else, watch the same provider. A `FutureProvider` that calls `IsAuthenticatedUseCase` answers once and keeps that answer after sign-in and sign-out.

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/routing/routes_registry.dart';
import 'package:flutter_starter/core/routing/session_status.dart';
import 'package:material_ui/material_ui.dart';

class AuthGuard extends ConsumerWidget {
  const AuthGuard({
    required this.authenticatedChild,
    required this.unauthenticatedChild,
    super.key,
  });

  final Widget authenticatedChild;
  final Widget unauthenticatedChild;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The session the router redirect reads. Watching it rebuilds the guard
    // on sign-in and sign-out; a use case called once would not.
    return switch (ref.watch(sessionStatusProvider)) {
      SessionStatus.restoring => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      SessionStatus.signedIn => authenticatedChild,
      SessionStatus.signedOut => unauthenticatedChild,
    };
  }
}
```

---

## Token Refresh

The `AuthInterceptor` automatically handles token refresh on 401 errors. No manual intervention needed in most cases.

### Manual Token Refresh

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/di/providers.dart' show signOutProvider;
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/di/auth_providers.dart';
import 'package:flutter_starter/features/auth/domain/auth_error_codes.dart';

Future<Result<String>> refreshSession(WidgetRef ref) async {
  final result = await ref.read(refreshTokenUseCaseProvider)();
  if (result.failureOrNull?.code == AuthErrorCodes.refreshTokenExpired) {
    await ref.read(signOutProvider)();
  }
  // Success has already persisted the token pair in the repository.
  // SESSION_TERMINATED belongs to an ended attempt: never clear a newer
  // session for it. The caller can render/retry other failures separately.
  return result;
}
```

---

## Related APIs

- [Network APIs](../core/network.md) - ApiClient and interceptors
- [Error Handling](../core/errors.md) - Exception and Failure types
- [Common Patterns](common-patterns.md) - Common usage patterns


