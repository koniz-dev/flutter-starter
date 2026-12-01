# Utility APIs

Utility classes for common operations.

## Overview

The utilities layer provides:
- `Result<T>` - Type-safe success/failure handling
- `JsonHelper` - Safe JSON operations
- `DateFormatter` - Date formatting utilities
- `Validators` - Input validation utilities

---

## Result

Sealed class for handling success and failure states with type-safe pattern matching.

**Location:** `lib/core/utils/result.dart`

### Types

- `Success<T>` - Success result containing data of type T
- `ResultFailure<T>` - Failure result containing typed failure information

### Success

```dart
final class Success<T> extends Result<T> {
  const Success(this.data);
  final T data;
}
```

### ResultFailure

```dart
final class ResultFailure<T> extends Result<T> {
  const ResultFailure(this.failure);
  final Failure failure;
  String get message => failure.message;
  String? get code => failure.code;
}
```

### Value Equality

Results compare by variant and payload, independently of the generic type
argument. For example, `Success<Object>('same')` equals
`Success<String>('same')` in both directions and has the same hash code.
`ResultFailure<Object>(ServerFailure('boom'))` similarly equals
`ResultFailure<String>(ServerFailure('boom'))`. Equivalent results can be used
interchangeably as `Set` members and `Map` keys.

A success never equals a failure. Payload equality uses the payload's own `==`;
collections such as lists retain identity equality rather than deep equality.
Use immutable payloads when using results as hash collection keys.

### Extension Methods

#### Properties

```dart
/// Check if result is success
bool get isSuccess;

/// Check if result is failure
bool get isFailure;

/// Get data if success, null otherwise
T? get dataOrNull;

/// Get error message if failure, null otherwise
String? get errorOrNull;

/// Get typed failure if failure, null otherwise
Failure? get failureOrNull;
```

#### Methods

```dart
/// Map the data if success
Result<R> map<R>(R Function(T data) mapper);

/// Map the error if failure
Result<T> mapError(String Function(String message) mapper);

/// Pattern matching helper using Dart 3.0 switch expressions
R when<R>({
  required R Function(T data) success,
  required R Function(Failure failure) failureCallback,
});
```

### Usage Examples

These `Result` examples handle a user lookup. UI sign-in instead awaits `ref.read(authNotifierProvider.notifier).login(email, password)` and observes `AuthState`; that method publishes the session and returns `Future<void>`, not a `Result`.

#### Basic Usage

```dart
final result = await getUserUseCase();

// Check result type
if (result.isSuccess) {
  final user = result.dataOrNull;
  print('User: ${user?.email}');
} else {
  final error = result.errorOrNull;
  print('Error: $error');
}
```

#### Pattern Matching

```dart
final result = await getUserUseCase();
result.when(
  success: (user) {
    print('User: ${user.email}');
    handleSuccess(user);
  },
  failureCallback: (failure) {
    if (failure is AuthFailure) {
      showError('Authentication failed: ${failure.message}');
    } else if (failure is NetworkFailure) {
      showError('Network error: ${failure.message}');
    } else {
      showError('Error: ${failure.message}');
    }
  },
);
```

#### Mapping Results

```dart
// Map success data
final userResult = await getUserUseCase();
final emailResult = userResult.map((user) => user.email);

// Map error message
final result = await someOperation();
final friendlyResult = result.mapError((msg) => 'User-friendly: $msg');
```

---

## JsonHelper

JSON helper utilities for safe JSON operations.

**Location:** `lib/core/utils/json_helper.dart`

### Decoding Methods

```dart
/// Safely decode a JSON string to a Map or List
/// Returns null if decoding fails
static dynamic decode(String? jsonString);

/// Safely decode a JSON string to a Map<String, dynamic>
/// Returns null if decoding fails or result is not a Map
static Map<String, dynamic>? decodeMap(String? jsonString);

/// Safely decode a JSON string to a List
/// Returns null if decoding fails or result is not a List
static List<dynamic>? decodeList(String? jsonString);
```

### Encoding Methods

```dart
/// Encode an object to a JSON string
/// Returns null if encoding fails
static String? encode(dynamic object);

/// Encode an object to a pretty-printed JSON string
/// Returns null if encoding fails
static String? encodePretty(dynamic object);
```

### Value Extraction Methods

