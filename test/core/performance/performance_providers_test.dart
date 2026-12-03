import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/performance/i_performance_service.dart';
import 'package:flutter_starter/core/performance/noop_performance_service.dart';
import 'package:flutter_starter/core/performance/performance_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('performanceServiceProvider', () {
    test('should provide IPerformanceService instance', () {
      final container = ProviderContainer();
      final service = container.read(performanceServiceProvider);

      expect(service, isA<IPerformanceService>());
    });

    test('should provide NoOpPerformanceService by default', () {
      final container = ProviderContainer();
      final service = container.read(performanceServiceProvider);

      expect(service, isA<NoOpPerformanceService>());
    });

    test('should provide singleton instance', () {
      final container = ProviderContainer();
      final service1 = container.read(performanceServiceProvider);
      final service2 = container.read(performanceServiceProvider);

      expect(service1, same(service2));
    });

    test('should be accessible as Provider', () {
      final container = ProviderContainer();
      expect(() => container.read(performanceServiceProvider), returnsNormally);
    });
  });

  group('Provider Integration', () {
    test('should work with ProviderContainer', () {
      final container = ProviderContainer();
      expect(() {
        container.read(performanceServiceProvider);
      }, returnsNormally);
    });

    test('should handle multiple reads', () {
      final container = ProviderContainer();
      for (var i = 0; i < 5; i++) {
        final service = container.read(performanceServiceProvider);
        expect(service, isA<IPerformanceService>());
      }
    });
  });
}
