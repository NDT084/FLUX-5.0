import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../models/user.dart' as app_user;

class SupabaseChatService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Créer ou récupérer une conversation
  Future<Conversation> createOrGetConversation(
    String user1Id,
    String user2Id,
  ) async {
    try {
      // Cherche si la conversation existe déjà
      var response = await _supabase
          .from('conversations')
          .select()
          .or(
            'and(user1_id.eq.$user1Id,user2_id.eq.$user2Id),and(user1_id.eq.$user2Id,user2_id.eq.$user1Id)',
          )
          .maybeSingle();

      if (response != null) {
        return Conversation.fromJson(response);
      }

      // Sinon, crée une nouvelle conversation
      response = await _supabase
          .from('conversations')
          .insert({
            'user1_id': user1Id,
            'user2_id': user2Id,
            'last_message_at': DateTime.now().toIso8601String(), // ← CORRIGÉ
          })
          .select()
          .single();

      return Conversation.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create conversation: $e');
    }
  }

  // Récupère toutes les conversations d'un utilisateur
  Future<List<Conversation>> getConversations(String userId) async {
    try {
      final response = await _supabase
          .from('conversations')
          .select()
          .or('user1_id.eq.$userId,user2_id.eq.$userId')
          .order('last_message_at', ascending: false);

      return (response as List)
          .map((conv) => Conversation.fromJson(conv))
          .toList();
    } catch (e) {
      throw Exception('Failed to load conversations: $e');
    }
  }

  Future<void> deleteMessage(String messageId) async {
    try {
      await _supabase.from('messages').delete().eq('id', messageId);
    } catch (e) {
      throw Exception('Failed to delete message: $e');
    }
  }

  // Récupère les messages d'une conversation
  Future<List<Message>> getMessages(String conversationId) async {
    try {
      final response = await _supabase
          .from('messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);

      return (response as List).map((msg) => Message.fromJson(msg)).toList();
    } catch (e) {
      throw Exception('Failed to load messages: $e');
    }
  }

  // Envoie un message
  Future<Message> sendMessage({
    required String conversationId,
    required String senderId,
    required String content,
  }) async {
    try {
      final response = await _supabase
          .from('messages')
          .insert({
            'conversation_id': conversationId,
            'sender_id': senderId,
            'content': content,
          })
          .select()
          .single();

      return Message.fromJson(response);
    } catch (e) {
      throw Exception('Failed to send message: $e');
    }
  }

  // Écoute les nouveaux messages (Realtime)
  Stream<Message> subscribeToMessages(String conversationId) {
    return _supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .map((data) {
          if (data.isNotEmpty) {
            return Message.fromJson(data.last);
          }
          throw Exception('No message');
        });
  }

  // Récupère un utilisateur par ID
  Future<app_user.User?> getUserById(String userId) async {
    try {
      final response = await _supabase
          .from('users')
          .select()
          .eq('id', userId)
          .single();

      return app_user.User.fromJson(response);
    } catch (e) {
      return null;
    }
  }

  // Supprime une conversation et tous ses messages
  Future<void> deleteConversation(String conversationId) async {
    try {
      await _supabase.from('conversations').delete().eq('id', conversationId);
    } catch (e) {
      throw Exception('Failed to delete conversation: $e');
    }
  }

  // Marque tous les messages d'une conversation comme lus
  Future<void> markMessagesAsRead(String conversationId, String userId) async {
    try {
      await _supabase
          .from('messages')
          .update({'read_at': DateTime.now().toIso8601String()})
          .eq('conversation_id', conversationId)
          .neq('sender_id', userId)
          .isFilter('read_at', null);
    } catch (e) {
      throw Exception('Failed to mark messages as read: $e');
    }
  }

  // Crée une nouvelle conversation entre deux utilisateurs
  Future<Conversation> createConversation(
    String userId1,
    String userId2,
  ) async {
    try {
      // Vérifie si une conversation existe déjà
      final existing = await _supabase
          .from('conversations')
          .select()
          .or(
            'and(user1_id.eq.$userId1,user2_id.eq.$userId2),and(user1_id.eq.$userId2,user2_id.eq.$userId1)',
          )
          .maybeSingle();

      if (existing != null) {
        return Conversation.fromJson(existing);
      }

      // Crée une nouvelle conversation
      final response = await _supabase
          .from('conversations')
          .insert({
            'user1_id': userId1,
            'user2_id': userId2,
            'last_message_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      return Conversation.fromJson(response);
    } catch (e) {
      debugPrint('Error creating conversation: $e');
      rethrow;
    }
  }

  // Récupère tous les utilisateurs
  Future<List<app_user.User>> getAllUsers() async {
    try {
      final response = await _supabase.from('users').select().order('username');

      return (response as List)
          .map((user) => app_user.User.fromJson(user))
          .toList();
    } catch (e) {
      throw Exception('Failed to load users: $e');
    }
  }
}
