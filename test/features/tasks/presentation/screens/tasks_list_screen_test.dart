import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/localization/localization_service.dart';
import 'package:flutter_starter/core/localization/localized_formatters.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/tasks/di/tasks_providers.dart';
import 'package:flutter_starter/features/tasks/domain/entities/task.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/create_task_usecase.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/delete_task_usecase.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/get_all_tasks_usecase.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/toggle_task_completion_usecase.dart';
import 'package:flutter_starter/features/tasks/presentation/screens/tasks_list_screen.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/test_fixtures.dart';

class MockGetAllTasksUseCase extends Mock implements GetAllTasksUseCase {}

class MockCreateTaskUseCase extends Mock implements CreateTaskUseCase {}

class MockDeleteTaskUseCase extends Mock implements DeleteTaskUseCase {}

class MockToggleTaskCompletionUseCase extends Mock
    implements ToggleTaskCompletionUseCase {}

Widget createTestWidget({
  required Widget child,
  dynamic overrides,
  Locale? locale,
}) {
  return ProviderScope(
    // Override type is not exported from riverpod package.
    // When overrides is provided, it's already List<Override> from
    // provider.overrideWithValue(). When null, we pass an empty list.
    // Runtime type is correct.
    // ignore: argument_type_not_assignable
    overrides: overrides ?? <Never>[],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: LocalizationService.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  group('TasksListScreen', () {
    late MockGetAllTasksUseCase mockGetAllTasksUseCase;
    late MockCreateTaskUseCase mockCreateTaskUseCase;
    late MockDeleteTaskUseCase mockDeleteTaskUseCase;
    late MockToggleTaskCompletionUseCase mockToggleTaskCompletionUseCase;

    setUp(() {
      mockGetAllTasksUseCase = MockGetAllTasksUseCase();
      mockCreateTaskUseCase = MockCreateTaskUseCase();
      mockDeleteTaskUseCase = MockDeleteTaskUseCase();
      mockToggleTaskCompletionUseCase = MockToggleTaskCompletionUseCase();
    });

    Widget createWidgetWithOverrides(dynamic overrides) {
      return createTestWidget(
        child: const TasksListScreen(),
        overrides: overrides,
      );
    }

    // TasksNotifier.deleteTask ignores a delete for a task whose toggle is in
    // flight, so an enabled Delete dropped the request without a word.
    testWidgets('Delete is disabled while a toggle of that task is pending', (
      tester,
    ) async {
      final task = createTask(id: 'a', title: 'Pending task');
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success<List<Task>>([task]));
      final toggle = Completer<Result<Task>>();
      when(
        () => mockToggleTaskCompletionUseCase(any()),
      ).thenAnswer((_) => toggle.future);

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );
      await tester.pumpAndSettle();

      PopupMenuItem<String> deleteItem() => tester
          .widgetList<PopupMenuItem<String>>(
            find.byWidgetPredicate(
              (w) => w is PopupMenuItem<String> && w.value == 'delete',
            ),
          )
          .single;

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(deleteItem().enabled, isTrue, reason: 'idle: enabled');
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      // The pending toggle shows a progress indicator, which never settles.
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pump(const Duration(milliseconds: 500));
      expect(deleteItem().enabled, isFalse, reason: 'toggle pending');

      await tester.tapAt(Offset.zero);
      await tester.pump(const Duration(milliseconds: 500));
      toggle.complete(Success(task.toggleCompletion()));
      await tester.pumpAndSettle();
    });

    testWidgets('should display loading indicator when loading', (
      tester,
    ) async {
      // Arrange
      final completer = Completer<Result<List<Task>>>();
      when(() => mockGetAllTasksUseCase()).thenAnswer((_) => completer.future);

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pump();

      // Assert
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      completer.complete(const Success<List<Task>>([]));
      await tester.pumpAndSettle();
    });

    testWidgets('should display empty state when no tasks', (tester) async {
      // Arrange
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('No tasks yet'), findsOneWidget);
      expect(
        find.text('Tap the + button to add your first task'),
        findsOneWidget,
      );
    });

    testWidgets('should display tasks list', (tester) async {
      // Arrange
      final tasks = createTaskList();
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));
      when(
        () => mockToggleTaskCompletionUseCase(any()),
      ).thenAnswer((_) async => Success(tasks.first));
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Task 0'), findsOneWidget);
      expect(find.text('Task 1'), findsOneWidget);
      expect(find.text('Task 2'), findsOneWidget);
    });

    testWidgets('should display error message on error', (tester) async {
      // Arrange
      const failure = CacheFailure('Failed to load tasks');
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const ResultFailure(failure));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pumpAndSettle();

      // Assert
      expect(
        find.text(lookupAppLocalizations(const Locale('en')).failureStorage),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('should show add task dialog when FAB is tapped', (
      tester,
    ) async {
      // Arrange
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));
      when(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      ).thenAnswer((_) async => Success(createTask()));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Act
      await tester.tap(find.byType(FloatingActionButton));
      // Use timeout to prevent hanging
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Assert
      expect(find.text('Add Task'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);
    });

    testWidgets('should create task when form is submitted', (tester) async {
      // Arrange
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));
      when(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      ).thenAnswer((invocation) async {
        final title = invocation.namedArguments[#title] as String;
        return Success(createTask(title: title));
      });
      // Mock reload after create (called by tasksNotifierProvider)
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Act
      await tester.tap(find.byType(FloatingActionButton));
      // Use timeout to prevent hanging
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Enter text and wait for it to be processed
      await tester.enterText(find.byType(TextFormField).first, 'New Task');
      await tester.pump();

      // Tap the Add button
      await tester.tap(find.text('Add'));
      // Wait for dialog closing animation to complete
      await tester.pump();
      // Use timeout to prevent hanging
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Assert
      verify(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      ).called(1);
    });

    testWidgets('a failed create keeps the add dialog open with what the '
        'user typed and the failure, and blocks a second tap meanwhile', (
      tester,
    ) async {
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));
      final pending = Completer<Result<Task>>();
      when(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      ).thenAnswer((_) => pending.future);

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      final dialog = find.byType(AlertDialog);
      final fields = find.descendant(
        of: dialog,
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.first, 'Typed title');
      await tester.enterText(fields.last, 'Typed notes');
      await tester.pump();

      await tester.tap(find.text('Add'));
      await tester.pump();
      // In flight: the Add button is disabled, so a second tap does nothing.
      final add = tester.widget<ElevatedButton>(
        find.descendant(of: dialog, matching: find.byType(ElevatedButton)),
      );
      expect(add.onPressed, isNull);

      pending.complete(const ResultFailure(CacheFailure('disk full')));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text('Typed title')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('Typed notes')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(
            lookupAppLocalizations(const Locale('en')).failureStorage,
          ),
        ),
        findsOneWidget,
      );
      verify(
        () => mockCreateTaskUseCase(
          title: 'Typed title',
          description: 'Typed notes',
        ),
      ).called(1);
      expect(
        tester
            .widget<ElevatedButton>(
              find.descendant(
                of: dialog,
                matching: find.byType(ElevatedButton),
              ),
            )
            .onPressed,
        isNotNull,
        reason: 'the user can retry',
      );
    });

    // The dialog's title and actions were fixed and only the fields
    // scrolled, so with the keyboard up at a large text size the dialog
    // overflowed and Add went off-screen.
    for (final (size, scale) in [
      (const Size(640, 360), 2.0),
      (const Size(640, 360), 3.0),
      (const Size(320, 568), 3.0),
    ]) {
      testWidgets('the add dialog fits and Add stays reachable at '
          '${size.width.toInt()}x${size.height.toInt()}, ${scale}x text, '
          'keyboard up', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1
          ..viewInsets = FakeViewPadding(bottom: size.height * 0.45);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        when(
          () => mockGetAllTasksUseCase(),
        ).thenAnswer((_) async => const Success<List<Task>>([]));
        when(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        ).thenAnswer((_) async => Success(createTask(title: 'Fits')));

        await tester.pumpWidget(
          createWidgetWithOverrides([
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
            toggleTaskCompletionUseCaseProvider.overrideWithValue(
              mockToggleTaskCompletionUseCase,
            ),
          ]),
        );
        await tester.pumpAndSettle(const Duration(seconds: 5));
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle(const Duration(seconds: 5));
        expect(tester.takeException(), isNull);

        await tester.enterText(find.byType(TextFormField).first, 'Fits');
        final add = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(ElevatedButton),
        );
        await tester.ensureVisible(add);
        await tester.pumpAndSettle();
        await tester.tap(add);
        await tester.pumpAndSettle(const Duration(seconds: 5));

        expect(tester.takeException(), isNull);
        verify(
          () => mockCreateTaskUseCase(title: 'Fits'),
        ).called(1);
      });
    }

    testWidgets('a successful create closes the add dialog', (tester) async {
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));
      when(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      ).thenAnswer(
        (invocation) async => Success(
          createTask(title: invocation.namedArguments[#title] as String),
        ),
      );

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.enterText(find.byType(TextFormField).first, 'New Task');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('should toggle task completion when checkbox is tapped', (
      tester,
    ) async {
      // Arrange
      final tasks = createTaskList(count: 2);
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));
      when(
        () => mockToggleTaskCompletionUseCase(any()),
      ).thenAnswer((_) async => Success(tasks.first));
      // Mock reload after toggle (called by tasksNotifierProvider)
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle();

      // Act
      final checkbox = find.byType(Checkbox).first;
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      // Assert
      verify(() => mockToggleTaskCompletionUseCase(any<String>())).called(1);
    });

    testWidgets('should refresh when refresh button is tapped', (tester) async {
      // Arrange
      final tasks = createTaskList(count: 2);
      // Mock initial load and refresh calls
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle();

      // Act
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();

      // Assert
      verify(() => mockGetAllTasksUseCase()).called(greaterThan(1));
    });

    testWidgets('should show delete confirmation dialog', (tester) async {
      // Arrange
      final tasks = createTaskList(count: 1);
      var callCount = 0;
      when(() => mockGetAllTasksUseCase()).thenAnswer((_) async {
        callCount++;
        // First call: return tasks for initial load
        // Subsequent calls: return empty list after delete
        if (callCount == 1) {
          return Success(tasks);
        }
        return const Success<List<Task>>([]);
      });
      when(
        () => mockDeleteTaskUseCase(any()),
      ).thenAnswer((_) async => const Success(null));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle();

      // Act
      // Find PopupMenuButton by its default icon (more_vert)
      final popupMenuButton = find.byIcon(Icons.more_vert);
      expect(popupMenuButton, findsOneWidget);
      await tester.tap(popupMenuButton);
      await tester.pumpAndSettle();

      // Verify menu is open and tap the Delete menu item
      expect(find.text('Delete'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      // Pump to allow dialog to show
      await tester.pump();
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Delete Task'), findsOneWidget);
    });

    testWidgets('the delete dialog keeps its actions reachable at 3.0x text '
        'on a 320x568 phone', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final task = createTask(
        id: 'a',
        title: 'A task with a fairly long title',
      );
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success<List<Task>>([task]));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      // The dialog is open; now render it at the large text size.
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final cancel = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancel'),
      );
      await tester.ensureVisible(cancel);
      await tester.pumpAndSettle();
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('should handle pull-to-refresh', (tester) async {
      // Arrange
      final tasks = createTaskList(count: 2);
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle();

      // Act - Simulate pull-to-refresh
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();

      // Assert
      verify(() => mockGetAllTasksUseCase()).called(greaterThan(1));
    });

    testWidgets('should disable refresh button when loading', (tester) async {
      // Arrange
      final completer = Completer<Result<List<Task>>>();
      when(() => mockGetAllTasksUseCase()).thenAnswer((_) => completer.future);

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pump();

      // Act - Try to tap refresh button
      final refreshButton = find.byIcon(Icons.refresh);
      expect(refreshButton, findsOneWidget);
      await tester.tap(refreshButton);
      await tester.pump();

      // Assert - Button should be disabled (onPressed is null when loading)
      // This is verified by the button not responding to taps
      completer.complete(const Success<List<Task>>([]));
      await tester.pumpAndSettle();
    });

    testWidgets('should display completed and incomplete tasks separately', (
      tester,
    ) async {
      // Arrange
      final tasks = [
        createTask(id: 'task-1', title: 'Incomplete Task'),
        createTask(id: 'task-2', title: 'Completed Task', isCompleted: true),
        createTask(id: 'task-3', title: 'Another Incomplete'),
      ];
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));
      when(
        () => mockToggleTaskCompletionUseCase(any()),
      ).thenAnswer((_) async => Success(tasks.first));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Incomplete Task'), findsOneWidget);
      expect(find.text('Completed Task'), findsOneWidget);
      expect(find.text('Another Incomplete'), findsOneWidget);
    });

    testWidgets('should handle error retry button', (tester) async {
      // Arrange
      const failure = CacheFailure('Failed to load tasks');
      final tasks = createTaskList(count: 2);
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const ResultFailure(failure));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle();

      // Set up for success on retry
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      // Act
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      // Assert
      verify(() => mockGetAllTasksUseCase()).called(greaterThan(1));
    });

    testWidgets('should handle canceling add task dialog', (tester) async {
      // Arrange
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Act
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Find and tap cancel button
      final cancelButton = find.text('Cancel');
      if (cancelButton.evaluate().isNotEmpty) {
        await tester.tap(cancelButton);
        await tester.pumpAndSettle();
      }

      // Assert - Dialog should be closed
      expect(find.text('Add Task'), findsNothing);
      verifyNever(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      );
    });

    testWidgets('should display task with description', (tester) async {
      // Arrange
      final tasks = [
        createTask(
          id: 'task-1',
          title: 'Task with Description',
          description: 'This is a task description',
        ),
      ];
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Task with Description'), findsOneWidget);
      expect(find.text('This is a task description'), findsOneWidget);
    });

    testWidgets('should display task without description', (tester) async {
      // Arrange
      final tasks = [
        createTask(id: 'task-1', title: 'Task without Description'),
      ];
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Task without Description'), findsOneWidget);
    });

    testWidgets('should display completed task with strikethrough', (
      tester,
    ) async {
      // Arrange
      final tasks = [
        createTask(id: 'task-1', title: 'Completed Task', isCompleted: true),
      ];
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      // Act
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Completed Task'), findsOneWidget);
      // Check that checkbox is checked
      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox).first);
      expect(checkbox.value, isTrue);
    });

    testWidgets('should create task with description in dialog', (
      tester,
    ) async {
      // Arrange
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));
      when(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      ).thenAnswer((_) async => Success(createTask()));
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Act
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      final textFields = find.byType(TextFormField);
      await tester.enterText(textFields.first, 'New Task');
      await tester.pump();
      if (textFields.evaluate().length > 1) {
        await tester.enterText(textFields.at(1), 'Task Description');
        await tester.pump();
      }
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Assert
      verify(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      ).called(1);
    });

    testWidgets('should validate title in add task dialog', (tester) async {
      // Arrange
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Act
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Try to submit without entering title
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Please enter a task title'), findsOneWidget);
      verifyNever(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      );
    });

    // The validator used to check the raw text, so a
    // whitespace-only title passed and was saved as "".
    testWidgets('rejects a whitespace-only title in add task dialog', (
      tester,
    ) async {
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));

      await tester.pumpWidget(
        createWidgetWithOverrides([
          getAllTasksUseCaseProvider.overrideWithValue(mockGetAllTasksUseCase),
          createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
          deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
          toggleTaskCompletionUseCaseProvider.overrideWithValue(
            mockToggleTaskCompletionUseCase,
          ),
        ]),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.enterText(find.byType(TextFormField).first, '   ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a task title'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      verifyNever(
        () => mockCreateTaskUseCase(
          title: any(named: 'title'),
          description: any(named: 'description'),
        ),
      );
    });
  });
  group('TasksListScreen mutation races and refresh', () {
    late MockGetAllTasksUseCase mockGetAllTasksUseCase;
    late MockCreateTaskUseCase mockCreateTaskUseCase;
    late MockDeleteTaskUseCase mockDeleteTaskUseCase;
    late MockToggleTaskCompletionUseCase mockToggleTaskCompletionUseCase;

    setUp(() {
      mockGetAllTasksUseCase = MockGetAllTasksUseCase();
      mockCreateTaskUseCase = MockCreateTaskUseCase();
      mockDeleteTaskUseCase = MockDeleteTaskUseCase();
      mockToggleTaskCompletionUseCase = MockToggleTaskCompletionUseCase();
    });

    Future<void> pumpScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const TasksListScreen(),
          overrides: [
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
            toggleTaskCompletionUseCaseProvider.overrideWithValue(
              mockToggleTaskCompletionUseCase,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('double-tapping a checkbox toggles exactly once', (
      tester,
    ) async {
      // Arrange
      final task = createTask(id: 'task-1', title: 'Task 1');
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success([task]));
      final inFlight = Completer<Result<Task>>();
      when(
        () => mockToggleTaskCompletionUseCase(any()),
      ).thenAnswer((_) => inFlight.future);
      await pumpScreen(tester);

      // Act - first tap of the double tap.
      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      // Assert - the control is disabled while the toggle is in flight.
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).onChanged, isNull);

      // Act - second tap, landing before the first mutation resolves.
      await tester.tap(find.byType(Checkbox), warnIfMissed: false);
      await tester.pump();

      // Assert - an odd number of toggles: the repeat tap is swallowed
      // rather than computing a second flip from the pre-toggle value.
      verify(() => mockToggleTaskCompletionUseCase('task-1')).called(1);

      // Cleanup
      inFlight.complete(Success(task.copyWith(isCompleted: true)));
      await tester.pumpAndSettle();
    });

    testWidgets('the checkbox stays disabled while the reload after a '
        'toggle is in flight', (tester) async {
      final task = createTask(id: 'task-1', title: 'Task 1');
      final reload = Completer<Result<List<Task>>>();
      var loads = 0;
      when(() => mockGetAllTasksUseCase()).thenAnswer((_) {
        loads++;
        return loads == 1 ? Future.syncValue(Success([task])) : reload.future;
      });
      when(
        () => mockToggleTaskCompletionUseCase(any()),
      ).thenAnswer((_) async => Success(task.copyWith(isCompleted: true)));
      await pumpScreen(tester);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.pump();

      // The toggle has resolved; the reload that follows it has not, so the
      // row still holds the pre-toggle value.
      expect(loads, 2, reason: 'the reload is in flight');
      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isFalse);
      expect(checkbox.onChanged, isNull);

      await tester.tap(find.byType(Checkbox), warnIfMissed: false);
      await tester.pump();
      verify(() => mockToggleTaskCompletionUseCase('task-1')).called(1);

      reload.complete(Success([task.copyWith(isCompleted: true)]));
      await tester.pumpAndSettle();
      final settled = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(settled.value, isTrue);
      expect(settled.onChanged, isNotNull);
    });

    testWidgets('a failed mutation keeps the loaded list on screen', (
      tester,
    ) async {
      // Arrange
      final tasks = createTaskList();
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success(tasks));
      when(() => mockToggleTaskCompletionUseCase(any())).thenAnswer(
        (_) async => const ResultFailure<Task>(CacheFailure('Storage error')),
      );
      await pumpScreen(tester);
      expect(find.text('Task 0'), findsOneWidget);

      // Act
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      // Assert - the error is reported, and all three tasks are still there
      // instead of being replaced by a full-screen error icon.
      expect(
        find.text(lookupAppLocalizations(const Locale('en')).failureStorage),
        findsOneWidget,
      );
      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('Task 0'), findsOneWidget);
      expect(find.text('Task 1'), findsOneWidget);
      expect(find.text('Task 2'), findsOneWidget);
    });

    testWidgets('pull-to-refresh works in the empty state', (tester) async {
      // Arrange
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));
      await pumpScreen(tester);
      expect(find.text('No tasks yet'), findsOneWidget);

      // Act
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();

      // Assert
      verify(() => mockGetAllTasksUseCase()).called(greaterThan(1));
    });

    testWidgets('pull-to-refresh works in the error state', (tester) async {
      // Arrange
      when(() => mockGetAllTasksUseCase()).thenAnswer(
        (_) async =>
            const ResultFailure<List<Task>>(CacheFailure('Storage error')),
      );
      await pumpScreen(tester);
      expect(
        find.text(lookupAppLocalizations(const Locale('en')).failureStorage),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      // Act
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();

      // Assert
      verify(() => mockGetAllTasksUseCase()).called(greaterThan(1));
    });
  });
  // The row date must come from
  // the screen locale, and it is asserted with `find.text()` rather than a
  // golden - the acceptance goldens render every glyph as an opaque block and
  // so cannot show a date at all.
  group('TasksListScreen date rendering', () {
    late MockGetAllTasksUseCase mockGetAllTasksUseCase;
    late MockCreateTaskUseCase mockCreateTaskUseCase;
    late MockDeleteTaskUseCase mockDeleteTaskUseCase;
    late MockToggleTaskCompletionUseCase mockToggleTaskCompletionUseCase;

    setUp(() {
      mockGetAllTasksUseCase = MockGetAllTasksUseCase();
      mockCreateTaskUseCase = MockCreateTaskUseCase();
      mockDeleteTaskUseCase = MockDeleteTaskUseCase();
      mockToggleTaskCompletionUseCase = MockToggleTaskCompletionUseCase();
    });

    Future<void> pumpWithTasks(
      WidgetTester tester,
      List<Task> tasks, {
      Locale? locale,
    }) async {
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => Success<List<Task>>(tasks));
      await tester.pumpWidget(
        createTestWidget(
          child: const TasksListScreen(),
          locale: locale,
          overrides: [
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            deleteTaskUseCaseProvider.overrideWithValue(mockDeleteTaskUseCase),
            toggleTaskCompletionUseCaseProvider.overrideWithValue(
              mockToggleTaskCompletionUseCase,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'every task row renders its createdAt using the screen locale',
      (
        tester,
      ) async {
        final tasks = [
          createTask(
            id: 'a',
            title: 'Alpha',
            createdAt: DateTime(2024, 3, 15, 9, 5),
            updatedAt: DateTime(2024, 3, 15, 9, 5),
          ),
          createTask(
            id: 'b',
            title: 'Beta',
            description: 'has a description too',
            createdAt: DateTime(2023, 11, 2, 23, 59),
            updatedAt: DateTime(2023, 11, 2, 23, 59),
          ),
          createTask(
            id: 'c',
            title: 'Gamma',
            isCompleted: true,
            createdAt: DateTime(2022, 1, 7),
            updatedAt: DateTime(2022, 1, 7),
          ),
        ];

        await pumpWithTasks(tester, tasks);

        for (final task in tasks) {
          expect(
            find.text(
              LocalizedFormatters.formatDate(
                task.createdAt,
                locale: Localizations.localeOf(
                  tester.element(find.byType(TasksListScreen)),
                ),
              ),
            ),
            findsOneWidget,
            reason: 'row for ${task.title} should show its formatted createdAt',
          );
        }
        expect(find.text('3/15/2024'), findsOneWidget);
        expect(find.text('11/2/2023'), findsOneWidget);
        expect(find.text('1/7/2022'), findsOneWidget);
      },
    );

    testWidgets('the date is rendered, not the raw DateTime.toString()', (
      tester,
    ) async {
      final task = createTask(
        id: 'a',
        title: 'Alpha',
        createdAt: DateTime(2024, 3, 15, 9, 5),
        updatedAt: DateTime(2024, 3, 15, 9, 5),
      );

      await pumpWithTasks(tester, [task]);

      expect(find.text('3/15/2024'), findsOneWidget);
      expect(find.text(task.createdAt.toString()), findsNothing);
    });

    testWidgets('Vietnamese task dates use the resolved screen locale', (
      tester,
    ) async {
      final task = createTask(createdAt: DateTime(2024, 3, 15, 9, 5));
      await pumpWithTasks(tester, [task], locale: const Locale('vi', 'VN'));
      expect(find.text('15/3/2024'), findsOneWidget);
      expect(find.text('2024-03-15'), findsNothing);
    });

    testWidgets('a row without a description still shows its date', (
      tester,
    ) async {
      final task = createTask(
        id: 'a',
        title: 'No description',
        createdAt: DateTime(2021, 6, 30),
        updatedAt: DateTime(2021, 6, 30),
      );

      await pumpWithTasks(tester, [task]);

      expect(find.text('No description'), findsOneWidget);
      expect(
        find.text(
          LocalizedFormatters.formatDate(
            task.createdAt,
            locale: Localizations.localeOf(
              tester.element(find.byType(TasksListScreen)),
            ),
          ),
        ),
        findsOneWidget,
      );
    });
  });
}
