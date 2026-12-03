import 'package:flutter_test/flutter_test.dart';
import 'package:le_platte_chateur/models/date_utils.dart';
import 'package:le_platte_chateur/models/recurrence.dart';
import 'package:le_platte_chateur/models/task.dart';
import 'package:le_platte_chateur/services/natural_language_parser.dart';

void main() {
  final parser = NaturalLanguageParser();
  // вторник, 2026-02-10
  final now = DateTime(2026, 2, 10, 12);

  test('plain title', () {
    final p = parser.parse('купить хлеб', now: now);
    expect(p.title, 'купить хлеб');
    expect(p.dueDate, isNull);
  });

  test('tomorrow with time', () {
    final p = parser.parse('отдать отчёт завтра в 9:00', now: now);
    expect(p.title, 'отдать отчёт');
    expect(p.dueDate, dateKey(DateTime(2026, 2, 11)));
    expect(p.remindAtMinute, 9 * 60);
  });

  test('evening time adds 12h', () {
    final p = parser.parse('позвонить маме сегодня в 7 вечера', now: now);
    expect(p.title, 'позвонить маме');
    expect(p.dueDate, dateKey(DateTime(2026, 2, 10)));
    expect(p.remindAtMinute, 19 * 60);
  });

  test('weekday', () {
    final p = parser.parse('созвон в пятницу', now: now);
    expect(p.title, 'созвон');
    // пятница — 13 февраля
    expect(p.dueDate, '2026-02-13');
  });

  test('in N days', () {
    final p = parser.parse('вынести мусор через 3 дня', now: now);
    expect(p.title, 'вынести мусор');
    expect(p.dueDate, '2026-02-13');
  });

  test('explicit date without year rolls to future', () {
    final p = parser.parse('подать декларацию 25.04', now: now);
    expect(p.dueDate, '2026-04-25');
  });

  test('tags and priority', () {
    final p = parser.parse('купить подарок #семья !!', now: now);
    expect(p.title, 'купить подарок');
    expect(p.tags, {'семья'});
    expect(p.priority, TaskPriority.high);
  });

  test('project marker', () {
    final p = parser.parse('поехать на дачу @дом', now: now);
    expect(p.title, 'поехать на дачу');
    expect(p.projectName, 'дом');
  });

  test('recurrence every day', () {
    final p = parser.parse('зарядка каждый день', now: now);
    expect(p.title, 'зарядка');
    expect(p.recurrence, const Recurrence(freq: RecurrenceFreq.daily));
  });

  test('recurrence by weekdays', () {
    final p = parser.parse('йога по пн, ср', now: now);
    expect(p.title, 'йога');
    expect(
      p.recurrence,
      const Recurrence(freq: RecurrenceFreq.weekly, weekdays: {1, 3}),
    );
  });

  test('empty input', () {
    expect(parser.parse('   ').title, isEmpty);
  });
}
