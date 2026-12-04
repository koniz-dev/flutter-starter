import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/localization/failure_localizations.dart';
import 'package:flutter_starter/core/localization/localization_extensions.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/feature_flags/domain/entities/feature_flag.dart';
import 'package:flutter_starter/features/feature_flags/domain/feature_flags_manager.dart';
import 'package:flutter_starter/features/feature_flags/presentation/providers/feature_flags_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Debug screen for managing feature flags
///
/// Allows developers to view and toggle feature flags during development.
class FeatureFlagsDebugScreen extends ConsumerStatefulWidget {
  /// Creates a [FeatureFlagsDebugScreen]
  const FeatureFlagsDebugScreen({super.key});

  @override
  ConsumerState<FeatureFlagsDebugScreen> createState() =>
      _FeatureFlagsDebugScreenState();
}

class _FeatureFlagsDebugScreenState
    extends ConsumerState<FeatureFlagsDebugScreen> {
  /// Re-reads every flag provider after a value may have changed.
  ///
  /// Invalidating only [allFeatureFlagsProvider] refreshed this screen and
  /// left every widget listening to [isFeatureEnabledProvider] or
  /// [featureFlagProvider] on the old value.
  void _flagsChanged() {
    ref
      ..invalidate(allFeatureFlagsProvider)
      ..invalidate(isFeatureEnabledProvider)
      ..invalidate(featureFlagProvider);
  }

  @override
  Widget build(BuildContext context) {
    final allFlagsAsync = ref.watch(allFeatureFlagsProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.featureFlagsDebug),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await ref.read(featureFlagsInitializationProvider.future);
              if (!mounted) return;
              await ref.read(featureFlagsManagerProvider).refresh();
              if (!mounted) return;
              _flagsChanged();
            },
            tooltip: l10n.featureFlagsRefreshTooltip,
          ),
          IconButton(
            icon: const Icon(Icons.clear_all),
            onPressed: () async {
              if (!mounted) return;
              final navigatorContext = context;
              final messenger = ScaffoldMessenger.of(context);
              final confirmed = await showDialog<bool>(
                context: navigatorContext,
                builder: (context) => AlertDialog(
                  // Scrolls, so the actions stay reachable at large text.
                  scrollable: true,
                  title: Text(l10n.featureFlagsClearAllTitle),
                  content: Text(l10n.featureFlagsClearAllMessage),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l10n.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(l10n.featureFlagsClear),
                    ),
                  ],
                ),
              );

              if (confirmed ?? false) {
                final result = await ref
                    .read(featureFlagsManagerProvider)
                    .clearAllLocalOverrides();
                // The screen can be popped while the await above is in
                // flight; `ref` is unusable past disposal, so guard first.
                if (!mounted) return;
                _flagsChanged();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      _outcome(result, l10n.featureFlagsAllOverridesCleared),
                    ),
                  ),
                );
              }
            },
            tooltip: l10n.featureFlagsClearAllTooltip,
          ),
        ],
      ),
      body: allFlagsAsync.when(
        data: _buildFlagsList,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Failure.message is English log text; the screen shows the
              // translated message, as every other screen does.
              Text(
                l10n.featureFlagsErrorMessage(
                  error is Failure
                      ? error.localizedMessage(l10n)
                      : l10n.failureUnknown,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  ref.invalidate(allFeatureFlagsProvider);
                },
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlagsList(Map<String, FeatureFlag?> flags) {
    final l10n = context.l10n;
    if (flags.isEmpty) {
      return Center(child: Text(l10n.featureFlagsEmpty));
    }

    // Group flags by category
    final categorizedFlags = <String, List<FeatureFlag>>{};
    final uncategorizedFlags = <FeatureFlag>[];

    for (final flag in flags.values) {
      if (flag == null) continue;

      // Try to find category from FeatureFlags definitions
      final flagKey =
          FeatureFlags.all.where((key) => key.value == flag.key).firstOrNull ??
          FeatureFlagKey(
            value: flag.key,
            defaultValue: false,
            description: flag.description ?? l10n.featureFlagsNoDescription,
          );

      if (flagKey.category != null && flagKey.category!.isNotEmpty) {
        categorizedFlags.putIfAbsent(flagKey.category!, () => []).add(flag);
      } else {
        uncategorizedFlags.add(flag);
      }
    }

    return ListView(
      children: [
        // Show categorized flags
        ...categorizedFlags.entries.map(
          (entry) => _buildCategorySection(entry.key, entry.value),
        ),
        // Show uncategorized flags
        if (uncategorizedFlags.isNotEmpty)
          _buildCategorySection(
            l10n.featureFlagsCategoryOther,
            uncategorizedFlags,
          ),
      ],
    );
  }

  Widget _buildCategorySection(String category, List<FeatureFlag> flags) {
    return ExpansionTile(
      title: Text(
        category,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      children: flags.map(_buildFlagTile).toList(),
    );
  }

  Widget _buildFlagTile(FeatureFlag flag) {
    final l10n = context.l10n;
    final flagKey =
        FeatureFlags.all.where((key) => key.value == flag.key).firstOrNull ??
        FeatureFlagKey(
          value: flag.key,
          defaultValue: false,
          description: flag.description ?? l10n.featureFlagsNoDescription,
        );

    return ListTile(
      title: Text(flag.key),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (flagKey.description.isNotEmpty)
            Text(
              flagKey.description,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 4),
          // Wraps: a Row overflowed a 360dp phone at a large text size.
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildSourceChip(flag.source),
              if (flag.lastUpdated != null)
                Text(
                  l10n.featureFlagsUpdatedAt(
                    _formatTime(context, flag.lastUpdated!),
                  ),
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
      // The switch is the tile's only control, and without a label a
      // screen reader announced it as an unnamed toggle.
      trailing: Semantics(
        label: flag.key,
        child: Switch(
          value: flag.value,
          onChanged: (value) async {
            final result = await ref
                .read(featureFlagsManagerProvider)
                .setLocalOverride(flagKey, value: value);
            // The screen can be popped while the await above is in flight;
            // `ref` is unusable past disposal, so guard first.
            if (!mounted) return;
            _flagsChanged();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _outcome(
                    result,
                    value
                        ? l10n.featureFlagsFlagEnabled(flag.key)
                        : l10n.featureFlagsFlagDisabled(flag.key),
                  ),
                ),
                duration: const Duration(seconds: 1),
              ),
            );
          },
        ),
      ),
      onLongPress: () async {
        // Long press to clear override
        final result = await ref
            .read(featureFlagsManagerProvider)
            .clearLocalOverride(flagKey);
        // The screen can be popped while the await above is in flight;
        // `ref` is unusable past disposal, so guard first.
        if (!mounted) return;
        _flagsChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _outcome(result, l10n.featureFlagsOverrideCleared(flag.key)),
            ),
          ),
        );
      },
    );
  }

  /// [success] when [result] succeeded, else the failure's translated
  /// message: a failed write used to show the success text.
  String _outcome(Result<void> result, String success) => result.when(
    success: (_) => success,
    failureCallback: (failure) => context.l10n.featureFlagsErrorMessage(
      failure.localizedMessage(context.l10n),
    ),
  );

  Widget _buildSourceChip(FeatureFlagSource source) {
    final color = switch (source) {
      FeatureFlagSource.localOverride => Colors.orange,
      FeatureFlagSource.remoteConfig => Colors.blue,
      FeatureFlagSource.environment => Colors.green,
      FeatureFlagSource.buildMode => Colors.purple,
      FeatureFlagSource.compileTime => Colors.grey,
    };

    // The swatch tints an opaque background and the label keeps the
    // theme's text colour: the swatch itself as the label, on a tint of
    // itself, measured under 3:1 in both themes.
    final scheme = Theme.of(context).colorScheme;
    return Chip(
      label: Text(
        source.name.toUpperCase(),
        style: const TextStyle(fontSize: 10),
      ),
      backgroundColor: Color.alphaBlend(
        color.withValues(alpha: 0.2),
        scheme.surface,
      ),
      labelStyle: TextStyle(color: scheme.onSurface),
      side: BorderSide(color: color),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  /// The time of [date] in the user's locale: 12- or 24-hour as their
  /// locale and device prefer, rather than a fixed `HH:mm`.
  String _formatTime(BuildContext context, DateTime date) =>
      TimeOfDay.fromDateTime(date).format(context);
}
