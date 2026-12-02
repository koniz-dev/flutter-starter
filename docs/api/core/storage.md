# Storage APIs

Storage services for persisting data locally.

## Overview

The storage layer provides two services:
- `StorageService` - For non-sensitive data (uses SharedPreferences)
- `SecureStorageService` - For sensitive data (uses encrypted storage)
- `IKeyValueStore` - Contract for non-sensitive key-value persistence
- `ITokenStore` - Contract for access/refresh token lifecycle
- `ILocalDatabase` - Interface for advanced relational/document storage (Template)

Both implement the `IStorageService` interface for consistent API.

The decoupled runtime path now uses `IKeyValueStore` and `ITokenStore` in
auth/network boundaries to avoid direct concrete coupling.

## Replace storage, including startup migrations

Overriding only `keyValueStoreProvider` or `tokenStoreProvider` changes feature
storage, but does not replace startup migrations. Override
`storageMigrationServiceProvider` with `StorageMigrationService.withStores` and
keep awaiting `storageInitializationProvider.future` in the existing bootstrap.
The service accepts `IStorageService` for both stores and requires explicit
initializers. Each initializer is awaited before that store's migration; regular
storage migrates before secure storage. The original constructor retains the
SharedPreferences/secure-storage defaults. The service's public store properties
are now typed as `IStorageService`; code calling concrete-only methods through
those properties should retain its adapter reference or use the initialization
callbacks and migration methods instead.

The following helper wires all storage ports in one composition-root override
list. `preferences` and `regularStorage` must use the same backing data;
`tokens` must use the same protected vault as `secureStorage`. A regular adapter
can implement both `IStorageService` and `IKeyValueStore`. The existing
localization provider also consumes `keyValueStoreProvider`, so startup locale
restoration follows the replacement preferences.

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_starter/core/contracts/storage_contracts.dart';
import 'package:flutter_starter/core/di/providers.dart';
import 'package:flutter_starter/core/logging/logging_providers.dart';
import 'package:flutter_starter/core/network/api_client.dart';
import 'package:flutter_starter/core/storage/storage_migration_service.dart';
import 'package:flutter_starter/core/storage/storage_service.dart';

List<Override> replacementStorageOverrides({
  required IStorageService regularStorage,
  required IKeyValueStore preferences,
  required IStorageService secureStorage,
  required ITokenStore tokens,
  required Future<void> Function() initializeRegular,
  required Future<void> Function() initializeSecure,
  required ApiClient Function(Ref ref) createApiClient,
}) {
  return [
    keyValueStoreProvider.overrideWithValue(preferences),
    tokenStoreProvider.overrideWithValue(tokens),
    iStorageServiceProvider.overrideWithValue(regularStorage),
    storageMigrationServiceProvider.overrideWith((ref) {
      return StorageMigrationService.withStores(
        storageService: regularStorage,
        secureStorageService: secureStorage,
        loggingService: ref.read(loggingServiceProvider),
        initializeRegularStorage: initializeRegular,
        initializeSecureStorage: initializeSecure,
      );
    }),
    apiClientProvider.overrideWith(createApiClient),
  ];
}
```

Pass this list to `createAppContainer(overrides: ...)` in `main.dart`; its auth
module bindings remain in place. `iStorageServiceProvider` serves legacy callers;
the live preferences and locale path uses `keyValueStoreProvider`. The API
factory is needed when eliminating default backends entirely: the default Dio
HTTP cache still reads `StorageService` and the default API provider resolves
the concrete services. Use the
[alternate transport recipe](../examples/api-integration.md#replace-the-http-transport)
with the replacement cache, token/session ports and documented policies. Keep
ownership and disposal of these externally supplied stores explicit; `IStorageService`
has no close method. For startup-only migration replacement, override just the
migration service; the remaining defaults still exist by design.

Replacement stores must preserve these rules:

- Initialization can be asynchronous and must fail by throwing. A ready/lazy
  store supplies an explicit no-op. Startup catches failures and offers the
  same retry flow; initializers must tolerate a later retry against the same
  persisted data. A successful regular migration may precede a secure failure.
- Reads must distinguish missing data from read failures and wrong types.
  If `getString` hides vault errors, implement `IStrictStringRead` on that same
  instance. Migration executors use `getStringOrThrow` for version/data reads;
  do not wrap away that capability or map a failed read to a fresh install.
- Return `false` or throw on rejected writes/deletes. Keep schema version and
  migration-status keys in each store; do not stamp success before data has
  persisted or bypass downgrade/order checks. A retry resumes the existing
  executor's recovery behavior.
- The secure backend must protect credentials. Implement `ITokenStore`'s
  mutation ordering, certified snapshots/revisions and conditional writes,
  including clear failures and late writes during logout. A preferences store
  or a plain string adapter does not supply those guarantees automatically.

Neither a provider override nor this recipe removes imports/native packages
from the template. Remove default implementation files only after all remaining
consumers and tests have been adapted. The
[storage migration guide](../../guides/features/storage-migration-guide.md)
explains schema changes and recovery.

<!-- symbol: lib/core/storage/storage_migration_service.dart StorageMigrationService.withStores -->
<!-- symbol: lib/core/di/providers.dart storageMigrationServiceProvider -->
<!-- symbol: lib/core/di/providers.dart storageInitializationProvider -->

---

## IStorageService

Abstract interface for storage operations.

**Location:** `lib/core/storage/storage_service.dart`

### Methods

```dart
/// Retrieves a string value from storage by [key]
Future<String?> getString(String key);