```dart
/// Safely get a value from a Map by key
static T? getValue<T>(Map<String, dynamic>? map, String key);

/// Safely get a String value from a Map by key
static String? getString(Map<String, dynamic>? map, String key);

/// Safely get an int value from a Map by key
static int? getInt(Map<String, dynamic>? map, String key);

/// Safely get a double value from a Map by key
static double? getDouble(Map<String, dynamic>? map, String key);

/// Safely get a bool value from a Map by key
static bool? getBool(Map<String, dynamic>? map, String key);

/// Safely get a Map from a Map by key
static Map<String, dynamic>? getMap(Map<String, dynamic>? map, String key);

/// Safely get a List from a Map by key
static List<dynamic>? getList(Map<String, dynamic>? map, String key);

/// Safely get a List of a specific type from a Map by key
static List<T>? getListOf<T>(
  Map<String, dynamic>? map,
  String key,
  T Function(dynamic) converter,
);
```

### Utility Methods

```dart
/// Check if a JSON string is valid
static bool isValidJson(String? jsonString);

/// Merge two JSON maps, with the second map taking precedence
static Map<String, dynamic> merge(
  Map<String, dynamic>? map1,
  Map<String, dynamic>? map2,
);

/// Deep merge two JSON maps
static Map<String, dynamic> deepMerge(
  Map<String, dynamic>? map1,
  Map<String, dynamic>? map2,
);

/// Remove null values from a Map
static Map<String, dynamic> removeNulls(Map<String, dynamic>? map);

/// Convert a Map to a query string format
static String toQueryString(Map<String, dynamic>? map);
```

### Integer extraction contract

`getInt` accepts finite integral numbers or trimmed signed decimal/`0x` integer
text. The value must fit the signed 64-bit range and the target's `int` exactly.
Fractions, non-finite values, overflow and rounding return `null`; precision
already lost before calling the helper cannot be recovered. For decimal IDs
that must retain all digits across targets, keep the string via `getString`.

| Input value | Result |
|---|---|
| `42`, `42.0`, `'42'`, `'0x2a'` | `42` |
| `1.9`, `1e20` | `null` |
| `'9223372036854775807'` | accepted on the VM; `null` on JavaScript, where that exact integer cannot be represented |

Code needing intentional truncation must validate its range and explicitly
truncate before extraction.

### Usage Examples

#### Decoding JSON

```dart
final jsonString = '{"name": "John", "age": 30}';
final map = JsonHelper.decodeMap(jsonString);
if (map != null) {
  final name = JsonHelper.getString(map, 'name'); // "John"
  final age = JsonHelper.getInt(map, 'age'); // 30
}
```

#### Encoding JSON

```dart
final data = {'name': 'John', 'age': 30};
final jsonString = JsonHelper.encode(data); // '{"name":"John","age":30}'
final prettyJson = JsonHelper.encodePretty(data); // Formatted JSON
```

#### Safe Value Extraction

```dart
final map = {'name': 'John', 'age': 30, 'active': true};
final name = JsonHelper.getString(map, 'name'); // "John"
final age = JsonHelper.getInt(map, 'age'); // 30
final active = JsonHelper.getBool(map, 'active'); // true
final email = JsonHelper.getString(map, 'email'); // null (key doesn't exist)
```

#### Working with Lists

```dart
final map = {'users': [{'name': 'John'}, {'name': 'Jane'}]};
final users = JsonHelper.getListOf<User>(
  map,
  'users',
  // The entity has no fromJson; the data-layer model parses JSON, and a
  // UserModel is a User.
  (json) => UserModel.fromJson(json as Map<String, dynamic>),
);
```

<!-- symbol: lib/features/auth/data/models/user_model.dart UserModel -->
<!-- symbol: lib/core/utils/json_helper.dart JsonHelper -->

---

## DateFormatter

Date formatting utilities using intl package.

**Location:** `lib/core/utils/date_formatter.dart`

It has two pairs with different contracts:

- **Display:** `formatDate` / `formatDateTime` / `formatTime` write
  wall-clock digits with **no timezone marker**, and `parseDate` /
  `parseDateTime` read them back as **local** time. This pair is for showing
  and re-reading a date a person typed. It is **lossy for a UTC `DateTime`**:
  `DateTime.utc(2024, 1, 15, 14, 30, 45)` formats as `2024-01-15 14:30:45`,
  which parses back on a UTC+7 device as an instant seven hours off.
- **Storage and transport:** `formatIso8601` / `parseIso8601` always go
  through UTC and always carry the `Z` designator, so no instant shifts. Use
  this pair for anything stored, sent to a server, or compared.

Every `parse*` method returns `null` for an out-of-range field
(`2024-02-30`, `T25:61`) instead of rolling it over.

### Methods

