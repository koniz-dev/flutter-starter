import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/performance/performance_attributes.dart';
import 'package:flutter_starter/core/utils/result.dart';

/// Mixin for use case performance monitoring
///
/// This mixin provides convenient methods for tracking use case operations
/// with performance monitoring.
///
/// Usage - override [performanceService] with a real service, or the mixin
/// traces nothing (its default is `null`):
///
/// ```dart
/// // compile
/// import 'package:flutter_starter/core/performance/i_performance_service.dart';
/// import 'package:flutter_starter/core/performance/performance_usecase_mixin.dart';
/// import 'package:flutter_starter/core/utils/result.dart';
///
/// abstract class ItemsRepository {
///   Future<Result<List<String>>> getItems();
/// }
///
/// class GetItemsUseCase with PerformanceUseCaseMixin {
///   GetItemsUseCase({
///     required this.repository,
///     IPerformanceService? performanceService,
///   }) : _performanceService = performanceService;
///
///   final ItemsRepository repository;
///   final IPerformanceService? _performanceService;
///
///   // The override that makes tracing happen.
///   @override
///   IPerformanceService? get performanceService => _performanceService;
///
///   Future<Result<List<String>>> call() {
///     return measureUseCaseOperation(
///       operationName: 'get_items',
///       operation: repository.getItems,
///     );
///   }
/// }
/// ```
mixin PerformanceUseCaseMixin {
  /// Get the performance service instance
  /// Override this to provide the service
  IPerformanceService? get performanceService => null;

  /// The `error_type` attribute recorded when an operation returns [failure]
  ///
  /// Defaults to [PerformanceAttributes.errorTypeOf], which names the
  /// template's own failures and reports any other subclass as `Failure`.
  /// Override it to name your own failures - spelled out, not taken from
  /// `runtimeType`, which an `--obfuscate` build minifies.
  String performanceErrorType(Failure failure) =>
      PerformanceAttributes.errorTypeOf(failure);

  /// Measure a use case operation with automatic performance tracking
  ///
  /// This method automatically:
  /// - Creates a trace for the operation
  /// - Records success/error metrics
  /// - Adds operation name as attribute
  ///
  /// [operationName] - Name of the operation (e.g., 'get_items', 'login')
  /// [operation] - The use case operation to measure
  /// [attributes] - Optional additional attributes
  /// Returns the result of the operation
  Future<Result<T>> measureUseCaseOperation<T>({
    required String operationName,
    required Future<Result<T>> Function() operation,
    Map<String, String>? attributes,
  }) async {
    final service = performanceService;
    if (service == null || !service.isEnabled) {
      return await operation();
    }

    final operationAttributes = <String, String>{
      PerformanceAttributes.operationName: operationName,
      PerformanceAttributes.operationType: 'usecase',
      ...?attributes,
    };

    // No try/catch around measureOperation. It awaits `operation` inside
    // itself, so a catch here cannot tell "instrumentation threw" from "the
    // wrapped operation threw" - and re-running `operation` in the fallback
    // executed the use case twice. Instrumentation failures propagate to the
    // caller instead of being papered over with a second execution.
    final result = await service.measureOperation<Result<T>>(
      name: 'usecase_$operationName',
      operation: operation,
      attributes: operationAttributes,
    );

    final failure = result.failureOrNull;
    if (failure != null) {
      // startTrace only creates a trace; it does not start it. A trace that
      // is never started and never stopped is never reported, so start and
      // stop it here.
      final trace = service.startTrace('usecase_${operationName}_error');
      if (trace != null) {
        trace
          ..startSync()
          ..putAttribute(
            PerformanceAttributes.errorType,
            performanceErrorType(failure),
          )
          ..stopSync();
      }
    }

    return result;
  }
}
