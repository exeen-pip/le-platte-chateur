import 'date_utils.dart';

/// Проект — контейнер задач с цветом.
class Project {
  final String id;
  final String name;
  final String emoji;

  /// Цвет как 0xRRGGBB (без альфы), чтобы модель не зависела от Flutter.
  final int colorValue;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const Project({
    required this.id,
    required this.name,
    this.emoji = '📁',
    this.colorValue = 0x4F6BED,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  Project copyWith({
    String? name,
    String? emoji,
    int? colorValue,
    bool? archived,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      emoji: emoji ?? this.emoji,
      colorValue: colorValue ?? this.colorValue,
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
        'archived': archived,
        'createdAt': momentToJson(createdAt),
        'updatedAt': momentToJson(updatedAt),
        if (deletedAt != null) 'deletedAt': momentToJson(deletedAt!),
      };

  static Project fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('project: missing id');
    }
    final name = json['name'];
    final colorRaw = json['colorValue'];
    return Project(
      id: id,
      name: name is String && name.isNotEmpty ? name : '(без названия)',
      emoji: json['emoji'] is String && (json['emoji'] as String).isNotEmpty
          ? json['emoji'] as String
          : '📁',
      colorValue: colorRaw is int ? colorRaw : 0x4F6BED,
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
