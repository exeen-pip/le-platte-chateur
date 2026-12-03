import 'date_utils.dart';

/// Цель с дедлайном и ручным прогрессом (0–100).
class Goal {
  final String id;
  final String title;
  final String description;
  final String? dueDate;
  final int progress;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Goal({
    required this.id,
    required this.title,
    this.description = '',
    this.dueDate,
    this.progress = 0,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  /// Локальная полночь дня дедлайна (или null).
  DateTime? get dueDateTime {
    final key = dueDate;
    if (key == null) return null;
    try {
      return parseDateKey(key);
    } on FormatException {
      return null;
    }
  }

  Goal copyWith({
    String? title,
    String? description,
    String? dueDate,
    bool clearDueDate = false,
    int? progress,
    bool? archived,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Goal(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      progress: progress ?? this.progress,
      archived: archived ?? this.archived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        if (dueDate != null) 'dueDate': dueDate,
        'progress': progress,
        'archived': archived,
        'createdAt': momentToJson(createdAt),
        'updatedAt': momentToJson(updatedAt),
        if (deletedAt != null) 'deletedAt': momentToJson(deletedAt!),
      };

  static Goal fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('goal: missing id');
    }
    final title = json['title'];
    final progressRaw = json['progress'];
    return Goal(
      id: id,
      title: title is String && title.isNotEmpty ? title : '(без названия)',
      description:
          json['description'] is String ? json['description'] as String : '',
      dueDate: json['dueDate'] is String ? json['dueDate'] as String : null,
      progress: progressRaw is int ? progressRaw.clamp(0, 100) : 0,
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

/// Заметка с закреплением.
class Note {
  final String id;
  final String title;
  final String body;
  final bool pinned;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Note({
    required this.id,
    required this.title,
    this.body = '',
    this.pinned = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  Note copyWith({
    String? title,
    String? body,
    bool? pinned,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      pinned: pinned ?? this.pinned,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'pinned': pinned,
        'createdAt': momentToJson(createdAt),
        'updatedAt': momentToJson(updatedAt),
        if (deletedAt != null) 'deletedAt': momentToJson(deletedAt!),
      };

  static Note fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('note: missing id');
    }
    final title = json['title'];
    return Note(
      id: id,
      title: title is String && title.isNotEmpty ? title : '(без названия)',
      body: json['body'] is String ? json['body'] as String : '',
      pinned: json['pinned'] == true,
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
