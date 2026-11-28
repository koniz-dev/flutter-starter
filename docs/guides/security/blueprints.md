# Security blueprints (optional modules)

Code in this file is **not** checked into the starter. Use it as a copy-paste starting point after you read the [Implementation guide](./implementation.md) and [Audit](./audit.md).

---

## Session management

### Step 1: Session manager

Keep the core manager independent of feature implementations: inject the sign-out action instead of importing `AuthRepository`. The action supplied below updates the visible session and delegates to repository cleanup/revocation.

```dart
// Blueprint: lib/core/security/session_manager.dart (add this file yourself)
import 'dart:async';
import 'package:flutter_starter/core/contracts/storage_contracts.dart';

/// Manages user session timeout and activity tracking
class SessionManager {
  SessionManager({
    required this.tokenStore,
    required this.signOut,
  });

  final ITokenStore tokenStore;
  final Future<void> Function() signOut;

  Timer? _sessionTimer;
  static const Duration sessionTimeout = Duration(hours: 24);
  DateTime? _lastActivity;

  /// Initialize session manager
  void initialize() {
    resetSessionTimer();
    _lastActivity = DateTime.now();
  }

  /// Reset session timer (call on user activity)
  void resetSessionTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = Timer(
      sessionTimeout,
      () => unawaited(_handleSessionTimeout()),
    );
    _lastActivity = DateTime.now();
  }

  /// Handle user activity (call from user interactions)
  void onUserActivity() {
    resetSessionTimer();
  }

  /// Call when the app returns to the foreground.
  ///
  /// A suspended app runs no timers, so the session may have expired in the
  /// background. Sign out first if it did, then start a fresh timer.
  Future<void> onResume() async {
    final lastActivity = _lastActivity;
    if (lastActivity != null &&
        DateTime.now().difference(lastActivity) >= sessionTimeout) {
      // Cleared first, so a second resume during sign-out does not repeat it.
      _sessionTimer?.cancel();
      _lastActivity = null;
      await _handleSessionTimeout();
    }
    resetSessionTimer();
  }

  Future<void> _handleSessionTimeout() async {
    try {
      if (await tokenStore.getAccessToken() == null) return;
    } on Object {
      // An unreadable credential must not skip the logout attempt.
    }
    await signOut();
  }

  Duration? getTimeUntilTimeout() {
    if (_lastActivity == null) return null;
    final elapsed = DateTime.now().difference(_lastActivity!);
    final remaining = sessionTimeout - elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  void dispose() {
    _sessionTimer?.cancel();
  }
}
```

### Step 2: App lifecycle (illustrative)

Wrap the existing app **inside its configured provider scope** (`UncontrolledProviderScope` in the default bootstrap) with `SessionActivityTracker(child: const MyApp())`; retain the current router and localization setup. The default app scope already binds `signOutProvider` through `authModuleOverrides`. Wire other activity events to `onUserActivity` as your timeout policy requires; this wrapper shows the lifecycle hook. The resume hook calls `onResume`, not `onUserActivity`: the timer cannot fire while the app is suspended, so returning to the foreground is where an idle session has to end.

```dart
// Blueprint: lib/features/auth/presentation/widgets/session_activity_tracker.dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/di/providers.dart';
import 'package:flutter_starter/core/security/session_manager.dart';
import 'package:material_ui/material_ui.dart';

class SessionActivityTracker extends ConsumerStatefulWidget {
  const SessionActivityTracker({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SessionActivityTracker> createState() =>
      _SessionActivityTrackerState();
}

class _SessionActivityTrackerState extends ConsumerState<SessionActivityTracker>
    with WidgetsBindingObserver {
  late final SessionManager _sessionManager;

  @override
  void initState() {
    super.initState();
    _sessionManager = SessionManager(
      tokenStore: ref.read(tokenStoreProvider),
      signOut: ref.read(signOutProvider),
    )..initialize();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionManager.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_sessionManager.onResume());
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

---

## GDPR and consent UI

### Step 1: Consent manager

```dart
// Blueprint: lib/core/privacy/consent_manager.dart
import 'package:flutter_starter/core/storage/secure_storage_service.dart';

