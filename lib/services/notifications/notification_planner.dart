import '../../models/date_utils.dart';
import '../../models/habit.dart';
import '../../models/task.dart';

/// Чистая логика расчёта моментов уведомлений — без плагинов, легко тестируется.

/// Момент напоминания для задачи (дата срока + время напоминания),
/// либо null, если напоминание не нужно (прошло, задача готова или удалена).
DateTime? reminderMomentFor(Task task, {DateTime? now}) {
  if (task.isDeleted || task.isDone) return null;
  final due = task.dueDate;
  final minute = task.remindAtMinute;
  if (due == null || minute == null) return null;
  final DateTime day;
  try {
    day = parseDateKey(due);
  } on FormatException {
    return null;
  }
  final moment =
      DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);
  if (!moment.isAfter(now ?? DateTime.now())) return null;
  return moment;
}

/// Стабильный id уведомления для задачи (не пересекается с дайджестом 4242).
int notificationIdFor(String taskId) {
  var h = taskId.hashCode & 0x7fffffff;
  if (h == digestNotificationId) h = 1;
  return h;
}

const digestNotificationId = 4242;

/// Ближайший момент ежедневного дайджеста в [minute] минут от полуночи.
DateTime digestMomentFor(int minute, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  var moment = DateTime(ref.year, ref.month, ref.day, minute ~/ 60, minute % 60);
  if (!moment.isAfter(ref)) {
    moment = moment.add(const Duration(days: 1));
  }
  return moment;
}

/// Текст утреннего оповещения: список дел на сегодня (задачи + привычки).
String digestBodyFor(
  Iterable<Task> tasks,
  Iterable<Habit> habits,
  DateTime now, {
  int maxLines = 6,
}) {
  final lines = <String>[
    for (final t in tasks)
      if (!t.isDeleted && !t.isDone && t.parentId == null && t.dueDate == dateKey(now))
        '☐ ${t.title}',
    for (final h in habits)
      if (!h.isDeleted && !h.archived && h.scheduledOn(now)) '${h.emoji} ${h.name}',
  ];
  if (lines.isEmpty) return 'Дел на сегодня нет — можно отдыхать 🐈';
  final shown = lines.take(maxLines).toList();
  if (lines.length > maxLines) {
    shown.add('… и ещё ${lines.length - maxLines}');
  }
  return shown.join('\n');
}
