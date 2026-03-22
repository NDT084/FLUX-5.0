class Conversation {
  final String id;
  final String user1Id;
  final String user2Id;
  final DateTime createdAt;
  DateTime lastMessageAt;

  String? otherUserName;
  String? otherUserEmail;
  bool? otherUserIsOnline;
  String? lastMessageContent;
  String? lastMessageSenderId;

  Conversation({
    required this.id,
    required this.user1Id,
    required this.user2Id,
    required this.createdAt,
    required this.lastMessageAt,
    this.otherUserName,
    this.otherUserEmail,
    this.otherUserIsOnline,
    this.lastMessageContent,
    this.lastMessageSenderId,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'],
      user1Id: json['user1_id'],
      user2Id: json['user2_id'],
      createdAt: DateTime.parse(json['created_at']),
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.parse(json['last_message_at'])
          : DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user1_id': user1Id,
      'user2_id': user2Id,
      'created_at': createdAt.toIso8601String(),
      'last_message_at': lastMessageAt.toIso8601String(),
    };
  }
}
