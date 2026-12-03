import '../models/date_utils.dart';
import '../models/habit.dart';

/// Расчёт серий (streak) и статистики привычек.
class StreakEngine {
  /// Текущая серия: сколько последних запланированных дней подряд
  /// (включая сегодня, если уже отмечено) выполнено.
  ///
  /// Сегодняшний незакрытый день не рвёт серию — серия считается до вчера.
  static int currentStreak(Habit habit, Set<String> doneKeys, DateTime now) {
    var streak = 0;
    var day = startOfDay(now);
    if (!habit.scheduledOn(day) || !doneKeys.contains(dateKey(day))) {
      day = addDays(day, -1);
    }
    for (var i = 0; i < 3650; i++) {
      if (!habit.scheduledOn(day)) {
        day = addDays(day, -1);
        continue;
      }
      if (doneKeys.contains(dateKey(day))) {
        streak++;
        day = addDays(day, -1);
      } else {
        break;
      }
    }
    return streak;
  }

  /// Лучшая серия за всю историю отметок.
  static int bestStreak(Habit habit, Set<String> doneKeys, DateTime now) {
    final dates =
        doneKeys.map(parseDateKey).where(habit.scheduledOn).toList()..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in dates) {
      if (prev == null || dayDifference(prev, d) == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  /// Процент выполнения за последние [days] дней (только запланированные дни).
  static double completionRate(
    Habit habit,
    Set<String> doneKeys,
    DateTime now, {
    int days = 30,
  }) {
    var scheduled = 0;
    var done = 0;
    for (var i = 0; i < days; i++) {
      final day = addDays(startOfDay(now), -i);
      if (!habit.scheduledOn(day)) continue;
      scheduled++;
      if (doneKeys.contains(dateKey(day))) done++;
    }
    if (scheduled == 0) return 0;
    return done / scheduled;
  }
}
