import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/date_utils.dart';
import '../models/goal.dart';
import '../models/habit.dart';
import '../models/ids.dart';
import '../models/project.dart';
import '../models/recurrence.dart';
import '../models/task.dart';
import '../services/backup_service.dart';
import '../services/natural_language_parser.dart';
import '../services/notifications/notification_planner.dart';
import '../services/notifications/notification_service.dart';
import '../services/repository.dart';
import '../services/sync/sync_engine.dart';
import '../services/sync/webdav_adapter.dart';

/// Отменённое действие: состояние сущности до мутации.
/// `before == null` означает «сущность была создана» — undo её удаляет.
@immutable
sealed class UndoAction {
  String get entityId;
}

class TaskUndo extends UndoAction {
  final String taskId;
  final Task? before;
  TaskUndo(this.taskId, this.before);
  @override
  String get entityId => taskId;
}

class ProjectUndo extends UndoAction {
  final String projectId;
  final Project? before;
  ProjectUndo(this.projectId, this.before);
  @override
  String get entityId => projectId;
}

class HabitUndo extends UndoAction {
  final String habitId;
  final Habit? before;
  HabitUndo(this.habitId, this.before);
  @override
  String get entityId => habitId;
}

class GoalUndo extends UndoAction {
  final String goalId;
  final Goal? before;
  GoalUndo(this.goalId, this.before);
  @override
  String get entityId => goalId;
}

class NoteUndo extends UndoAction {
  final String noteId;
  final Note? before;
  NoteUndo(this.noteId, this.before);
  @override
  String get entityId => noteId;
}

class HabitToggleUndo extends UndoAction {
  final String habitId;
  final String date;

  /// Сколько раз было выполнено до тапа (для привычек «N раз в день»). 0 = не было.
  final int previousCount;
  HabitToggleUndo(this.habitId, this.date, this.previousCount);
  @override
  String get entityId => '$habitId@$date';
}

/// Несколько действий, отменяемых одним undo (например, удаление родителя
/// вместе с подзадачами). Применяется в обратном порядке.
class GroupUndo extends UndoAction {
  final List<UndoAction> actions;
  GroupUndo(this.actions);
  @override
  String get entityId => actions.first.entityId;
}

/// Центральный контроллер приложения (ChangeNotifier).
///
/// Все мутации идут через контроллер: они меняют данные репозитория,
/// сохраняют снимок на диск, кладут действие в стек undo и уведомляют UI.
class AppController extends ChangeNotifier {
  final Repository repo;
  final NaturalLanguageParser parser = NaturalLanguageParser();
  final StreamController<String> _snackbars =
      StreamController<String>.broadcast();

  final List<UndoAction> _undoStack = [];
  static const int maxUndoDepth = 32;

  AppController(this.repo);

  Stream<String> get snackbars => _snackbars.stream;
  AppData get data => repo.data;
  bool get canUndo => _undoStack.isNotEmpty;

  /// Уведомить слушателей об изменении настроек (тема и т.п.).
  void notifyChanged() => notifyListeners();

  // ---------- чтение ----------

  List<Task> tasksWhere(bool Function(Task) test) =>
      repo.data.tasks.values.where((t) => !t.isDeleted && test(t)).toList();

  List<Task> get inboxTasks => _sorted(tasksWhere((t) =>
      t.parentId == null && t.projectId == null && !t.isDone && t.dueDate == null));

  List<Task> get todayTasks => _sorted(tasksWhere(
      (t) => t.parentId == null && t.dueDate == dateKey(DateTime.now())));

  List<Task> tasksDueOn(String dayKey) =>
      _sorted(tasksWhere((t) => t.parentId == null && t.dueDate == dayKey));

  List<Task> tasksByProject(String projectId) => _sorted(tasksWhere(
      (t) => t.parentId == null && t.projectId == projectId && !t.isDone));

  List<Task> doneTasks() => tasksWhere((t) => t.isDone && t.parentId == null).toList()
    ..sort((a, b) => (b.doneAt ?? b.updatedAt).compareTo(a.doneAt ?? a.updatedAt));

  List<Task> searchTasks(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return tasksWhere((t) =>
        t.title.toLowerCase().contains(q) ||
        t.notes.toLowerCase().contains(q) ||
        t.tags.any((tag) => tag.toLowerCase().contains(q)));
  }

