import 'package:flutter_starter/core/localization/localization_extensions.dart';
import 'package:flutter_starter/shared/accessibility/accessibility_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Reusable error widget
///
/// Includes accessibility features such as proper semantic labels
/// and screen reader support.
class AppErrorWidget extends StatelessWidget {
  /// Creates an [AppErrorWidget] with the given [message] and optional
  /// [onRetry] callback
  const AppErrorWidget({required this.message, super.key, this.onRetry});

  /// Error message to display
  final String message;

  /// Optional callback function called when retry button is pressed
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    // No outer `Semantics` wrapper: the message and the retry button each
    // carry their own node, and wrapping them in a second labelled node made
    // a screen reader announce the error twice.
    final content = Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Decorative: the message right below it says the same thing.
            ExcludeSemantics(
              child: Icon(
                Icons.error_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(height: 16),
            AccessibleText(
              message,
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
              semanticLabel: '${l10n.error}: $message',
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              AccessibleButton(
                label: l10n.retry,
                onPressed: onRetry,
                icon: Icons.refresh,
                semanticHint: l10n.retryHint,
              ),
            ],
          ],
        ),
      ),
    );

    // Scrolls when the content is taller than the space it gets - a phone in
    // landscape at a large text size - so the retry button can always be
    // reached instead of overflowing off-screen. It stays centred when it
    // fits. In a parent with unbounded height (inside another scroll view)
    // there is nothing to overflow, and a nested scroll view would throw.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) return content;
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: content,
          ),
        );
      },
    );
  }
}
