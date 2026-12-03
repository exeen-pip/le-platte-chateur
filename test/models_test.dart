import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/date_utils.dart';
import 'package:le_platte_chateur/models/goal.dart';
import 'package:le_platte_chateur/models/habit.dart';
import 'package:le_platte_chateur/models/project.dart';
import 'package:le_platte_chateur/models/task.dart';

void main() {
  group('date utils', () {
    test('dateKey / parseDateKey roundtrip', () {
      final dt = DateTime(2026, 3, 5);
      final key = dateKey(dt);
      expect(key, '2026-03-05');
      expect(isSameDay(parseDateKey(key), dt), isTrue);
    });

    test('parseDateKey rejects garbage', () {
      expect(() => parseDateKey('not-a-date'), throwsFormatException);
      expect(() => parseDateKey('2026-13-40'), throwsFormatException);
    });

    test('dayDifference', () {
      final a = DateTime(2026, 1, 1);
      final b = DateTime(2026, 1, 4);
      expect(dayDifference(a, b), 3);
      expect(dayDifference(b, a), -3);
    });
  });

  group('task json', () {
    test('roundtrip keeps all fields', () {
      final task = Task(
        id: 't1',
        title: 'Сдать отчёт',
        notes: 'к четвергу',
        dueDate: '2026-02-01',
        remindAtMinute: 540,
        projectId: 'p1',
        priority: TaskPriority.high,
        tags: {'работа', 'важно'},
        createdAt: DateTime(2026, 1, 1, 10),
        updatedAt: DateTime(2026, 1, 2, 12),
      );
      final restored = Task.fromJson(task.toJson());
      expect(restored.id, task.id);
      expect(restored.title, task.title);
      expect(restored.dueDate, task.dueDate);
      expect(restored.remindAtMinute, task.remindAtMinute);
      expect(restored.priority, TaskPriority.high);
      expect(restored.tags, {'работа', 'важно'});
      expect(restored.isDone, isFalse);
      expect(restored.isDeleted, isFalse);
    });

    test('garbage json falls back to safe defaults', () {
      final t = Task.fromJson({'id': 'x', 'priority': 99, 'tags': 'bad'});
      expect(t.title, '(без названия)');
      expect(t.priority, TaskPriority.none);
      expect(t.tags, isEmpty);
    });

    test('missing id is an error', () {
      expect(() => Task.fromJson({}), throwsFormatException);
    });
  });

  group('project / habit / goal / note json', () {
    test('project roundtrip', () {
      final p = Project(
        id: 'p1',
        name: 'Ремонт',
        emoji: '🏠',
        colorValue: 0x123456,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final r = Project.fromJson(p.toJson());
      expect(r.name, 'Ремонт');
      expect(r.colorValue, 0x123456);
    });

    test('habit scheduledOn', () {
      final h = Habit(
        id: 'h1',
        name: 'Бег',
        weekdays: {1, 3, 5},
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(h.scheduledOn(DateTime(2026, 2, 2)), isTrue); // понедельник
      expect(h.scheduledOn(DateTime(2026, 2, 3)), isFalse); // вторник
    });

    test('goal clamps progress', () {
      final g = Goal.fromJson({
        'id': 'g1',
        'title': 'X',
        'progress': 250,
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      });
      expect(g.progress, 100);
    });
  });
}
