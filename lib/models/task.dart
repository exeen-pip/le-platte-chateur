import 'date_utils.dart';
import 'recurrence.dart';

enum TaskPriority { none, low, medium, high }

enum TaskStatus { active, done }

/// Задача.
class Task {
  final String id;
  final String title;
  final String notes;

  /// Календарная дата срока `yyyy-MM-dd` или null.
  final String? dueDate;

  /// Время напоминания в минутах от полуночи (0–1439) или null.
  final int? remindAtMinute;

  final String? projectId;

  /// Родительская задача, если это подзадача.
  final String? parentId;

  /// Цель, к которой привязана задача (для автоматического прогресса цели).
  final String? goalId;

  final Recurrence? recurrence;

  final TaskPriority priority;
  final Set<String> tags;
  final TaskStatus status;
  final DateTime? doneAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Порядок сортировки внутри списка (меньше — выше).
  final int order;

  const Task({
    required this.id,
    required this.title,
    this.notes = '',
    this.dueDate,
    this.remindAtMinute,
    this.projectId,
    this.parentId,
    this.goalId,
    this.recurrence,
    this.priority = TaskPriority.none,
    this.tags = const {},
    this.status = TaskStatus.active,
    this.doneAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.order = 0,
  });

  bool get isDone => status == TaskStatus.done;
  bool get isDeleted => deletedAt != null;
  bool get isInbox => projectId == null;

  /// Локальная полночь дня срока (или null).
  DateTime? get dueDateTime {
    final key = dueDate;
    if (key == null) return null;
    try {
      return parseDateKey(key);
    } on FormatException {
      return null;
    }
  }

  Task copyWith({
    String? title,
    String? notes,
    String? dueDate,
    bool clearDueDate = false,
    int? remindAtMinute,
    bool clearRemindAt = false,
    String? projectId,
    bool clearProject = false,
    String? parentId,
    bool clearParent = false,
    String? goalId,
    bool clearGoal = false,
    Recurrence? recurrence,
    bool clearRecurrence = false,
    TaskPriority? priority,
    Set<String>? tags,
    TaskStatus? status,
    DateTime? doneAt,
    bool clearDoneAt = false,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    int? order,
  }) {
    return Task(
      id: id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      remindAtMinute:
          clearRemindAt ? null : (remindAtMinute ?? this.remindAtMinute),
      projectId: clearProject ? null : (projectId ?? this.projectId),
      parentId: clearParent ? null : (parentId ?? this.parentId),
      goalId: clearGoal ? null : (goalId ?? this.goalId),
      recurrence:
          clearRecurrence ? null : (recurrence ?? this.recurrence),
      priority: priority ?? this.priority,
      tags: tags ?? this.tags,
      status: status ?? this.status,
      doneAt: clearDoneAt ? null : (doneAt ?? this.doneAt),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      order: order ?? this.order,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        if (dueDate != null) 'dueDate': dueDate,
        if (remindAtMinute != null) 'remindAtMinute': remindAtMinute,
        if (projectId != null) 'projectId': projectId,
        if (parentId != null) 'parentId': parentId,
        if (goalId != null) 'goalId': goalId,
        if (recurrence != null) 'recurrence': recurrence!.toJson(),
        'priority': priority.index,
        'tags': tags.toList()..sort(),
        'status': status.name,
        if (doneAt != null) 'doneAt': momentToJson(doneAt!),
        'createdAt': momentToJson(createdAt),
        'updatedAt': momentToJson(updatedAt),
        if (deletedAt != null) 'deletedAt': momentToJson(deletedAt!),
        'order': order,
      };

  static Task fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('task: missing id');
    }
    final title = json['title'];
    final recRaw = json['recurrence'];
    final statusRaw = json['status'];
    final priorityRaw = json['priority'];
    final tagsRaw = json['tags'];
    return Task(
      id: id,
      title: title is String && title.isNotEmpty ? title : '(без названия)',
      notes: json['notes'] is String ? json['notes'] as String : '',
      dueDate: json['dueDate'] is String ? json['dueDate'] as String : null,
      remindAtMinute:
          json['remindAtMinute'] is int ? json['remindAtMinute'] as int : null,
      projectId:
          json['projectId'] is String ? json['projectId'] as String : null,
      parentId:
          json['parentId'] is String ? json['parentId'] as String : null,
      goalId: json['goalId'] is String ? json['goalId'] as String : null,
      recurrence:
          recRaw is Map ? Recurrence.fromJson(recRaw.cast<String, Object?>()) : null,
      priority:
          priorityRaw is int && priorityRaw >= 0 && priorityRaw < TaskPriority.values.length
              ? TaskPriority.values[priorityRaw]
              : TaskPriority.none,
      tags: <String>{
        if (tagsRaw is List)
          for (final t in tagsRaw)
            if (t is String && t.isNotEmpty) t,
      },
      status: statusRaw == 'done' ? TaskStatus.done : TaskStatus.active,
      doneAt:
          json['doneAt'] is String ? momentFromJson(json['doneAt'] as String) : null,
      createdAt: json['createdAt'] is String
          ? momentFromJson(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] is String
          ? momentFromJson(json['updatedAt'] as String)
          : DateTime.now(),
      deletedAt: json['deletedAt'] is String
          ? momentFromJson(json['deletedAt'] as String)
          : null,
      order: json['order'] is int ? json['order'] as int : 0,
    );
  }
}
