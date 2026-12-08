import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/habit.dart';
import 'package:le_platte_chateur/models/task.dart';
import 'package:le_platte_chateur/services/key_value_store.dart';
import 'package:le_platte_chateur/models/date_utils.dart';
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

  group('планировщик уведомлений', () {
    final now = DateTime(2026, 2, 10, 12);

    test('напоминание = дата срока + время', () {
      final task = Task(
        id: 't1',
        title: 'Созвон',
        dueDate: '2026-02-11',
        remindAtMinute: 9 * 60 + 30,
        createdAt: now,
        updatedAt: now,
      );
      final moment = reminderMomentFor(task, now: now)!;
      expect(moment, DateTime(2026, 2, 11, 9, 30));
    });

    test('не в прошлом, не для готовых и удалённых, без времени', () {
      final past = Task(
          id: 't2',
          title: 'а',
          dueDate: '2026-02-10',
          remindAtMinute: 600,
          createdAt: now,
          updatedAt: now);
      expect(reminderMomentFor(past, now: now), isNull);

      final done = Task(
          id: 't3',
          title: 'б',
          dueDate: '2026-02-11',
          remindAtMinute: 600,
          status: TaskStatus.done,
          createdAt: now,
          updatedAt: now);
      expect(reminderMomentFor(done, now: now), isNull);

      final deleted = Task(
          id: 't4',
          title: 'в',
          dueDate: '2026-02-11',
          remindAtMinute: 600,
          deletedAt: now,
          createdAt: now,
          updatedAt: now);
      expect(reminderMomentFor(deleted, now: now), isNull);

      final noTime = Task(
          id: 't5', title: 'г', dueDate: '2026-02-11', createdAt: now, updatedAt: now);
      expect(reminderMomentFor(noTime, now: now), isNull);
    });

    test('id стабилен и не равен дайджесту', () {
      expect(notificationIdFor('abc'), notificationIdFor('abc'));
      expect(notificationIdFor('abc'), isNot(digestNotificationId));
    });

    test('дайджест: сегодня, если время ещё не прошло, иначе завтра', () {
      final moment = digestMomentFor(8 * 60, now: DateTime(2026, 2, 10, 7))!;
      expect(moment, DateTime(2026, 2, 10, 8));

      final tomorrow = digestMomentFor(8 * 60, now: DateTime(2026, 2, 10, 9))!;
      expect(tomorrow, DateTime(2026, 2, 11, 8));
    });
  });

  group('привычки на экране «Сегодня»', () {
    test('привычка без расписания — каждый день, с расписанием — по дням', () async {
      final moment = DateTime.now();
      final everyDay = Habit(
          id: 'h1', name: 'Зарядка', createdAt: moment, updatedAt: moment);
      final fridays = Habit(
          id: 'h2',
          name: 'Бассейн',
          weekdays: {5},
          createdAt: moment,
          updatedAt: moment);
      await controller.saveHabit(everyDay, isNew: true);
      await controller.saveHabit(fridays, isNew: true);

      final isFriday = DateTime.now().weekday == 5;
      final todayHabits = controller.habitsToday;
      expect(todayHabits.any((h) => h.id == 'h1'), isTrue);
      expect(todayHabits.any((h) => h.id == 'h2'), isFriday);
    });

    test('отметка привычки появляется на сегодня', () async {
      final moment = DateTime.now();
      final habit = Habit(
          id: 'h1', name: 'Зарядка', createdAt: moment, updatedAt: moment);
      await controller.saveHabit(habit, isNew: true);

      final today = dateKey(DateTime.now());
      expect(controller.isHabitDoneOn(habit, today), isFalse);

      await controller.toggleHabit(habit, today);
      expect(controller.isHabitDoneOn(habit, today), isTrue);

      await controller.toggleHabit(habit, today);
      expect(controller.isHabitDoneOn(habit, today), isFalse);
    });
  });

  group('настройки поведения', () {
    test('показ выполненных переключается и сохраняется', () async {
      expect(controller.showCompleted, isTrue);
      await controller.setShowCompleted(false);
      expect(controller.showCompleted, isFalse);

      final repo2 = Repository(store);
      await repo2.load();
      expect(repo2.settings['showCompleted'], false);
    });

    test('время дайджеста по умолчанию 8:00 и меняется', () async {
      expect(controller.digestMinute, 480);
      await controller.setDigestMinute(540);
      expect(controller.digestMinute, 540);
    });
  });
}
