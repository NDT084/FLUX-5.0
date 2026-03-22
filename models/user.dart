class User {
  final String id;
  final String username;
  final String email;
  final String? phoneNumber;
  final bool isOnline;
  final DateTime? lastSeen;
  final DateTime? createdAt; // ← AJOUTE

  User({
    required this.id,
    required this.username,
    required this.email,
    this.phoneNumber,
    this.isOnline = false,
    this.lastSeen,
    this.createdAt, // ← AJOUTE
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      username: json['username'] as String,
      email: json['email'] as String,
      phoneNumber: json['phone_number'] as String?,
      isOnline: json['is_online'] as bool? ?? false,
      lastSeen: json['last_seen'] != null
          ? DateTime.parse(json['last_seen'] as String)
          : null,
      createdAt:
          json['created_at'] !=
              null // ← AJOUTE
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'phone_number': phoneNumber,
      'is_online': isOnline,
      'last_seen': lastSeen?.toIso8601String(),
      'created_at': createdAt?.toIso8601String(), // ← AJOUTE
    };
  }
}
