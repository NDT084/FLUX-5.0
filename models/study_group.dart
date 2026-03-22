class StudyGroup {
  final String id;
  final String name;
  final String subject;
  final String? description;
  final String createdBy;
  final int memberCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  StudyGroup({
    required this.id,
    required this.name,
    required this.subject,
    this.description,
    required this.createdBy,
    this.memberCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory StudyGroup.fromJson(Map<String, dynamic> json) {
    return StudyGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      subject: json['subject'] as String,
      description: json['description'] as String?,
      createdBy: json['created_by'] as String,
      memberCount: json['member_count'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'subject': subject,
      'description': description,
      'created_by': createdBy,
      'member_count': memberCount,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