  Set<String> get allTags =>
      repo.data.tasks.values.fold(<String>{}, (acc, t) => acc..addAll(t.tags));

  /// Привычки, запланированные на сегодня (для экрана «Сегодня»).
  List<Habit> get habitsToday {
    final today = DateTime.now();
    return habits.where((h) => h.scheduledOn(today)).toList();
  }

  bool isHabitDoneOn(Habit habit, String date) {
    final e = repo.data.habitEntries['${habit.id}@$date'];
    return e != null && !e.isDeleted && e.count >= habit.timesPerDay;
  }

  /// Сколько раз привычка отмечена за день (для «N раз в день»). 0 = не отмечена.
  int habitCountOn(Habit habit, String date) {
    final e = repo.data.habitEntries['${habit.id}@$date'];
    return (e == null || e.isDeleted) ? 0 : e.count;
  }

  /// Дни, в которые привычка выполнена (с учётом «N раз в день»).
  Set<String> habitDoneKeys(Habit habit) => repo.data.habitEntries.values
      .where((e) =>
          e.habitId == habit.id && !e.isDeleted && e.count >= habit.timesPerDay)
      .map((e) => e.date)
      .toSet();

  // ---------- настройки поведения ----------

  bool get notificationsEnabled =>
      repo.settings['notificationsEnabled'] as bool? ?? true;

  bool get showCompleted =>
      repo.settings['showCompleted'] as bool? ?? true;

  int get digestMinute => repo.settings['digestMinute'] as int? ?? 480;

  Future<void> setNotificationsEnabled(bool value) async {
    await repo.setSetting('notificationsEnabled', value);
    if (value) {
      await rescheduleAllNotifications();
    } else {
      await NotificationService.instance.cancelAll();
    }
    notifyListeners();
  }

  Future<void> setShowCompleted(bool value) async {
    await repo.setSetting('showCompleted', value);
    notifyListeners();
  }

  Future<void> setDigestMinute(int value) async {
    await repo.setSetting('digestMinute', value);
    await _scheduleDigest();
    notifyListeners();
  }

  // ---------- уведомления ----------

  void _syncTaskNotification(Task task) {
    final svc = NotificationService.instance;
    if (!svc.enabled) return;
    final id = notificationIdFor(task.id);
    final when = reminderMomentFor(task);
    if (when == null) {
      unawaited(svc.cancel(id));
    } else {
      unawaited(svc.scheduleAt(id, 'Напоминание', task.title, when));
    }
  }

  Future<void> _scheduleDigest() async {
    final svc = NotificationService.instance;
    if (!svc.enabled) return;
    if (!notificationsEnabled) return;
    await svc.scheduleDailyAt(
      digestNotificationId,
      'План на день',
      digestBodyFor(
        repo.data.tasks.values,
        repo.data.habits.values,
        digestMomentFor(digestMinute),
      ),
      digestMomentFor(digestMinute),
    );
  }

  /// Пересоздаёт все напоминания (вызывается на старте приложения и при
  /// изменении настроек): отмена всех, затем планирование актуальных.
  Future<void> rescheduleAllNotifications() async {
    final svc = NotificationService.instance;
    if (!svc.enabled) return;
    await svc.cancelAll();
    if (!notificationsEnabled) return;
    for (final task in repo.data.tasks.values) {
      final when = reminderMomentFor(task);
      if (when != null) {
        await svc.scheduleAt(
            notificationIdFor(task.id), 'Напоминание', task.title, when);
      }
    }
    await _scheduleDigest();
  }

