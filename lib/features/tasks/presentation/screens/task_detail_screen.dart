import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/localization/localized_formatters.dart';
import 'package:flutter_starter/core/routing/navigation_extensions.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/tasks/domain/entities/task.dart';
import 'package:flutter_starter/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:flutter_starter/features/tasks/presentation/task_failure_messages.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Task detail/edit screen
class TaskDetailScreen extends ConsumerStatefulWidget {
  /// Creates a [TaskDetailScreen] widget
  const TaskDetailScreen({super.key, this.taskId});

  /// Optional task ID for editing existing task
  final String? taskId;

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final GlobalKey<FormState> _formKey;
  Task? _task;
  bool _isLoading = true;

  /// Why the task could not be shown, rendered in the user's language.
  Failure? _error;

  /// Why the last save failed, shown above the form until the next attempt.
  Failure? _saveError;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _formKey = GlobalKey<FormState>();
    if (widget.taskId != null) {
      unawaited(_loadTask());
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadTask() async {
    if (widget.taskId == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    // Through the notifier, not straight to the use-case provider in
    // `core/di`: the list screen already reaches its data only through
    // `TasksNotifier`, and this screen no longer disagrees with it.
    final result = await ref
        .read(tasksNotifierProvider.notifier)
        .taskById(widget.taskId!);

    // The screen can be popped while the load is in flight; both controllers
    // are disposed by then, so neither setState nor a controller write is
    // safe past this point.
    if (!mounted) return;

    result.when(
      success: (task) {
        setState(() {
          _task = task;
          _isLoading = false;
          if (task != null) {
            _titleController.text = task.title;
            _descriptionController.text = task.description ?? '';
          } else {
            _error = const NotFoundFailure('Task not found');
          }
        });
      },
      failureCallback: (failure) {
        setState(() {
          _isLoading = false;
          _error = failure;
        });
      },
    );
  }

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) return;

    final tasksNotifier = ref.read(tasksNotifierProvider.notifier);
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    setState(() => _saveError = null);

    final Result<Task> result;
    if (_task != null) {
      // Update existing task. No `updatedAt` here: `UpdateTaskUseCase` restamps
      // it through `Task.touch`, exactly as the create path below delegates its
      // timestamps to `CreateTaskUseCase`.
      final updatedTask = _task!.copyWith(
        title: title,
        description: description.isEmpty ? null : description,
      );
      result = await tasksNotifier.updateTask(updatedTask);
    } else {
      // Create new task
      result = await tasksNotifier.createTask(
        title: title,
        description: description.isEmpty ? null : description,
      );
    }

    if (!mounted) return;

    // A failed save keeps the editor open with the user's text intact and
    // says why here, rather than popping to a list that shows the error
    // behind the closed screen.
    final failure = result.failureOrNull;
    if (failure != null) {
      setState(() => _saveError = failure);
      return;
    }

    if (context.canPopRoute()) {
      context.popRoute<void>();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tasksState = ref.watch(tasksNotifierProvider);

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.taskId != null ? l10n.editTask : l10n.addTask),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.error)),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                _error!.taskMessage(l10n),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              // Retrying a lookup for a task that does not exist cannot help,
              // so not-found offers a way out instead.
              // A deep link has nothing to
              // pop back to, so it goes to the tasks list.
              if (_error is NotFoundFailure)
                ElevatedButton.icon(
                  onPressed: () {
                    if (context.canPopRoute()) {
                      context.popRoute<void>();
                    } else {
                      context.goToTasks();
                    }
                  },
                  icon: const Icon(Icons.arrow_back),
                  label: Text(
                    MaterialLocalizations.of(context).backButtonTooltip,
                  ),
                )
              else
                ElevatedButton(
                  onPressed: () {
                    if (widget.taskId != null) {
                      unawaited(_loadTask());
                    } else if (context.canPopRoute()) {
                      context.popRoute<void>();
                    }
                  },
                  child: Text(l10n.retry),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.taskId != null ? l10n.editTask : l10n.addTask),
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
            icon: const Icon(Icons.save),
            onPressed: tasksState.isLoading ? null : _saveTask,
            tooltip: l10n.save,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_saveError != null) ...[
              // A live region, so a screen reader announces the failure:
              // focus stays on the save button.
              Semantics(
                liveRegion: true,
                child: Text(
                  _saveError!.taskMessage(l10n),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: l10n.taskTitle,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.title),
              ),
              // Trimmed, because the title is saved trimmed: a
              // whitespace-only title must not pass and save as "".
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return l10n.taskTitleRequired;
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: l10n.taskDescription,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.description),
                alignLabelWithHint: true,
              ),
              maxLines: 8,
              textInputAction: TextInputAction.newline,
            ),
            if (_task != null) ...[
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.taskDetails,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      _buildDetailRow(
                        context,
                        l10n.taskStatus,
                        _task!.isCompleted ? l10n.completed : l10n.incomplete,
                        Icons.check_circle,
                      ),
                      const SizedBox(height: 8),
                      _buildDetailRow(
                        context,
                        l10n.createdAt,
                        LocalizedFormatters.formatDateTime(
                          _task!.createdAt,
                          locale: Localizations.localeOf(context),
                        ),
                        Icons.calendar_today,
                      ),
                      const SizedBox(height: 8),
                      _buildDetailRow(
                        context,
                        l10n.updatedAt,
                        LocalizedFormatters.formatDateTime(
                          _task!.updatedAt,
                          locale: Localizations.localeOf(context),
                        ),
                        Icons.update,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    // The label and value wrap as a unit: at a large text size the value
    // moves under the label with the full width, instead of the fixed-width
    // label overflowing the row and squeezing the value to nothing.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            children: [
              Text(
                '$label: ',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(value, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
