import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/features/feature_flags/domain/feature_flags_manager.dart';
import 'package:flutter_starter/features/feature_flags/presentation/providers/feature_flags_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Widget builder that conditionally renders content based on feature flags
///
/// Usage:
/// ```dart
/// FeatureFlagBuilder(
///   flag: FeatureFlags.newFeature,
///   enabledBuilder: (context) => NewFeatureWidget(),
///   disabledBuilder: (context) => OldFeatureWidget(),
/// )
/// ```
class FeatureFlagBuilder extends ConsumerWidget {
  /// Creates a [FeatureFlagBuilder] with the given [flag] and builders
  const FeatureFlagBuilder({
    required this.flag,
    required this.enabledBuilder,
    this.disabledBuilder,
    this.loadingBuilder,
    super.key,
  });

  /// The feature flag to check
  final FeatureFlagKey flag;

  /// Builder for when the flag is enabled
  final Widget Function(BuildContext context) enabledBuilder;

  /// Builder for when the flag is disabled (optional)
  final Widget Function(BuildContext context)? disabledBuilder;

  /// Builder for when the flag is loading (optional)
  final Widget Function(BuildContext context)? loadingBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flagAsync = ref.watch(isFeatureEnabledProvider(flag));

    Widget branch({required bool enabled}) => enabled
        ? enabledBuilder(context)
        : disabledBuilder?.call(context) ?? const SizedBox.shrink();

    return flagAsync.when(
      data: (isEnabled) => branch(enabled: isEnabled),
      loading: () =>
          loadingBuilder?.call(context) ??
          const Center(child: CircularProgressIndicator()),
      // The flag's compile-time default, the last step of the resolution
      // order FeatureFlagsManager follows when its sources fail. Rendering
      // the disabled branch here hid a feature whose default is on.
      error: (error, stack) => branch(enabled: flag.defaultValue),
    );
  }
}

/// Widget that shows content only when a feature flag is enabled
///
/// Usage:
/// ```dart
/// FeatureFlagWidget(
///   flag: FeatureFlags.newFeature,
///   child: NewFeatureWidget(),
/// )
/// ```
class FeatureFlagWidget extends ConsumerWidget {
  /// Creates a [FeatureFlagWidget] with the given [flag] and [child]
  const FeatureFlagWidget({
    required this.flag,
    required this.child,
    this.fallback,
    super.key,
  });

  /// The feature flag to check
  final FeatureFlagKey flag;

  /// Widget to show when flag is enabled
  final Widget child;

  /// Widget to show when flag is disabled (optional)
  final Widget? fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FeatureFlagBuilder(
      flag: flag,
      enabledBuilder: (_) => child,
      disabledBuilder: (_) => fallback ?? const SizedBox.shrink(),
    );
  }
}
