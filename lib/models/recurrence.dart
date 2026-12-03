import 'date_utils.dart';

enum RecurrenceFreq { daily, weekly, monthly, yearly }

/// Правило повторения задачи.
class Recurrence {
  final RecurrenceFreq freq;

  /// Каждые N периодов (каждый 2-й день, каждую 3-ю неделю…).
  final int interval;

  /// Для weekly: дни недели ISO (1=пн … 7=вс). Пусто = тот же день недели.
  final Set<int> weekdays;

  /// Для monthly: день месяца (1–31). null = тот же день. Если день не
  /// существует в месяце — берём последний день месяца.
  final int? dayOfMonth;

  const Recurrence({
    required this.freq,
    this.interval = 1,
    this.weekdays = const {},
    this.dayOfMonth,
  });

  Map<String, Object?> toJson() => {
        'freq': freq.name,
        'interval': interval,
        'weekdays': weekdays.toList()..sort(),
        if (dayOfMonth != null) 'dayOfMonth': dayOfMonth,
      };

  static Recurrence fromJson(Map<String, Object?> json) {
    final freq = RecurrenceFreq.values.firstWhere(
      (f) => f.name == json['freq'],
      orElse: () => RecurrenceFreq.daily,
    );
    final intervalRaw = json['interval'];
    final interval = intervalRaw is int && intervalRaw > 0 ? intervalRaw : 1;
    final weekdaysRaw = json['weekdays'];
    final weekdays = <int>{
      if (weekdaysRaw is List)
        for (final w in weekdaysRaw)
          if (w is int && w >= 1 && w <= 7) w,
    };
    final domRaw = json['dayOfMonth'];
    final dom = domRaw is int && domRaw >= 1 && domRaw <= 31 ? domRaw : null;
    return Recurrence(
      freq: freq,
      interval: interval,
      weekdays: weekdays,
      dayOfMonth: dom,
    );
  }

  /// Следующая дата выполнения строго после [after].
  DateTime? nextDue(DateTime after) {
    final day = DateTime(after.year, after.month, after.day);
    switch (freq) {
      case RecurrenceFreq.daily:
        return addDays(day, interval);
      case RecurrenceFreq.weekly:
        if (weekdays.isEmpty) {
          return addDays(day, 7 * interval);
        }
        for (var d = 1; d <= 7 * interval; d++) {
          final cand = addDays(day, d);
          if (weekdays.contains(isoWeekday(cand)) &&
              weekIndex(cand) % interval == weekIndex(day) % interval) {
            return cand;
          }
        }
        return null;
      case RecurrenceFreq.monthly:
        return _nextMonthly(day, interval);
      case RecurrenceFreq.yearly:
        var y = day.year + interval;
        var m = day.month;
        final d = dayOfMonth ?? day.day;
        while (y <= day.year + 100) {
          final last = daysInMonth(y, m);
          final dd = d > last ? last : d;
          final cand = DateTime(y, m, dd);
          if (cand.isAfter(day)) return cand;
          m++;
          if (m > 12) {
            m = 1;
            y++;
          }
        }
        return null;
    }
  }

  DateTime? _nextMonthly(DateTime day, int interval) {
    var y = day.year;
    var m = day.month;
    for (var i = 0; i < 1200; i++) {
      final last = daysInMonth(y, m);
      final target = dayOfMonth ?? day.day;
      final dd = target > last ? last : target;
      final cand = DateTime(y, m, dd);
      if (cand.isAfter(day)) return cand;
      m += interval;
      while (m > 12) {
        m -= 12;
        y++;
      }
    }
    return null;
  }

  /// Номер недели от фиксированного понедельника (для интервала недель).
  static int weekIndex(DateTime dt) {
    final epoch = DateTime(2024, 1, 1); // понедельник
    final diff = startOfWeek(dt).difference(epoch).inDays;
    return (diff / 7).floor();
  }

  static int daysInMonth(int y, int m) {
    if (m == 2) {
      final leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
      return leap ? 29 : 28;
    }
    const long = [1, 3, 5, 7, 8, 10, 12];
    return long.contains(m) ? 31 : 30;
  }

  @override
  bool operator ==(Object other) =>
      other is Recurrence &&
      other.freq == freq &&
      other.interval == interval &&
      other.weekdays.length == weekdays.length &&
      other.weekdays.containsAll(weekdays) &&
      other.dayOfMonth == dayOfMonth;

  @override
  int get hashCode =>
      Object.hash(freq, interval, Object.hashAllUnordered(weekdays), dayOfMonth);

  /// Человекочитаемое описание.
  String describe() {
    switch (freq) {
      case RecurrenceFreq.daily:
        return interval == 1 ? 'каждый день' : 'каждые $interval дн.';
      case RecurrenceFreq.weekly:
        if (weekdays.isEmpty) {
          return interval == 1 ? 'каждую неделю' : 'каждые $interval нед.';
        }
        final days = weekdays.map((w) => weekdayShort[w - 1]).join(', ');
        return interval == 1 ? 'по $days' : 'каждые $interval нед. по $days';
      case RecurrenceFreq.monthly:
        return interval == 1 ? 'каждый месяц' : 'каждые $interval мес.';
      case RecurrenceFreq.yearly:
        return interval == 1 ? 'каждый год' : 'каждые $interval г.';
    }
  }
}