/// Stores a string [value] in storage with the given [key]
Future<bool> setString(String key, String value);

/// Retrieves an integer value from storage by [key]
Future<int?> getInt(String key);

/// Stores an integer [value] in storage with the given [key]
Future<bool> setInt(String key, int value);

/// Retrieves a boolean value from storage by [key]
Future<bool?> getBool(String key);

/// Stores a boolean [value] in storage with the given [key]
Future<bool> setBool(String key, {required bool value});

/// Retrieves a double value from storage by [key]
Future<double?> getDouble(String key);

/// Stores a double [value] in storage with the given [key]
Future<bool> setDouble(String key, double value);

/// Retrieves a list of strings from storage by [key]
Future<List<String>?> getStringList(String key);

/// Stores a list of strings [value] in storage with the given [key]
Future<bool> setStringList(String key, List<String> value);

/// Removes a value from storage by [key]
Future<bool> remove(String key);

/// Clears all values from storage
Future<bool> clear();

/// Checks if storage contains a value for the given [key]
Future<bool> containsKey(String key);
```

---

## StorageService

Implementation of storage service using SharedPreferences for non-sensitive data.

**Location:** `lib/core/storage/storage_service.dart`

### Constructor

```dart
/// Creates a [StorageService] instance
StorageService();
```

### Features

- Uses SharedPreferences for persistence
- Lazy initialization of SharedPreferences instance
- Thread-safe operations
- Suitable for: user preferences, cached data, app settings

### Initialization

```dart
final storage = StorageService();
await storage.init(); // Optional explicit initialization
```

### Usage Examples

```dart
final storage = ref.read(storageServiceProvider);

// Store values
await storage.setString('username', 'john');
await storage.setInt('user_id', 123);
await storage.setBool('is_dark_mode', value: true);
await storage.setDouble('rating', 4.5);
await storage.setStringList('tags', ['flutter', 'dart']);

// Retrieve values
final username = await storage.getString('username');
final userId = await storage.getInt('user_id');
final isDarkMode = await storage.getBool('is_dark_mode');
final rating = await storage.getDouble('rating');
final tags = await storage.getStringList('tags');

// Check if key exists
final exists = await storage.containsKey('username');

// Remove value
await storage.remove('username');