```dart
/// Format date to string (yyyy-MM-dd)
static String formatDate(DateTime date);

/// Format date and time to string (yyyy-MM-dd HH:mm:ss), no timezone marker
static String formatDateTime(DateTime dateTime);

/// Format time to string (HH:mm:ss)
static String formatTime(DateTime dateTime);

/// Parse string to date (local time)
static DateTime? parseDate(String dateString);

/// Parse string to date and time (local time)
static DateTime? parseDateTime(String dateTimeString);

/// Format as ISO-8601 in UTC, always ending in `Z` (lossless)
static String formatIso8601(DateTime dateTime);

/// Parse ISO-8601 into a UTC DateTime
static DateTime? parseIso8601(String value);
```
<!-- symbol: lib/core/utils/date_formatter.dart DateFormatter.formatIso8601 -->
<!-- symbol: lib/core/utils/date_formatter.dart DateFormatter.parseIso8601 -->

### Usage Examples

```dart
final now = DateTime.now();

// Format dates
final dateStr = DateFormatter.formatDate(now); // "2024-01-15"
final dateTimeStr = DateFormatter.formatDateTime(now); // "2024-01-15 10:30:45"
final timeStr = DateFormatter.formatTime(now); // "10:30:45"

// Parse dates
final date = DateFormatter.parseDate("2024-01-15");
final dateTime = DateFormatter.parseDateTime("2024-01-15 10:30:45");

// Store or send an instant: the lossless pair
final stored = DateFormatter.formatIso8601(now); // "2024-01-15T03:30:45.000Z"
final instant = DateFormatter.parseIso8601(stored); // a UTC DateTime
```

---

## Validators

Validation utilities for common input validation.

**Location:** `lib/core/utils/validators.dart`

### Methods

```dart
/// Validate email
static bool isValidEmail(String email);

/// Validate phone number (basic validation)
static bool isValidPhone(String phone);

/// Validate password (at least 8 characters)
static bool isValidPassword(String password);

/// 8+ characters with an uppercase letter, a lowercase letter, a digit and
/// a character outside [A-Za-z0-9]. Opt-in: the auth screens use
/// isValidPassword.
static bool isStrongPassword(String password);

/// Digits only, with an optional leading minus (`-12`)
static bool isNumeric(String s);

/// ASCII letters and digits only
static bool isAlphaNumeric(String s);

/// Validate URL
static bool isValidUrl(String url);

/// Check if string is empty or null
static bool isEmpty(String? value);
```

### Phone and URL contracts

`isValidPhone` checks a basic format of 7-15 ASCII digits, with an optional
leading `+`. It trims surrounding whitespace and allows spaces/hyphens between
digit groups. Local numbers may start with zero; a `+` country prefix may not.
Other punctuation and letters are rejected. It does not check national number
allocation. `StringExtensions.isValidPhone` delegates to the same contract.

| Phone input | Result |
|---|---|
| `'12'` | `false` |
| `'0912345678'` | `true` |
| `'+1 555 123 4567'` | `true` |

`isValidUrl` accepts absolute `http`, `https`, `ftp`, `ws` and `wss` URLs with an
ASCII DNS/punycode hostname, IPv4 or bracketed IPv6 address. Single labels such
as `localhost` and a trailing DNS root dot are supported. DNS labels contain
1-63 ASCII letters/digits/hyphens, begin/end with a letter or digit, and total
at most 253 characters without the root dot. Numeric ports use unsigned decimal
digits in 0-65535; an empty port separator is treated as omitted. Raw whitespace,
C0/C1 controls and backslashes are rejected; encode path
spaces and use the ASCII/punycode form for international hostnames. This checks
syntax, not reachability or authorization of a destination.

`'http://exa mple.com'`, `'http://.'` and `'javascript://alert(1)'` return `false`.
Callers needing another URI scheme should choose their own policy around
`Uri.tryParse`.

### Usage Examples

```dart
// Email validation
if (Validators.isValidEmail(email)) {
  // Email is valid
} else {
  showError('Invalid email address');
}

// Phone validation
if (Validators.isValidPhone(phone)) {
  // Phone is valid
}

// Password validation
if (Validators.isValidPassword(password)) {
  // Password is valid (at least 8 characters)
}

// URL validation
if (Validators.isValidUrl(url)) {
  // URL is valid
}

// Empty check
if (Validators.isEmpty(value)) {
  // Value is empty or null
}
```

---

## Related APIs

- [Errors](errors.md) - Failure types used in Result
- [Storage](storage.md) - Uses JsonHelper for caching
- [Network](network.md) - Uses Result for error handling


