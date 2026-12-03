import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/recurrence.dart';

void main() {
  test('daily next', () {
    const r = Recurrence(freq: RecurrenceFreq.daily);
    final next = r.nextDue(DateTime(2026, 2, 10));
    expect(next, DateTime(2026, 2, 11));
  });

  test('daily every 3 days', () {
    const r = Recurrence(freq: RecurrenceFreq.daily, interval: 3);
    expect(r.nextDue(DateTime(2026, 2, 10)), DateTime(2026, 2, 13));
  });

  test('weekly same weekday', () {
    const r = Recurrence(freq: RecurrenceFreq.weekly);
    // 2026-02-10 — вторник
    expect(r.nextDue(DateTime(2026, 2, 10)), DateTime(2026, 2, 17));
  });

  test('weekly by weekdays set', () {
    const r = Recurrence(
        freq: RecurrenceFreq.weekly, weekdays: {1, 3, 5}); // пн, ср, пт
    // 2026-02-10 — вторник → ближайший следующий: среда 11-е
    expect(r.nextDue(DateTime(2026, 2, 10)), DateTime(2026, 2, 11));
    // пятница → понедельник
    expect(r.nextDue(DateTime(2026, 2, 13)), DateTime(2026, 2, 16));
  });

  test('monthly', () {
    const r = Recurrence(freq: RecurrenceFreq.monthly);
    expect(r.nextDue(DateTime(2026, 1, 31)), DateTime(2026, 2, 28));
    expect(r.nextDue(DateTime(2026, 2, 28)), DateTime(2026, 3, 28));
  });

  test('yearly 29 feb clamps to 28 feb', () {
    const r = Recurrence(freq: RecurrenceFreq.yearly);
    final next = r.nextDue(DateTime(2024, 2, 29));
    expect(next!.year, 2025);
    expect(next.month, 2);
    expect(next.day, 28);
  });

  test('monthly with dayOfMonth=15', () {
    const r = Recurrence(freq: RecurrenceFreq.monthly, dayOfMonth: 15);
    expect(r.nextDue(DateTime(2026, 3, 2)), DateTime(2026, 3, 15));
    expect(r.nextDue(DateTime(2026, 3, 15)), DateTime(2026, 4, 15));
  });

  test('recurrence json roundtrip', () {
    const r = Recurrence(
      freq: RecurrenceFreq.weekly,
      interval: 2,
      weekdays: {2, 4},
    );
    final back = Recurrence.fromJson(r.toJson());
    expect(back, r);
  });
}
