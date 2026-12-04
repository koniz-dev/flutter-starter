import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/localization/localized_formatters.dart';
import 'package:flutter_starter/core/routing/app_routes.dart';
import 'package:flutter_starter/core/routing/navigation_extensions.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/tasks/domain/entities/task.dart';
import 'package:flutter_starter/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:flutter_starter/features/tasks/presentation/task_failure_messages.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Tasks list screen
class TasksListScreen extends ConsumerWidget {
  /// Creates a [TasksListScreen] widget
  const TasksListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksState = ref.watch(tasksNotifierProvider);
    final tasksNotifier = ref.read(tasksNotifierProvider.notifier);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        // Opened from Home the list has a back button. Reached by a deep link
        // or a sign-in redirect it is the only page, and without this the
        // user had no way to Home, or to Sign out from there.
        leading: Navigator.canPop(context)
            ? null
            : IconButton(
                icon: const Icon(Icons.home_outlined),
                tooltip: l10n.backToHome,
                onPressed: context.goToHome,
              ),
        title: Text(l10n.tasks),
        actions: [
          if (tasksState.isLoading)
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                // Unset, the spinner paints in colorScheme.primary, which is
                // the light app bar's own background. The app bar's action
                // icon colour is the one built to read against it.
                child: Builder(
                  builder: (context) => CircularProgressIndicator(
                    strokeWidth: 2,
                    color: IconTheme.of(context).color,
                  ),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: tasksState.isLoading ? null : tasksNotifier.refresh,
            tooltip: l10n.refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: tasksNotifier.refresh,
        child: _buildBody(context, tasksState, tasksNotifier, l10n),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddTaskDialog(context, ref, l10n),
        tooltip: l10n.addTask,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    TasksState state,
    TasksNotifier notifier,
    AppLocalizations l10n,
  ) {
    // Only take over the whole screen when there is nothing else to show. A
    // mutation that failed while tasks are loaded reports the error inline
    // instead of wiping the list.
    if (state.error != null && state.tasks.isEmpty) {
      return _alwaysScrollable(
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              // A live region, so a screen reader announces the failure.
              Semantics(
                liveRegion: true,
                child: Text(
                  state.failure?.taskMessage(l10n) ?? state.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => notifier.refresh(),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    if (state.tasks.isEmpty && !state.isLoading) {
      return _alwaysScrollable(
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.task_alt,
                size: 64,
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(l10n.noTasks, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                l10n.addYourFirstTask,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    final completedTasks = state.tasks.where((t) => t.isCompleted).toList();
    final incompleteTasks = state.tasks.where((t) => !t.isCompleted).toList();

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        if (state.error != null) _buildErrorBanner(context, state),
        if (incompleteTasks.isNotEmpty) ...[
          _buildSectionHeader(l10n.incompleteTasks, context),
          ...incompleteTasks.map(
            (task) => _buildTaskTile(context, task, state, notifier, l10n),
          ),
        ],
        if (completedTasks.isNotEmpty) ...[
          _buildSectionHeader(l10n.completedTasks, context),
          ...completedTasks.map(
            (task) => _buildTaskTile(context, task, state, notifier, l10n),
          ),
        ],
      ],
    );
  }

  /// Wraps a non-scrollable body so [RefreshIndicator] still responds to a
  /// pull gesture - otherwise pull-to-refresh is inert in exactly the empty
  /// and error states where it is most wanted.
  Widget _alwaysScrollable(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: child,
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, TasksState state) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              // A live region, so a screen reader announces the failure.
              child: Semantics(
                liveRegion: true,
                child: Text(
                  state.failure?.taskMessage(l10n) ?? state.error!,
                  style: TextStyle(color: colorScheme.onErrorContainer),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      // A heading, so a screen reader can jump between the two sections.
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildTaskTile(
    BuildContext context,
    Task task,
    TasksState state,
    TasksNotifier notifier,
    AppLocalizations l10n,
  ) {
    // A mutation for this task is already in flight: the row goes inert so a
    // second tap cannot be computed against the pre-mutation value, and so a
    // tap aimed at the disabled checkbox does not fall through to the tile.
    final isPending = state.pendingTaskIds.contains(task.id);
    final colors = Theme.of(context).colorScheme;
    // onSurfaceVariant (the theme's secondary text), not Colors.grey: grey is
    // 2.68:1 on white, below WCAG AA; the contrast suite holds the token to
    // 4.5:1.
    final completedStyle = TextStyle(
      decoration: TextDecoration.lineThrough,
      color: colors.onSurfaceVariant,
    );
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: Checkbox(
          // Without a label a screen reader announces a bare "checkbox",
          // with nothing to say which task it completes.
          semanticLabel: task.title,
          value: task.isCompleted,
          onChanged: isPending
              ? null
              : (value) => notifier.toggleTaskCompletion(task.id),
        ),
        title: Text(
          task.title,
          style: task.isCompleted ? completedStyle : null,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (task.description != null && task.description!.isNotEmpty)
              Text(
                task.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: task.isCompleted ? completedStyle : null,
              ),
            // Models already convert timestamps to local time; display that
            // wall clock using the screen's locale.
            Text(
              LocalizedFormatters.formatDate(
                task.createdAt,
                locale: Localizations.localeOf(context),
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          // The default "Show menu" names no task.
          tooltip: l10n.taskActions(task.title),
          onSelected: (value) {
            if (value == 'edit') {
              context.pushRoute(
                '${AppRoutes.tasks}/${Uri.encodeComponent(task.id)}',
              );
            } else if (value == 'delete') {
              unawaited(_showDeleteConfirmation(context, task, notifier, l10n));
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'edit',
              enabled: !isPending,
              child: Row(
                children: [
                  const Icon(Icons.edit, size: 20),
                  const SizedBox(width: 8),
                  Text(l10n.edit),
                ],
              ),
            ),
            // Disabled while a mutation for this task is pending:
            // TasksNotifier.deleteTask ignores a delete for a pending id, so
            // an enabled item dropped the request without a word.
            PopupMenuItem(
              value: 'delete',
              enabled: !isPending,
              child: Row(
                children: [
                  // colorScheme.error, not Colors.red (3.68:1 on white).
                  Icon(Icons.delete, size: 20, color: colors.error),
                  const SizedBox(width: 8),
                  Text(l10n.delete, style: TextStyle(color: colors.error)),
                ],
              ),
            ),
          ],
        ),
        onTap: isPending
            ? null
            : () => context.pushRoute(
                '${AppRoutes.tasks}/${Uri.encodeComponent(task.id)}',
              ),
      ),
    );
  }

  Future<void> _showAddTaskDialog(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _AddTaskDialogContent(ref: ref, l10n: l10n),
    );
  }

  Future<void> _showDeleteConfirmation(
    BuildContext context,
    Task task,
    TasksNotifier notifier,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // Scrolls as a whole: the actions stay reachable at large text.
        scrollable: true,
        title: Text(l10n.deleteTask),
        content: Text(l10n.deleteTaskConfirmation(task.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              // The button theme's white foreground is 2.78:1 on the dark
              // theme's error; onError on error is a checked pair.
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed ?? false) {
      await notifier.deleteTask(task.id);
    }
  }
}

/// Dialog content widget that manages TextEditingController lifecycle
class _AddTaskDialogContent extends StatefulWidget {
  const _AddTaskDialogContent({required this.ref, required this.l10n});

  final WidgetRef ref;
  final AppLocalizations l10n;

  @override
  State<_AddTaskDialogContent> createState() => _AddTaskDialogContentState();
}

class _AddTaskDialogContentState extends State<_AddTaskDialogContent> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  Failure? _error;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  /// Creates the task, then closes the dialog only if that succeeded.
  ///
  /// Closing first threw away what the user typed whenever the create
  /// failed: the error showed behind a dialog that was already gone.
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.ref
        .read(tasksNotifierProvider.notifier)
        .createTask(
          title: title,
          description: description.isEmpty ? null : description,
        );
    if (!mounted) return;
    result.when(
      success: (_) => Navigator.of(context).pop(),
      failureCallback: (failure) => setState(() {
        _saving = false;
        _error = failure;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Scrolls as a whole - title, fields and actions - so the Add button
      // stays reachable with the keyboard up at a large text size.
      scrollable: true,
      title: Text(widget.l10n.addTask),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              // A live region, so a screen reader announces the failure:
              // focus stays on the Add button.
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!.taskMessage(widget.l10n),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: widget.l10n.taskTitle,
                border: const OutlineInputBorder(),
              ),
              // Trimmed, because the title is saved trimmed: a
              // whitespace-only title must not pass and save as "".
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return widget.l10n.taskTitleRequired;
                }
                return null;
              },
              autofocus: true,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: widget.l10n.taskDescription,
                border: const OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.l10n.cancel),
        ),
        ElevatedButton(
          // Disabled while the create is in flight, so a second tap cannot
          // create the task twice.
          onPressed: _saving ? null : _submit,
          child: Text(widget.l10n.add),
        ),
      ],
    );
  }
}
