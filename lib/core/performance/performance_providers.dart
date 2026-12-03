import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/performance/noop_performance_service.dart';

/// Provider for [IPerformanceService] instance
///
/// By default, this uses [NoOpPerformanceService] which has zero external
/// dependencies. To enable Firebase Performance monitoring, override this
/// provider in `createAppContainer` (`lib/main.dart`), the one container the
/// app runs on, by adding it to the list that already holds
/// `authModuleOverrides`:
///
/// ```dart
/// overrides: <Override>[
///   ...authModuleOverrides,
///   performanceServiceProvider.overrideWith(
///     (ref) => FirebasePerformanceService(),
///   ),
///   ...overrides,
/// ],
/// ```
///
/// Declaring a second `performanceServiceProvider` instead creates a new
/// provider that nothing reads.
final performanceServiceProvider = Provider<IPerformanceService>((ref) {
  return NoOpPerformanceService();
});
