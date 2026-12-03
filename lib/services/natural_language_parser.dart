import '../models/date_utils.dart';
import '../models/recurrence.dart';
import '../models/task.dart';

/// Результат разбора быстрого ввода.
class ParsedInput {
  final String title;
  final String? dueDate;
  final int? remindAtMinute;
  final TaskPriority priority;
  final Set<String> tags;
  final String? projectName;
  final Recurrence? recurrence;

  const ParsedInput({
    required this.title,
    this.dueDate,
    this.remindAtMinute,
    this.priority = TaskPriority.none,
    this.tags = const {},
    this.projectName,
    this.recurrence,
  });
}

/// Парсер быстрого ввода на естественном языке.
///
/// Поддерживает (RU): «сегодня», «завтра», «послезавтра», «через 3 дня»,
/// дни недели («в пятницу»), даты «25.12» / «25.12.2026», время «в 9:00»,
/// «в 15», «в 9 вечера», повторы («каждый день», «по пн, ср», «каждую неделю»),
/// а также маркеры: #теги, !важно / !! / !!!, @проект.
class NaturalLanguageParser {
  static final RegExp _tag = RegExp(r'#([\wа-яёА-ЯЁ-]+)');
  static final RegExp _project = RegExp(r'@([\wа-яёА-ЯЁ-]+)');
  static final RegExp _time =
      RegExp('(?:^|\\s)в\\s(\\d{1,2})(?::(\\d{2}))?\\s?(утра|вечера|дня)?');
  static final RegExp _dateDots =
      RegExp(r'\b(\d{1,2})\.(\d{1,2})(?:\.(\d{4}))?\b');
  static final RegExp _inDays =
      RegExp('через\\s+(\\d+)\\s*(дн|день|дня|дней|нед|неделю|недели)');
  static final RegExp _weekday = RegExp(
      'в\\s(понедельник|вторник|среду|четверг|пятницу|субботу|воскресенье)');

  static const Map<String, int> _weekdayByName = {
    'понедельник': 1,
    'вторник': 2,
    'среду': 3,
    'четверг': 4,
    'пятницу': 5,
    'субботу': 6,
    'воскресенье': 7,
  };

  static const Map<String, int> _weekdayShortByName = {
    'пн': 1,
    'пон': 1,
    'вт': 2,
    'втр': 2,
    'ср': 3,
    'срд': 3,
    'чт': 4,
    'чтв': 4,
    'пт': 5,
    'птн': 5,
    'сб': 6,
    'суб': 6,
    'вс': 7,
    'воск': 7,
  };

