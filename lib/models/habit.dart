import 'date_utils.dart';

/// Привычка — повторяющееся действие с расписанием по дням недели.
class Habit {
  final String id;
  final String name;
  final String emoji;
  final int colorValue;

  /// Дни недели ISO (1=пн … 7=вс), в которые привычка запланирована.
  /// Пусто = каждый день.
  final Set<int> weekdays;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Habit({
    required this.id,
    required this.name,
    this.emoji = '✅',
    this.colorValue = 0x2FA96E,
    this.weekdays = const {},
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  bool scheduledOn(DateTime day) =>
      weekdays.isEmpty || weekdays.contains(isoWeekday(day));

  Habit copyWith({
    String? name,
    String? emoji,
    int? colorValue,
    Set<int>? weekdays,
    bool? archived,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      emoji: emoji ?? this.emoji,
      colorValue: colorValue ?? this.colorValue,
      weekdays: weekdays ?? this.weekdays,
      archived: archived ?? this.archived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'colorValue': colorValue,
        'weekdays': weekdays.toList()..sort(),
        'archived': archived,
        'createdAt': momentToJson(createdAt),
        'updatedAt': momentToJson(updatedAt),
        if (deletedAt != null) 'deletedAt': momentToJson(deletedAt!),
      };

  static Habit fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('habit: missing id');
    }
    final name = json['name'];
    final colorRaw = json['colorValue'];
    final weekdaysRaw = json['weekdays'];
    return Habit(
      id: id,
      name: name is String && name.isNotEmpty ? name : '(без названия)',
      emoji: json['emoji'] is String && (json['emoji'] as String).isNotEmpty
          ? json['emoji'] as String
          : '✅',
      colorValue: colorRaw is int ? colorRaw : 0x2FA96E,
      weekdays: <int>{
        if (weekdaysRaw is List)
          for (final w in weekdaysRaw)
            if (w is int && w >= 1 && w <= 7) w,
      },
      archived: json['archived'] == true,
      createdAt: json['createdAt'] is String
          ? momentFromJson(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] is String
          ? momentFromJson(json['updatedAt'] as String)
          : DateTime.now(),
      deletedAt: json['deletedAt'] is String
          ? momentFromJson(json['deletedAt'] as String)
          : null,
    );
  }
}

/// Отметка выполнения привычки за конкретный день.
class HabitEntry {
  final String habitId;

  /// `yyyy-MM-dd`.
  final String date;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const HabitEntry({
    required this.habitId,
    required this.date,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  String get key => '$habitId@$date';

  HabitEntry copyWith({
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return HabitEntry(
      habitId: habitId,
      date: date,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toJson() => {
        'habitId': habitId,
        'date': date,
        'updatedAt': momentToJson(updatedAt),
        if (deletedAt != null) 'deletedAt': momentToJson(deletedAt!),
      };

  static HabitEntry fromJson(Map<String, Object?> json) {
    final habitId = json['habitId'];
    final date = json['date'];
    if (habitId is! String ||
        habitId.isEmpty ||
        date is! String ||
        date.isEmpty) {
      throw const FormatException('habitEntry: missing habitId/date');
    }
    return HabitEntry(
      habitId: habitId,
      date: date,
      updatedAt: json['updatedAt'] is String
          ? momentFromJson(json['updatedAt'] as String)
          : DateTime.now(),
      deletedAt: json['deletedAt'] is String
          ? momentFromJson(json['deletedAt'] as String)
          : null,
    );
  }
}