  /// Подсказки тегов: использованы в >= 3 задачах и не скрыты пользователем.
  List<String> get tagSuggestions {
    final hidden = repo.data.hiddenTags;
    final entries = repo.data.tagUsage.entries
        .where((e) => e.value >= 3 && !hidden.contains(e.key))
        .toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        if (byCount != 0) return byCount;
        return a.key.compareTo(b.key);
      });
    return [for (final e in entries) e.key];
  }

  /// Скрывает тег из подсказок быстрого ввода.
  Future<void> hideTagSuggestion(String tag) async {
    await repo.mutate((d) => d.hiddenTags.add(tag));
    notifyListeners();
  }

  List<Project> get projects => repo.data.projects.values
      .where((p) => !p.isDeleted && !p.archived)
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  List<Project> get archivedProjects => repo.data.projects.values
      .where((p) => !p.isDeleted && p.archived)
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  List<Habit> get habits => repo.data.habits.values
      .where((h) => !h.isDeleted && !h.archived)
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  List<Goal> get goals => repo.data.goals.values
      .where((g) => !g.isDeleted && !g.archived)
      .toList()
    ..sort((a, b) => a.title.compareTo(b.title));

  List<Note> get notes {
    final all = repo.data.notes.values.where((n) => !n.isDeleted).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return all..sort((a, b) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0));
  }

  Set<String> doneKeysFor(String habitId) => repo.data.habitEntries.values
      .where((e) => e.habitId == habitId && !e.isDeleted)
      .map((e) => e.date)
      .toSet();

  List<Task> _sorted(List<Task> tasks) {
    tasks.sort((a, b) {
      if (a.order != b.order) return a.order.compareTo(b.order);
      return a.createdAt.compareTo(b.createdAt);
    });
    return tasks;
  }

  // ---------- быстрый ввод ----------

  /// Создаёт задачу из текста вида
  /// «отдать отчёт завтра в 9:00 #работа @работа !!».
  Future<Task?> quickAdd(String input, {DateTime? now}) async {
    final parsed = parser.parse(input, now: now);
    if (parsed.title.isEmpty) {
      _snackbars.add('Введите текст задачи');
      return null;
    }
    String? projectId;
    if (parsed.projectName != null) {
      final existing = repo.data.projects.values
          .where((p) => !p.isDeleted)
          .cast<Project?>()
          .firstWhere(
            (p) => p!.name.toLowerCase() == parsed.projectName,
            orElse: () => null,
          );
      if (existing != null) {
        projectId = existing.id;
      } else {
        final moment = now ?? DateTime.now();
        projectId = newId();
        final project = Project(
          id: projectId,
          name: parsed.projectName!,
          createdAt: moment,
          updatedAt: moment,
        );
        _pushUndo(ProjectUndo(projectId, null));
        await repo.mutate((d) => d.projects[projectId!] = project);
      }
    }
    return addTask(
      title: parsed.title,
      dueDate: parsed.dueDate,
      remindAtMinute: parsed.remindAtMinute,
      priority: parsed.priority,
      tags: parsed.tags,
      projectId: projectId,
      recurrence: parsed.recurrence,
      now: now,
    );
  }

  // ---------- задачи ----------

  Future<Task> addTask({
    required String title,
    String? dueDate,
    int? remindAtMinute,
    TaskPriority priority = TaskPriority.none,
    Set<String> tags = const {},
    String? projectId,
    String? parentId,
    String? goalId,
    Recurrence? recurrence,
    String notes = '',
    DateTime? now,
  }) async {
    final moment = now ?? DateTime.now();
    final task = Task(
      id: newId(),
      title: title,
      notes: notes,
      dueDate: dueDate,
      remindAtMinute: remindAtMinute,
      projectId: projectId,
      parentId: parentId,
      goalId: goalId,
      recurrence: recurrence,
      priority: priority,
      tags: tags,
      createdAt: moment,
      updatedAt: moment,
    );
    _pushUndo(TaskUndo(task.id, null));
    await repo.mutate((d) {
      d.tasks[task.id] = task;
      for (final tag in tags) {
        d.tagUsage[tag] = (d.tagUsage[tag] ?? 0) + 1;
      }
    });
    _syncTaskNotification(task);
    notifyListeners();
    return task;
  }

  Future<void> updateTask(Task task, {DateTime? now}) async {
    final previous = repo.data.tasks[task.id];
    final moment = now ?? DateTime.now();
    _pushUndo(TaskUndo(task.id, previous));
    await repo.mutate(
        (d) => d.tasks[task.id] = task.copyWith(updatedAt: moment));
    _syncTaskNotification(repo.data.tasks[task.id]!);
    notifyListeners();
  }

  Future<void> toggleDone(Task task, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    if (task.isDone) {
      await updateTask(
        task.copyWith(
            status: TaskStatus.active,
            clearDoneAt: true,
            updatedAt: moment),
        now: moment,
      );
      return;
    }
    // Задача с мини-задачами закрывается только когда все они готовы.
    if (task.parentId == null) {
      final subs = subtasksOf(task.id);
      if (subs.isNotEmpty) {
        final doneCount = subs.where((s) => s.isDone).length;
        if (doneCount < subs.length) {
          _snackbars.add(
              'Сначала закрой мини-задачи: $doneCount из ${subs.length}');
          notifyListeners();
          return;
        }
      }
    }
    // undo кладём ДО вызова addTask: тогда LIFO сначала удалит созданный
    // повтор, потом вернёт отметку
    _pushUndo(TaskUndo(task.id, task));
    await repo.mutate((d) {
      d.tasks[task.id] = task.copyWith(
        status: TaskStatus.done,
        doneAt: moment,
        updatedAt: moment,
      );
    });
    final rec = task.recurrence;
    final base = task.dueDate;
    if (rec != null && base != null) {
      final next = rec.nextDue(parseDateKey(base));
      if (next != null) {
        await addTask(
          title: task.title,
          notes: task.notes,
          dueDate: dateKey(next),
          remindAtMinute: task.remindAtMinute,
          projectId: task.projectId,
          recurrence: rec,
          priority: task.priority,
          tags: task.tags,
          now: moment,
        );
        _snackbars.add('Следующий повтор: ${humanDate(next)}');
      }
    }
    // Последняя готовая мини-задача закрывает родительскую задачу.
    final parentId = task.parentId;
    if (parentId != null) {
      final parent = repo.data.tasks[parentId];
      if (parent != null &&
          !parent.isDeleted &&
          !parent.isDone &&
          parent.recurrence == null) {
        final subs = subtasksOf(parent.id);
        if (subs.isNotEmpty && subs.every((s) => s.isDone)) {
          _pushUndo(TaskUndo(parent.id, parent));
          await repo.mutate((d) {
            d.tasks[parent.id] = parent.copyWith(
              status: TaskStatus.done,
              doneAt: moment,
              updatedAt: moment,
            );
          });
          _syncTaskNotification(repo.data.tasks[parent.id]!);
          _snackbars.add(
              '«${parent.title}» закрыта — все мини-задачи готовы');
        }
      }
    }
    notifyListeners();
  }

  Future<void> deleteTask(Task task, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    final subs = subtasksOf(task.id);
    final actions = <UndoAction>[TaskUndo(task.id, task)];
    await repo.mutate((d) {
      d.tasks[task.id] = task.copyWith(deletedAt: moment, updatedAt: moment);
      for (final sub in subs) {
        actions.add(TaskUndo(sub.id, sub));
        d.tasks[sub.id] = sub.copyWith(deletedAt: moment, updatedAt: moment);
      }
    });
    _pushUndo(actions.length == 1 ? actions.first : GroupUndo(actions));
    unawaited(NotificationService.instance.cancel(notificationIdFor(task.id)));
    for (final sub in subs) {
      unawaited(NotificationService.instance
          .cancel(notificationIdFor(sub.id)));
    }
    _snackbars.add('Задача удалена');
    notifyListeners();
  }

  // ---------- подзадачи ----------

  /// Подзадачи [parentId] (включая выполненные, без удалённых).
  List<Task> subtasksOf(String parentId) =>
      _sorted(tasksWhere((t) => t.parentId == parentId));

  /// (сделано, всего) среди неудалённых подзадач.
  (int, int) subtaskProgress(String parentId) {
    final subs = subtasksOf(parentId);
    return (subs.where((t) => t.isDone).length, subs.length);
  }

  /// Создаёт подзадачу внутри [parent] (наследует проект).
  Future<Task> addSubtask(Task parent, String title, {DateTime? now}) async {
    return addTask(
      title: title,
      projectId: parent.projectId,
      parentId: parent.id,
      now: now,
    );
  }

  /// Переносит задачу на завтра (или назначает завтра, если срока не было).
  Future<void> moveToTomorrow(Task task, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    final tomorrow = addDays(startOfDay(moment), 1);
    await updateTask(
      task.copyWith(dueDate: dateKey(tomorrow), updatedAt: moment),
      now: moment,
    );
    _snackbars.add('Перенесено на завтра');
  }

  // ---------- проекты ----------

  Future<void> saveProject(Project project,
      {bool isNew = false, DateTime? now}) async {
    final previous = isNew ? null : repo.data.projects[project.id];
    final moment = now ?? DateTime.now();
    _pushUndo(ProjectUndo(project.id, previous));
    await repo.mutate(
        (d) => d.projects[project.id] = project.copyWith(updatedAt: moment));
    notifyListeners();
  }

  Future<void> deleteProject(Project project, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    _pushUndo(ProjectUndo(project.id, project));
    await repo.mutate((d) {
      d.projects[project.id] =
          project.copyWith(deletedAt: moment, updatedAt: moment);
      for (final t in d.tasks.values) {
        if (t.projectId == project.id && !t.isDeleted) {
          d.tasks[t.id] = t.copyWith(clearProject: true, updatedAt: moment);
        }
      }
    });
    _snackbars.add('Проект удалён, задачи вернулись во «Входящие»');
    notifyListeners();
  }

  // ---------- привычки ----------

  Future<void> saveHabit(Habit habit,
      {bool isNew = false, DateTime? now}) async {
    final previous = isNew ? null : repo.data.habits[habit.id];
    final moment = now ?? DateTime.now();
    _pushUndo(HabitUndo(habit.id, previous));
    await repo.mutate(
        (d) => d.habits[habit.id] = habit.copyWith(updatedAt: moment));
    notifyListeners();
  }

  Future<void> deleteHabit(Habit habit, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    _pushUndo(HabitUndo(habit.id, habit));
    await repo.mutate((d) {
      d.habits[habit.id] =
          habit.copyWith(deletedAt: moment, updatedAt: moment);
      for (final e in d.habitEntries.values) {
        if (e.habitId == habit.id && !e.isDeleted) {
          d.habitEntries[e.key] =
              e.copyWith(deletedAt: moment, updatedAt: moment);
        }
      }
    });
    _snackbars.add('Привычка удалена');
    notifyListeners();
  }

  Future<void> toggleHabit(Habit habit, String date, {DateTime? now}) async {
    final entryKey = '${habit.id}@$date';
    final existing = repo.data.habitEntries[entryKey];
    final moment = now ?? DateTime.now();
    final previousCount =
        (existing != null && !existing.isDeleted) ? existing.count : 0;
    _pushUndo(HabitToggleUndo(habit.id, date, previousCount));
    await repo.mutate((d) {
      final next = previousCount + 1;
      if (next > habit.timesPerDay) {
        // Цикл завершён — следующий тап сбрасывает день.
        final e = d.habitEntries[entryKey];
        if (e != null && !e.isDeleted) {
          d.habitEntries[entryKey] =
              e.copyWith(deletedAt: moment, updatedAt: moment);
        }
      } else {
        d.habitEntries[entryKey] = HabitEntry(
          habitId: habit.id,
          date: date,
          count: next,
          updatedAt: moment,
        );
      }
    });
    notifyListeners();
  }

  // ---------- цели ----------

  Future<void> saveGoal(Goal goal, {bool isNew = false, DateTime? now}) async {
    final previous = isNew ? null : repo.data.goals[goal.id];
    final moment = now ?? DateTime.now();
    _pushUndo(GoalUndo(goal.id, previous));
    await repo.mutate(
        (d) => d.goals[goal.id] = goal.copyWith(updatedAt: moment));
    notifyListeners();
  }

  Future<void> deleteGoal(Goal goal, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    _pushUndo(GoalUndo(goal.id, goal));
    await repo.mutate((d) {
      d.goals[goal.id] = goal.copyWith(deletedAt: moment, updatedAt: moment);
      for (final t in d.tasks.values) {
        if (t.goalId == goal.id && !t.isDeleted) {
          d.tasks[t.id] = t.copyWith(clearGoal: true, updatedAt: moment);
        }
      }
    });
    _snackbars.add('Цель удалена, задачи остались');
    notifyListeners();
  }

  // ---------- задачи внутри цели ----------

  /// Задачи, привязанные к цели (без мини-задач — они показываются внутри своих задач).
  List<Task> tasksForGoal(String goalId) => _sorted(tasksWhere(
      (t) => t.goalId == goalId && t.parentId == null));

  /// (готово, всего) по задачам цели.
  (int, int) goalTaskProgress(String goalId) {
    final tasks = tasksForGoal(goalId);
    return (tasks.where((t) => t.isDone).length, tasks.length);
  }

  // ---------- заметки ----------

  Future<void> saveNote(Note note, {bool isNew = false, DateTime? now}) async {
    final previous = isNew ? null : repo.data.notes[note.id];
    final moment = now ?? DateTime.now();
    _pushUndo(NoteUndo(note.id, previous));
    await repo.mutate(
        (d) => d.notes[note.id] = note.copyWith(updatedAt: moment));
    notifyListeners();
  }

  Future<void> deleteNote(Note note, {DateTime? now}) async {
    final moment = now ?? DateTime.now();
    _pushUndo(NoteUndo(note.id, note));
    await repo.mutate((d) {
      d.notes[note.id] = note.copyWith(deletedAt: moment, updatedAt: moment);
    });
    _snackbars.add('Заметка удалена');
    notifyListeners();
  }

  // ---------- undo ----------

  void _pushUndo(UndoAction action) {
    _undoStack.add(action);
    if (_undoStack.length > maxUndoDepth) _undoStack.removeAt(0);
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty) {
      _snackbars.add('Нечего отменять');
      return;
    }
    final action = _undoStack.removeLast();
    final moment = DateTime.now();
    await repo.mutate((d) {
      switch (action) {
        case GroupUndo(:final actions):
          for (final a in actions.reversed) {
            _applyUndo(d, a, moment);
          }
        default:
          _applyUndo(d, action, moment);
      }
    });
    notifyListeners();
  }

  void _applyUndo(AppData d, UndoAction action, DateTime moment) {
    switch (action) {
        case TaskUndo(:final taskId, :final before):
          if (before == null) {
            d.tasks.remove(taskId);
          } else {
            d.tasks[taskId] = before.copyWith(updatedAt: moment);
          }
        case ProjectUndo(:final projectId, :final before):
          if (before == null) {
            d.projects.remove(projectId);
          } else {
            d.projects[projectId] = before.copyWith(updatedAt: moment);
          }
        case HabitUndo(:final habitId, :final before):
          if (before == null) {
            d.habits.remove(habitId);
          } else {
            d.habits[habitId] = before.copyWith(updatedAt: moment);
          }
        case GoalUndo(:final goalId, :final before):
          if (before == null) {
            d.goals.remove(goalId);
          } else {
            d.goals[goalId] = before.copyWith(updatedAt: moment);
          }
        case NoteUndo(:final noteId, :final before):
          if (before == null) {
            d.notes.remove(noteId);
          } else {
            d.notes[noteId] = before.copyWith(updatedAt: moment);
          }
        case HabitToggleUndo(:final habitId, :final date, :final previousCount):
          final entryKey = '$habitId@$date';
          if (previousCount > 0) {
            d.habitEntries[entryKey] = HabitEntry(
              habitId: habitId,
              date: date,
              count: previousCount,
              updatedAt: moment,
            );
          } else {
            final e = d.habitEntries[entryKey];
            if (e != null) {
              d.habitEntries[entryKey] =
                  e.copyWith(deletedAt: moment, updatedAt: moment);
            }
          }
        case GroupUndo():
          break;
      }
  }

  // ---------- синхронизация ----------

  SyncAdapter? syncAdapter;

  Future<SyncResult> synchronize({DateTime? now}) async {
    final adapter = syncAdapter;
    if (adapter == null || adapter is NoSyncAdapter) {
      return const SyncResult(false, 'Синхронизация не настроена');
    }
    final result = await SyncEngine(repo, adapter).synchronize(now: now);
    _snackbars.add(result.message);
    notifyListeners();
    return result;
  }

  // ---------- бэкап ----------

  String exportBackup() => BackupService.exportJson(repo);

  Future<void> importBackup(String raw, {bool merge = true}) async {
    final imported = BackupService.importJson(raw);
    if (merge) {
      final merged = SyncMerger.merge(repo.data, imported, now: DateTime.now());
      await repo.replaceAll(merged);
    } else {
      await repo.replaceAll(imported);
    }
    _snackbars.add('Данные восстановлены');
    notifyListeners();
  }

  @override
  void dispose() {
    _snackbars.close();
    super.dispose();
  }
}