  ParsedInput parse(String input, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    var text = input.trim();
    if (text.isEmpty) return const ParsedInput(title: '');

    final tags = <String>{};
    String? projectName;
    var priority = TaskPriority.none;
    DateTime? due;
    int? remindMinute;
    Recurrence? recurrence;

    for (final m in _tag.allMatches(text).toList()) {
      tags.add(m.group(1)!.toLowerCase());
      text = text.replaceRange(m.start, m.end, '');
    }
    final pm = _project.firstMatch(text);
    if (pm != null) {
      projectName = pm.group(1)!.toLowerCase();
      text = text.replaceRange(pm.start, pm.end, '');
    }

    if (text.contains('!!!') || text.contains('!!')) {
      priority = TaskPriority.high;
      text = text.replaceAll(RegExp('!{2,3}'), '');
    } else if (RegExp('!важно|!важная|!срочно', caseSensitive: false)
        .hasMatch(text)) {
      priority = TaskPriority.high;
      text = text.replaceAll(
          RegExp('!важно|!важная|!срочно', caseSensitive: false), '');
    } else if (text.contains('!')) {
      priority = TaskPriority.medium;
      text = text.replaceFirst('!', '');
    }

    final recMatch = _parseRecurrence(text);
    if (recMatch != null) {
      recurrence = recMatch.recurrence;
      text = text.replaceRange(recMatch.start, recMatch.end, '');
    }

    final inMatch = _inDays.firstMatch(text.toLowerCase());
    if (inMatch != null) {
      final n = int.parse(inMatch.group(1)!);
      final unit = inMatch.group(2)!;
      due = addDays(startOfDay(ref), unit.startsWith('нед') ? n * 7 : n);
      text = text.replaceRange(inMatch.start, inMatch.end, '');
    }

    if (due == null) {
      final wm = _weekday.firstMatch(text.toLowerCase());
      if (wm != null) {
        final target = _weekdayByName[wm.group(1)!]!;
        var diff = (target - isoWeekday(ref)) % 7;
        if (diff == 0) diff = 7;
        due = addDays(startOfDay(ref), diff);
        text = text.replaceRange(wm.start, wm.end, '');
      }
    }

    if (due == null) {
      final dm = _dateDots.firstMatch(text);
      if (dm != null) {
        final d = int.parse(dm.group(1)!);
        final mo = int.parse(dm.group(2)!);
        final y = dm.group(3) != null ? int.parse(dm.group(3)!) : ref.year;
        if (d >= 1 && d <= 31 && mo >= 1 && mo <= 12) {
          var candidate = DateTime(y, mo, d);
          if (dm.group(3) == null && candidate.isBefore(startOfDay(ref))) {
            candidate = DateTime(y + 1, mo, d);
          }
          due = candidate;
          text = text.replaceRange(dm.start, dm.end, '');
        }
      }
    }

    if (due == null) {
      final lower = text.toLowerCase();
      if (lower.contains('послезавтра')) {
        due = addDays(startOfDay(ref), 2);
        text = _removeWord(text, 'послезавтра');
      } else if (lower.contains('завтра')) {
        due = addDays(startOfDay(ref), 1);
        text = _removeWord(text, 'завтра');
      } else if (lower.contains('сегодня')) {
        due = startOfDay(ref);
        text = _removeWord(text, 'сегодня');
      }
    }

    final tm = _time.firstMatch(text.toLowerCase());
    if (tm != null) {
      var h = int.parse(tm.group(1)!);
      final min = tm.group(2) != null ? int.parse(tm.group(2)!) : 0;
      final part = tm.group(3);
      if ((part == 'вечера' || part == 'дня') && h < 12) h += 12;
      if (h >= 0 && h <= 23 && min >= 0 && min <= 59) {
        remindMinute = h * 60 + min;
        if (due == null) due = startOfDay(ref);
        text = text.replaceRange(tm.start, tm.end, '');
      }
    }

    final title = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return ParsedInput(
      title: title,
      dueDate: due == null ? null : dateKey(due),
      remindAtMinute: remindMinute,
      priority: priority,
      tags: tags,
      projectName: projectName,
      recurrence: recurrence,
    );
  }

  String _removeWord(String text, String word) {
    return text.replaceAll(RegExp(word, caseSensitive: false), '');
  }

  ({int start, int end, Recurrence recurrence})? _parseRecurrence(String text) {
    final simple = <String, Recurrence>{
      'каждый день': const Recurrence(freq: RecurrenceFreq.daily),
      'каждодневно': const Recurrence(freq: RecurrenceFreq.daily),
      'ежедневно': const Recurrence(freq: RecurrenceFreq.daily),
      'каждую неделю': const Recurrence(freq: RecurrenceFreq.weekly),
      'еженедельно': const Recurrence(freq: RecurrenceFreq.weekly),
      'каждый месяц': const Recurrence(freq: RecurrenceFreq.monthly),
      'ежемесячно': const Recurrence(freq: RecurrenceFreq.monthly),
      'каждый год': const Recurrence(freq: RecurrenceFreq.yearly),
      'ежегодно': const Recurrence(freq: RecurrenceFreq.yearly),
    };
    for (final entry in simple.entries) {
      final idx = text.toLowerCase().indexOf(entry.key);
      if (idx >= 0) {
        return (
          start: idx,
          end: idx + entry.key.length,
          recurrence: entry.value,
        );
      }
    }

    final m = RegExp('(?:каждый|по)\\s+((?:[а-яё]{2,3}[,\\s]*)+)',
            caseSensitive: false)
        .firstMatch(text.toLowerCase());
    if (m != null) {
      final tokens = m
          .group(1)!
          .split(RegExp(r'[,\s]+'))
          .where((t) => t.isNotEmpty)
          .toList();
      final days = <int>{};
      var ok = tokens.isNotEmpty;
      for (final t in tokens) {
        final wd = _weekdayShortByName[t];
        if (wd == null) {
          ok = false;
          break;
        }
        days.add(wd);
      }
      if (ok) {
        return (
          start: m.start,
          end: m.end,
          recurrence: Recurrence(freq: RecurrenceFreq.weekly, weekdays: days),
        );
      }
    }
    return null;
  }
}
