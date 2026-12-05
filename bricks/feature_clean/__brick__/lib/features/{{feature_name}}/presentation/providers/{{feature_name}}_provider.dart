import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/session/session_providers.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/{{feature_name}}/di/{{feature_name}}_providers.dart';
import 'package:flutter_starter/features/{{feature_name}}/domain/entities/{{feature_name}}.dart';

/// UI state for the {{class_name}} screen.
///
/// Per-user state follows [sessionEpochProvider]: sign-out, a forced logout
/// and the next sign-in reset it, so one user never sees what the previous
/// user loaded. Keep that for any state you add that belongs to a user.
final {{class_name.camelCase()}}StateProvider =
    NotifierProvider<{{class_name}}Notifier, AsyncValue<{{class_name}}Entity?>>(
      {{class_name}}Notifier.new,
    );

/// Loads a {{class_name}} for the screen.
final class {{class_name}}Notifier extends Notifier<AsyncValue<{{class_name}}Entity?>> {
  int _loadToken = 0;

  @override
  AsyncValue<{{class_name}}Entity?> build() {
    // Rebuilt - back to nothing loaded - whenever the session changes.
    ref.watch(sessionEpochProvider);
    _loadToken++;
    return const AsyncData(null);
  }

  /// Loads the {{class_name}} identified by [id].
  Future<void> load(String id) async {
    final epoch = ref.read(sessionEpochProvider);
    final token = ++_loadToken;
    state = const AsyncLoading();
    final result = await ref.read(get{{class_name}}ByIdUseCaseProvider)(id);
    // Only the newest load in the current session may publish a result.
    if (!ref.mounted ||
        epoch != ref.read(sessionEpochProvider) ||
        token != _loadToken) {
      return;
    }
    state = result.when(
      success: AsyncData.new,
      failureCallback: (failure) => AsyncError(failure, StackTrace.current),
    );
  }
}
