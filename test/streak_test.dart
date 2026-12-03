import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/date_utils.dart';
import 'package:le_platte_chateur/models/habit.dart';
import 'package:le_platte_chateur/services/streak_engine.dart';

void main() {
  final habit = Habit(
    id: 'h',
    name: 'X',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
  // 2026-02-10 — вторник
  final now = DateTime(2026, 2, 10);

  test('streak counts consecutive days including today', () {
    final done = {
      dateKey(DateTime(2026, 2, 8)),
      dateKey(DateTime(2026, 2, 9)),
      dateKey(DateTime(2026, 2, 10)),
    };
    expect(StreakEngine.currentStreak(habit, done, now), 3);
  });

  test('missed yesterday but today done still counts back', () {
    final done = {
      dateKey(DateTime(2026, 2, 6)),
      dateKey(DateTime(2026, 2, 7)),
      dateKey(DateTime(2026, 2, 10)),
    };
    // 8 и 9 пропущены — серия = 1 (только сегодня)
    expect(StreakEngine.currentStreak(habit, done, now), 1);
  });

  test('today not done does not break streak', () {
    final done = {
      dateKey(DateTime(2026, 2, 8)),
      dateKey(DateTime(2026, 2, 9)),
    };
    expect(StreakEngine.currentStreak(habit, done, now), 2);
  });

  test('best streak over history', () {
    final done = {
      dateKey(DateTime(2026, 2, 1)),
      dateKey(DateTime(2026, 2, 2)),
      dateKey(DateTime(2026, 2, 3)),
      dateKey(DateTime(2026, 2, 8)),
      dateKey(DateTime(2026, 2, 9)),
    };
    expect(StreakEngine.bestStreak(habit, done, now), 3);
  });

  test('completion rate', () {
    final done = {dateKey(DateTime(2026, 2, 10))};
    final rate = StreakEngine.completionRate(habit, done, now, days: 10);
    expect(rate, closeTo(1 / 10, 0.0001));
  });

  test('weekdays-only habit skips unscheduled days', () {
    final monWedFri = Habit(
      id: 'h2',
      name: 'Y',
      weekdays: {1, 3, 5},
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    // пн 9 и пт 6 сделаны; вт 10 не запланирован — не рвёт серию
    final done = {
      dateKey(DateTime(2026, 2, 6)),
      dateKey(DateTime(2026, 2, 9)),
    };
    expect(StreakEngine.currentStreak(monWedFri, done, now), 2);
  });
}