/// Manages user consent for GDPR-style workflows
class ConsentManager {
  ConsentManager(this.secureStorageService);

  final SecureStorageService secureStorageService;

  static const String consentKey = 'user_consent_given';
  static const String consentVersionKey = 'consent_version';
  static const String consentTimestampKey = 'consent_timestamp';
  static const int currentConsentVersion = 1;

  Future<bool> hasUserConsented() async {
    final consented = await secureStorageService.getBool(consentKey);
    final version = await secureStorageService.getInt(consentVersionKey);
    return consented == true && version == currentConsentVersion;
  }

  Future<void> recordConsent({
    required bool accepted,
    required Map<String, bool> consentDetails,
  }) async {
    await secureStorageService.setBool(consentKey, value: accepted);
    await secureStorageService.setInt(consentVersionKey, currentConsentVersion);
    await secureStorageService.setInt(
      consentTimestampKey,
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
    );
    for (final entry in consentDetails.entries) {
      await secureStorageService.setBool(
        'consent_${entry.key}',
        value: entry.value,
      );
    }
    if (accepted) {
      await _applyConsentPreferences(consentDetails);
    } else {
      await _revokeConsent();
    }
  }

  Future<void> _applyConsentPreferences(Map<String, bool> preferences) async {
    // Wire analytics / crash / marketing from preferences
  }

  Future<void> _revokeConsent() async {
    // Disable vendors, delete IDs where required
  }

  Future<DateTime?> getConsentTimestamp() async {
    final timestamp = await secureStorageService.getInt(consentTimestampKey);
    if (timestamp == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
  }

  Future<bool> needsConsentRenewal() async {
    final timestamp = await getConsentTimestamp();
    if (timestamp == null) return true;
    final oneYearAgo = DateTime.now().subtract(const Duration(days: 365));
    return timestamp.isBefore(oneYearAgo);
  }
}
```

### Step 2: Consent screen

```dart
// Blueprint: lib/features/privacy/presentation/screens/consent_screen.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/privacy/consent_manager.dart';
import 'package:material_ui/material_ui.dart';

// Add consentManagerProvider in your DI layer.

class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _analyticsConsent = false;
  bool _crashReportingConsent = false;
  bool _marketingConsent = false;

  static const _categories = ['analytics', 'crash_reporting', 'marketing'];

  /// Accept All and Reject All set every category, whatever the checkboxes
  /// show; only Save choices records the checkboxes. Storing the checkboxes
  /// on Reject All left a ticked category stored as granted.
  Future<void> _record({
    required bool accepted,
    required Map<String, bool> details,
  }) async {
    final consentManager = ref.read(consentManagerProvider);
    await consentManager.recordConsent(
      accepted: accepted,
      consentDetails: details,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _acceptAll() => _record(
    accepted: true,
    details: {for (final category in _categories) category: true},
  );

  Future<void> _rejectAll() => _record(
    accepted: false,
    details: {for (final category in _categories) category: false},
  );

  Future<void> _saveChoices() => _record(
    accepted: true,
    details: {
      'analytics': _analyticsConsent,
      'crash_reporting': _crashReportingConsent,
      'marketing': _marketingConsent,
    },
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Consent')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('We value your privacy',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            CheckboxListTile(
              title: const Text('Analytics'),
              value: _analyticsConsent,
              onChanged: (v) => setState(() => _analyticsConsent = v ?? false),
            ),
            CheckboxListTile(
              title: const Text('Crash Reporting'),
              value: _crashReportingConsent,
              onChanged: (v) =>
                  setState(() => _crashReportingConsent = v ?? false),
            ),
            CheckboxListTile(
              title: const Text('Marketing'),
              value: _marketingConsent,
              onChanged: (v) =>
                  setState(() => _marketingConsent = v ?? false),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: _acceptAll,
              child: const Text('Accept All'),
            ),
            OutlinedButton(
              onPressed: _rejectAll,
              child: const Text('Reject All'),
            ),
            TextButton(
              onPressed: _saveChoices,
              child: const Text('Save choices'),
            ),
          ],
        ),
      ),
    );
  }
}
```

---

[← Back to implementation guide](./implementation.md)
