class StudySession {
  final String id;
  final String conversationId;
  final String subject;
  final int durationMinutes;
  final int breakMinutes;
  final DateTime startedAt;
  final DateTime? endedAt;
  final List<String> participants;
  final int totalStudyTime; // en secondes

  StudySession({
    required this.id,
    required this.conversationId,
    required this.subject,
    this.durationMinutes = 25,
    this.breakMinutes = 5,
    required this.startedAt,
    this.endedAt,
    required this.participants,
    this.totalStudyTime = 0,
  });

  factory StudySession.fromJson(Map<String, dynamic> json) {
    return StudySession(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      subject: json['subject'] as String,
      durationMinutes: json['duration_minutes'] as int? ?? 25,
      breakMinutes: json['break_minutes'] as int? ?? 5,
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: json['ended_at'] != null
          ? DateTime.parse(json['ended_at'] as String)
          : null,
      participants: List<String>.from(json['participants'] ?? []),
      totalStudyTime: json['total_study_time'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'conversation_id': conversationId,
      'subject': subject,
      'duration_minutes': durationMinutes,
      'break_minutes': breakMinutes,
      'started_at': startedAt.toIso8601String(),
      'ended_at': endedAt?.toIso8601String(),
      'participants': participants,
      'total_study_time': totalStudyTime,
    };
  }

  bool get isActive => endedAt == null;

  // Temps restant en secondes
  int getRemainingSeconds(int currentElapsed) {
    return (durationMinutes * 60) - currentElapsed;
  }
}
