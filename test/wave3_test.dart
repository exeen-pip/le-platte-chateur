import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/date_utils.dart';
import 'package:le_platte_chateur/models/goal.dart';
import 'package:le_platte_chateur/models/habit.dart';
import 'package:le_platte_chateur/models/task.dart';
import 'package:le_platte_chateur/services/key_value_store.dart';
import 'package:le_platte_chateur/services/notifications/notification_planner.dart';
import 'package:le_platte_chateur/services/repository.dart';
import 'package:le_platte_chateur/state/app_controller.dart';

void main() {
  late MemoryStore store;
  late Repository repo;
  late AppController controller;

  setUp(() {
    store = MemoryStore();
    repo = Repository(store);
    controller = AppController(repo);
  });

  Habit habitOf(
    String id, {
    int timesPerDay = 1,
    int intervalDays = 1,
    Set<int> weekdays = const {},
    DateTime? createdAt,
  }) {
    final moment = createdAt ?? DateTime(2026, 1, 10);
    return Habit(
      id: id,
      name: 'Привычка $id',
      timesPerDay: timesPerDay,
      intervalDays: intervalDays,
      weekdays: weekdays,
      createdAt: moment,
      updatedAt: moment,
    );
  }

  group('привычки: N раз в день', () {
    test('тап циклит счётчик 0→1→2→0', () async {
      final habit = habitOf('h1', timesPerDay: 2);
      await controller.saveHabit(habit, isNew: true);
      final today = dateKey(DateTime.now());

      expect(controller.habitCountOn(habit, today), 0);
      expect(controller.isHabitDoneOn(habit, today), isFalse);

      await controller.toggleHabit(habit, today);
      expect(controller.habitCountOn(habit, today), 1);
      expect(controller.isHabitDoneOn(habit, today), isFalse);

      await controller.toggleHabit(habit, today);
      expect(controller.habitCountOn(habit, today), 2);
      expect(controller.isHabitDoneOn(habit, today), isTrue);

      await controller.toggleHabit(habit, today);
      expect(controller.habitCountOn(habit, today), 0);
      expect(controller.isHabitDoneOn(habit, today), isFalse);
    });

    test('undo возвращает счётчик', () async {
      final habit = habitOf('h2', timesPerDay: 3);
      await controller.saveHabit(habit, isNew: true);
      final today = dateKey(DateTime.now());
      await controller.toggleHabit(habit, today);
      await controller.toggleHabit(habit, today);
      await controller.toggleHabit(habit, today);
      expect(controller.habitCountOn(habit, today), 3);
      await controller.undo();
      expect(controller.habitCountOn(habit, today), 2);
      await controller.undo();
      expect(controller.habitCountOn(habit, today), 1);
      await controller.undo();
      expect(controller.habitCountOn(habit, today), 0);
    });

    test('обычная привычка (1 раз) работает как раньше', () async {
      final habit = habitOf('h3');
      await controller.saveHabit(habit, isNew: true);
      final today = dateKey(DateTime.now());
      await controller.toggleHabit(habit, today);
      expect(controller.isHabitDoneOn(habit, today), isTrue);
      await controller.toggleHabit(habit, today);
      expect(controller.isHabitDoneOn(habit, today), isFalse);
    });

    test('habitDoneKeys учитывает норму дня', () async {
      final habit = habitOf('h4', timesPerDay: 2);
      await controller.saveHabit(habit, isNew: true);
      final today = dateKey(DateTime.now());
      await controller.toggleHabit(habit, today);
      expect(controller.habitDoneKeys(habit), isEmpty);
      await controller.toggleHabit(habit, today);
      expect(controller.habitDoneKeys(habit), {today});
    });
  });

  group('привычки: свобода расписания', () {
    test('каждый 2-й день', () {
      final habit = habitOf('h5', intervalDays: 2, createdAt: DateTime(2026, 1, 1));
      expect(habit.scheduledOn(DateTime(2026, 1, 1)), isTrue);
      expect(habit.scheduledOn(DateTime(2026, 1, 2)), isFalse);
      expect(habit.scheduledOn(DateTime(2026, 1, 3)), isTrue);
      expect(habit.scheduledOn(DateTime(2026, 1, 4)), isFalse);
    });

    test('раз в неделю', () {
      final habit = habitOf('h6', intervalDays: 7, createdAt: DateTime(2026, 1, 1));
      expect(habit.scheduledOn(DateTime(2026, 1, 1)), isTrue);
      expect(habit.scheduledOn(DateTime(2026, 1, 5)), isFalse);
      expect(habit.scheduledOn(DateTime(2026, 1, 8)), isTrue);
    });

    test('выбранные дни недели приоритетнее интервала', () {
      // четверг 2026-01-01 (ISO 4), интервал 2 — но выбрана пятница (5)
      final habit = habitOf(
        'h7',
        intervalDays: 2,
        weekdays: {5},
        createdAt: DateTime(2026, 1, 1),
      );
      expect(habit.scheduledOn(DateTime(2026, 1, 1)), isFalse); // чт
      expect(habit.scheduledOn(DateTime(2026, 1, 2)), isTrue); // пт
      expect(habit.scheduledOn(DateTime(2026, 1, 9)), isTrue); // пт
    });
  });

  group('мини-задачи держат задачу', () {
    test('задача закрывается только после всех мини-задач', () async {
      final parent = await controller.addTask(title: 'Сделать химию');
      final s1 = await controller.addSubtask(parent, 'Написать конспект');
      final s2 = await controller.addSubtask(parent, 'Решить задачи');

      await controller.toggleDone(parent);
      expect(controller.data.tasks[parent.id]!.isDone, isFalse,
          reason: '0 из 2 — закрыть нельзя');

      await controller.toggleDone(s1);
      await controller.toggleDone(parent);
      expect(controller.data.tasks[parent.id]!.isDone, isFalse,
          reason: '1 из 2 — закрыть нельзя');

      await controller.toggleDone(s2);
      expect(controller.data.tasks[parent.id]!.isDone, isTrue,
          reason: 'все мини-задачи готовы — задача закрылась сама');
    });

    test('задача без мини-задач закрывается как раньше', () async {
      final task = await controller.addTask(title: 'Купить хлеб');
      await controller.toggleDone(task);
      expect(controller.data.tasks[task.id]!.isDone, isTrue);
    });

    test('undo после автозакрытия возвращает задачу в активные', () async {
      final parent = await controller.addTask(title: 'ДЗ');
      final s1 = await controller.addSubtask(parent, 'Матан');
      final s2 = await controller.addSubtask(parent, 'Физика');
      await controller.toggleDone(s1);
      await controller.toggleDone(s2);
      expect(controller.data.tasks[parent.id]!.isDone, isTrue);
      await controller.undo();
      expect(controller.data.tasks[parent.id]!.isDone, isFalse);
      // мини-задача осталась готовой
      expect(controller.subtaskProgress(parent.id), (2, 2));
    });
  });

  group('цели с задачами', () {
    test('задачи внутри цели двигают прогресс', () async {
      final moment = DateTime(2026, 2, 1);
      await controller.saveGoal(
        Goal(id: 'g1', title: 'Сессия', createdAt: moment, updatedAt: moment),
        isNew: true,
      );
      final t1 = await controller.addTask(title: 'Матан', goalId: 'g1');
      await controller.addTask(title: 'Химия', goalId: 'g1');

      expect(controller.tasksForGoal('g1').length, 2);
      expect(controller.goalTaskProgress('g1'), (0, 2));

      await controller.toggleDone(t1);
      expect(controller.goalTaskProgress('g1'), (1, 2));
    });

    test('удаление цели оставляет задачи, отвязывая их', () async {
      final moment = DateTime(2026, 2, 1);
      final goal = Goal(id: 'g2', title: 'Ремонт', createdAt: moment, updatedAt: moment);
      await controller.saveGoal(goal, isNew: true);
      final t = await controller.addTask(title: 'Поклеить обои', goalId: 'g2');
      await controller.deleteGoal(goal);
      expect(controller.data.goals['g2']!.isDeleted, isTrue);
      expect(controller.data.tasks[t.id]!.isDeleted, isFalse);
      expect(controller.data.tasks[t.id]!.goalId, isNull);
    });

    test('goalId переживает JSON-круг', () {
      final moment = DateTime(2026, 2, 1);
      final t = Task(
        id: 'x',
        title: 'С подзадачами',
        goalId: 'g3',
        createdAt: moment,
        updatedAt: moment,
      );
      final restored = Task.fromJson(t.toJson());
      expect(restored.goalId, 'g3');
      final cleared = t.copyWith(clearGoal: true);
      expect(cleared.goalId, isNull);
    });
  });

  group('утреннее оповещение со списком дел', () {
    test('текст содержит задачи на сегодня и привычки, но не чужие', () {
      final now = DateTime(2026, 3, 2); // понедельник
      final t1 = Task(
          id: 'a',
          title: 'Купить хлеб',
          dueDate: dateKey(now),
          createdAt: now,
          updatedAt: now);
      final t2 = Task(
          id: 'b',
          title: 'Задача на другой день',
          dueDate: dateKey(now.add(const Duration(days: 1))),
          createdAt: now,
          updatedAt: now);
      final t3 = Task(
          id: 'c',
          title: 'Уже готово',
          dueDate: dateKey(now),
          status: TaskStatus.done,
          createdAt: now,
          updatedAt: now);
      final h = Habit(
          id: 'h',
          name: 'Зарядка',
          emoji: '🏃',
          createdAt: now,
          updatedAt: now);

      final body = digestBodyFor([t1, t2, t3], [h], now);
      expect(body, contains('Купить хлеб'));
      expect(body, contains('Зарядка'));
      expect(body, isNot(contains('Задача на другой день')));
      expect(body, isNot(contains('Уже готово')));
    });

    test('пустой день — спокойный текст', () {
      final now = DateTime(2026, 3, 2);
      final body = digestBodyFor(const [], const [], now);
      expect(body, contains('нет'));
    });

    test('длинный список обрезается', () {
      final now = DateTime(2026, 3, 2);
      final tasks = [
        for (var i = 0; i < 10; i++)
          Task(
              id: 't$i',
              title: 'Дело $i',
              dueDate: dateKey(now),
              createdAt: now,
              updatedAt: now),
      ];
      final body = digestBodyFor(tasks, const [], now, maxLines: 5);
      expect(body.split('\n').length, 6); // 5 строк + «и ещё 5»
      expect(body, contains('и ещё 5'));
    });
  });

  group('настройки внешнего вида', () {
    test('размер текста сохраняется', () async {
      await repo.setSetting('textScale', 1.15);
      final fresh = Repository(store);
      await fresh.load();
      expect(fresh.settings['textScale'], 1.15);
    });

    test('по умолчанию обычный размер', () {
      expect(repo.settings['textScale'], isNull);
    });
  });
}