// Clear all
await storage.clear();
```

---

## SecureStorageService

Secure storage service implementation using flutter_secure_storage for sensitive data.

**Location:** `lib/core/storage/secure_storage_service.dart`

### Constructor

```dart
/// Creates a [SecureStorageService] instance with platform-specific options
/// 
/// Platform-specific:
/// - Android: the plugin's default cipher storage (no AndroidOptions passed)
/// - iOS: Uses Keychain with first unlock accessibility
SecureStorageService();
```

### Features

- Encrypted storage on Android (AES-GCM, Keystore-backed key)
- Keychain storage on iOS
- Implements `IStorageService` interface
- Safe error handling (returns null/false on errors)
- Suitable for non-session secrets such as API keys and sensitive application data. Access/refresh credentials go through `ITokenStore`; the auth repository coordinates their lifecycle.

### Platform-Specific Behavior

**Android:**
- Uses `flutter_secure_storage`'s default Android options; `SecureStorageService`
  passes no `AndroidOptions`
- Values are encrypted with AES-GCM; the AES key is wrapped with RSA-OAEP by a
  key held in the Android Keystore
- `resetOnError` is `true` (the plugin default): if the key cannot be
  recovered - for example after a backup is restored to another device - the
  plugin deletes every stored value, and the user has to sign in again

**iOS:**
- Uses Keychain
- Accessibility: `first_unlock_this_device`
- Data is encrypted and protected by iOS security

**Web:**
- `SecureStorageService` passes no web options, so `flutter_secure_storage_web`
  keeps every value - the access and refresh tokens included - in the page's
  `window.localStorage`
- Values are AES-GCM encrypted with WebCrypto, but with no wrap key the plugin
  stores the AES key itself, raw, in the same `localStorage`. The encryption
  therefore protects nothing from code running on the origin: **any script that
  runs on the page (an XSS, a compromised dependency) can read both tokens**
- There is no web equivalent of the Keystore or Keychain to fix this in the
  client. What an adopter shipping web should do instead:
  - send a strict Content-Security-Policy as a response header, so injected
    script does not run in the first place (see the security implementation
    guide, and mind Flutter's own CanvasKit and font origins)
  - keep access tokens short-lived
  - have the server keep the refresh token in an `httpOnly`, `Secure`,
    `SameSite` cookie, so it never reaches `localStorage` at all
- A `wrapKey` web option only moves the key into the JavaScript bundle, which
  the same script can read; it is not a fix

### Session credentials

Use `ITokenStore` (from `tokenStoreProvider`) for access and refresh tokens.
`AuthRepository` owns login, registration, refresh and sign-out; its local data
source uses that contract rather than the adapter's platform keys. The token
store also coordinates queued writes and its in-memory snapshot.

```dart
final tokenStore = ref.read(tokenStoreProvider);
final accessToken = await tokenStore.getAccessToken();
final refreshToken = await tokenStore.getRefreshToken();
```

Do not print token values. For sign-out, use `AuthRepository.logout()`, normally
through the auth controller or `signOutProvider` in UI code.

### Versioned refresh-result adoption

Custom `ITokenStore` implementations must also implement these operations:

| Member | Contract |
|---|---|
| `credentialRevision` | An opaque object shared by all writers over the same backing store. Its identity changes synchronously when any credential write or delete is issued, even if that operation later fails. Writing A, then B, then A must not restore the old revision. |
| `getAccessTokenSnapshot()` | Returns an `AccessTokenSnapshot` with a token and revision certified after the read, or `null` when concurrent/pending operations make the value uncertain. A non-null snapshot whose `token` is null means the credential is cleared. |
| `setAccessTokenIfCurrent(snapshot, token)` | Compares the snapshot and reserves mutation order before any await. Returns `AccessTokenWriteResult.applied`, `.conflict`, or `.failed`; platform errors may still throw. Foreign/stale snapshots cannot authorize a write. |

Do not implement conditional adoption as a separate `getAccessToken()` followed
by `setAccessToken()`: a later rotation can land between them. Every credential
mutation must participate in the same revision and ordering mechanism, including
clears, failed attempts and operations that bypass a bounded wait. A later-issued
write/delete retains precedence when an older platform call lands late.
Failure does not prove that a platform call had no effect: a superseded call
that applies and then returns false or throws must also repair the known newer
state before another snapshot can be certified.

`SecureTokenStore` shares this state across stores wrapping one
`SecureStorageService`. Its certified read bounds the platform read and refuses
uncertain snapshots while writes or repairs are pending. The existing late-write
repair and failed-repair limitations above still apply; a snapshot does not make
the underlying platform transaction atomic.

The certification/reservation point selects a credential; it does not lock an
independent rotation through a network request. Consumers recheck revision
identity before using a selection and reject or reselect when it changes.
Session-generation checks and coordinated repository sign-out remain necessary.
These primitives belong in credential lifecycle code, not UI sign-out actions.

### Usage Examples

Use the raw secure service only for secrets outside the session lifecycle:

```dart
final secureStorage = ref.read(secureStorageServiceProvider);

final saved = await secureStorage.setString('api_key', 'example-api-key');
if (!saved) throw const CacheException('Secret storage write failed');
final apiKey = await secureStorage.getString('api_key');

