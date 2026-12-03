/// Хелперы для работы с датами и их строковым представлением.
///
/// Даты в модели хранятся как «локальная календарная дата» в формате
/// ISO `yyyy-MM-dd` (без времени и зоны), чтобы задача «сегодня» оставалась
/// «сегодняшней» при синхронизации между устройствами в разных зонах.
library;

const List<String> monthNamesGen = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

const List<String> monthNamesNom = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];

const List<String> weekdayShort = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

/// DateTime -> `yyyy-MM-dd` (локальная дата).
String dateKey(DateTime dt) {
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '${dt.year}-$m-$d';
}

/// `yyyy-MM-dd` -> DateTime (полночь, локальная зона). Бросает FormatException.
DateTime parseDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) throw FormatException('bad date key: $key');
  final y = int.parse(parts[0]);
  final m = int.parse(parts[1]);
  final d = int.parse(parts[2]);
  if (m < 1 || m > 12 || d < 1 || d > 31) {
    throw FormatException('bad date key: $key');
  }
  final dt = DateTime(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) {
    throw FormatException('bad date key: $key');
  }
  return dt;
}

/// Момент времени -> ISO-8601 строка (UTC) для полей createdAt/updatedAt.
String momentToJson(DateTime dt) => dt.toUtc().toIso8601String();

/// ISO-8601 строка -> DateTime.
DateTime momentFromJson(String s) => DateTime.parse(s).toLocal();

DateTime startOfDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

DateTime addDays(DateTime dt, int days) => DateTime(dt.year, dt.month, dt.day + days);

/// ISO weekday: 1 = понедельник … 7 = воскресенье.
int isoWeekday(DateTime dt) {
  final wd = dt.weekday; // Dart: 1 = Monday … 7 = Sunday
  return wd;
}

/// Начало недели (понедельник).
DateTime startOfWeek(DateTime dt) => addDays(dt, -(isoWeekday(dt) - 1));

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int dayDifference(DateTime a, DateTime b) =>
    startOfDay(b).difference(startOfDay(a)).inDays;

/// Человекочитаемая дата: «сегодня», «завтра», «3 мая», «3 мая 2026».
String humanDate(DateTime? dt, {DateTime? now}) {
  if (dt == null) return '';
  final ref = now ?? DateTime.now();
  final diff = dayDifference(ref, dt);
  if (diff == 0) return 'сегодня';
  if (diff == 1) return 'завтра';
  if (diff == 2) return 'послезавтра';
  if (diff == -1) return 'вчера';
  final base = '${dt.day} ${monthNamesGen[dt.month - 1]}';
  if (dt.year == ref.year) return base;
  return '$base ${dt.year}';
}

/// Человекочитаемое время `HH:mm`.
String humanTime(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}
