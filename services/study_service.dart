import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/study_session.dart';

class StudyService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Créer une nouvelle session d'étude
  Future<StudySession> createSession({
    required String conversationId,
    required String subject,
    required List<String> participants,
    int durationMinutes = 25,
    int breakMinutes = 5,
  }) async {
    try {
      final response = await _supabase
          .from('study_sessions')
          .insert({
            'conversation_id': conversationId,
            'subject': subject,
            'duration_minutes': durationMinutes,
            'break_minutes': breakMinutes,
            'participants': participants,
            'started_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      return StudySession.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create study session: $e');
    }
  }

  // Récupérer la session active d'une conversation
  Future<StudySession?> getActiveSession(String conversationId) async {
    try {
      final response = await _supabase
          .from('study_sessions')
          .select()
          .eq('conversation_id', conversationId)
          .isFilter('ended_at', null)
          .order('started_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response == null) return null;
      return StudySession.fromJson(response);
    } catch (e) {
      throw Exception('Failed to get active session: $e');
    }
  }

  // Terminer une session
  Future<void> endSession(String sessionId, int totalStudyTime) async {
    try {
      await _supabase
          .from('study_sessions')
          .update({
            'ended_at': DateTime.now().toIso8601String(),
            'total_study_time': totalStudyTime,
          })
          .eq('id', sessionId);
    } catch (e) {
      throw Exception('Failed to end session: $e');
    }
  }

  // Récupérer toutes les sessions d'un utilisateur
  Future<List<StudySession>> getUserSessions(String userId) async {
    try {
      final response = await _supabase
          .from('study_sessions')
          .select()
          .contains('participants', [userId])
          .order('started_at', ascending: false)
          .limit(50);

      return (response as List)
          .map((json) => StudySession.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to get user sessions: $e');
    }
  }

  // Statistiques utilisateur
  Future<Map<String, dynamic>> getUserStats(String userId) async {
    try {
      final sessions = await getUserSessions(userId);

      final totalTime = sessions.fold<int>(
        0,
        (sum, session) => sum + session.totalStudyTime,
      );

      final sessionsCount = sessions.length;
      final completedSessions = sessions.where((s) => !s.isActive).length;

      return {
        'total_time_seconds': totalTime,
        'total_time_hours': (totalTime / 3600).toStringAsFixed(1),
        'sessions_count': sessionsCount,
        'completed_sessions': completedSessions,
      };
    } catch (e) {
      throw Exception('Failed to get user stats: $e');
    }
  }
}