final removed = await secureStorage.remove('api_key');
if (!removed) throw const CacheException('Secret storage deletion failed');
```

### Error Handling

SecureStorageService handles errors gracefully:
- Returns `null` for get operations on error
- Returns `false` for set/remove operations on error
- Never throws exceptions

```dart
final apiKey = await secureStorage.getString('api_key');
if (apiKey == null) {
  // The non-session secret does not exist, or a platform read failed
  // Handle accordingly
}
```

---

## When to Use Which Service

### Use StorageService for:
- User preferences (theme, language)
- App settings
- Cached data (non-sensitive)
- Feature flags
- Any non-sensitive data

### Use SecureStorageService for:
- Non-session secrets; use `ITokenStore` for access/refresh credentials
- Passwords
- API keys
- Credit card information
- Any sensitive or personal data

---

## Local Database (Advanced Storage)

The project provides an interface `ILocalDatabase` for advanced offline storage (Listings, Searching, Schema-based) which complements the simple Key-Value `IStorageService`.

**Location:** `lib/core/storage/local_database.dart`

### Interface

The template conforms to `ILocalDatabase`:

```dart
abstract class ILocalDatabase {
  /// Initialize or open the database connection
  Future<void> init();

  /// Save a single model/document
  Future<void> save<T>(T object);

  /// Save a list of models/documents
  Future<void> saveAll<T>(List<T> objects);

  /// Retrieve all objects of type T
  Future<List<T>> getAll<T>();

  /// Retreive a single object by its primary key
  Future<T?> getById<T>(int id);

  /// Delete an object by its primary key
  Future<bool> delete<T>(int id);

  /// Clears the entire table/collection for type T
  Future<void> clear<T>();

  /// Close connection
  Future<void> close();
}
```

### Isar Implementation Template

A ready-to-uncomment implementation on **Isar** (high-performance NoSQL for
Flutter), through the community-maintained Isar 3 packages
([publisher](https://pub.dev/publishers/isar-community.dev/packages)). It
runs on Android, iOS, macOS, Windows and Linux, **not on the web**: Isar 3
cannot open a database in the browser, so a web build of an app that wires
this template in throws at `init()`.

**Location:** `lib/core/storage/isar_database_template.dart`

#### Setup

1. Run: `flutter pub add isar_community isar_community_flutter_libs`
2. Run: `flutter pub add --dev isar_community_generator`
3. Put your collections in `lib/core/storage/collections/` (a documented
   class annotated `@collection`, in a file with `part '<file>.g.dart';`).
   Isar's generated code is not clean under `very_good_analysis`, so exclude
   it in `analysis_options.yaml`:

   ```yaml
   analyzer:
     exclude:
       - lib/core/storage/collections/*.g.dart
   ```

   Then run `dart run build_runner build --delete-conflicting-outputs`.
4. Uncomment the imports and code in the template file and list your schemas
   in `Isar.open`.
5. Delete `test/docs/isar_template_setup_test.dart`, which checks these
   instructions, and replace `test/core/storage/isar_database_template_test.dart`,
   which tests the inactive template, with tests of your collections.

Use these packages rather than the original `isar` / `isar_generator` 3.x:
their generator needs `source_gen` 1.x, while this project's `freezed` 4
needs `source_gen` 3 or later, so `flutter pub add --dev isar_generator`
fails version solving here. `isar_community_generator` resolves from 3.4.1.

The default starter does not bind `ILocalDatabase` in DI, so this remains fully optional.


---

## Best Practices

### 1. Use the Token Lifecycle Contract

Auth data sources use `ITokenStore`, not string keys on a storage adapter.
Application sign-in and refresh flows should use the auth repository/controller.

```dart
final tokenStore = ref.read(tokenStoreProvider);
final accessToken = await tokenStore.getAccessToken();
```

### 2. Initialize Storage Before Use

```dart
// In main.dart
await container.read(storageInitializationProvider.future);
```

### 3. Handle Null Values

```dart
final value = await storage.getString('key');
if (value != null) {
  // Use value
} else {
  // Handle missing value
}
```

### 4. Use Constants for Non-Session Keys

```dart
class SecretKeys {
  static const String serviceApiKey = 'service_api_key';
}

final saved = await secureStorage.setString(SecretKeys.serviceApiKey, apiKey);
if (!saved) throw const CacheException('Secret storage write failed');
```

Session key names are an implementation detail of the token store; do not
redeclare them in application storage constants.

### 5. End Sessions Through the Auth Repository

`AuthRepository.logout()` clears session tokens, the cached user and HTTP
response cache and attempts server revocation. Calling the raw adapter's clear
or removal methods bypasses token-store ordering and can leave stale in-memory
credentials or let an in-flight write restore a deleted token. In UI code, use
the sign-out action, which delegates through the auth controller to that
repository and updates the visible auth state:

```dart
Future<void> logout() => ref.read(signOutProvider)();
```

---

## Related APIs

- [Network](network.md) - Reads session credentials through `ITokenStore`
- [Features - Auth Providers](../features/auth/providers.md) - Uses storage services
- [Configuration](../../guides/configuration.md) - AppConfig for configuration


