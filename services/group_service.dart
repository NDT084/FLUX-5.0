import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/study_group.dart';
import '../models/group_member.dart';
import '../models/group_message.dart';

class GroupService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Créer un groupe
  Future<StudyGroup> createGroup({
    required String name,
    required String subject,
    String? description,
    required String createdBy,
  }) async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) throw Exception('Non authentifié');

      final groupResponse = await _supabase
          .from('study_groups')
          .insert({
            'name': name,
            'subject': subject,
            'description': description,
            'created_by': currentUserId, // ← auth.uid() directement
          })
          .select()
          .single();

      final group = StudyGroup.fromJson(groupResponse);

      // Ajouter le créateur comme admin
      await _supabase.from('group_members').insert({
        'group_id': group.id,
        'user_id': currentUserId, // ← auth.uid() directement
        'role': 'admin',
      });

      return group;
    } catch (e) {
      throw Exception('Failed to create group: $e');
    }
  }

  // Récupérer tous les groupes de l'utilisateur
  Future<List<StudyGroup>> getUserGroups(String userId) async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) return [];

      final response = await _supabase
          .from('group_members')
          .select('group_id')
          .eq('user_id', currentUserId);

      final groupIds = (response as List)
          .map((e) => e['group_id'] as String)
          .toList();

      if (groupIds.isEmpty) return [];

      final groupsResponse = await _supabase
          .from('study_groups')
          .select()
          .inFilter('id', groupIds)
          .order('updated_at', ascending: false);

      return (groupsResponse as List)
          .map((json) => StudyGroup.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to get user groups: $e');
    }
  }

  // Rechercher des groupes publics
  Future<List<StudyGroup>> searchGroups(String query) async {
    try {
      final response = await _supabase
          .from('study_groups')
          .select()
          .or('name.ilike.%$query%,subject.ilike.%$query%')
          .order('member_count', ascending: false)
          .limit(20);

      return (response as List)
          .map((json) => StudyGroup.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to search groups: $e');
    }
  }

  // Rejoindre un groupe
  Future<void> joinGroup(String groupId, String userId) async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) throw Exception('Non authentifié');

      await _supabase.from('group_members').insert({
        'group_id': groupId,
        'user_id': currentUserId,
        'role': 'member',
      });
    } catch (e) {
      // On vérifie si l'erreur contient le code de doublon (23505)
      if (e.toString().contains('23505')) {
        print(
          'ℹ️ L\'utilisateur est déjà dans le groupe, on ignore l\'erreur.',
        );
        return; // On sort proprement sans lever d'exception
      }

      // Pour toutes les autres erreurs (réseau, RLS, etc.), on lance l'exception
      throw Exception('Failed to join group: $e');
    }
  }

  // Quitter un groupe
  Future<void> leaveGroup(String groupId, String userId) async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) throw Exception('Non authentifié');

      await _supabase
          .from('group_members')
          .delete()
          .eq('group_id', groupId)
          .eq('user_id', currentUserId); // ← auth.uid() directement
    } catch (e) {
      throw Exception('Failed to leave group: $e');
    }
  }

  // Récupérer les membres d'un groupe
  Future<List<GroupMember>> getGroupMembers(String groupId) async {
    try {
      final response = await _supabase
          .from('group_members')
          .select()
          .eq('group_id', groupId)
          .order('joined_at', ascending: true);

      final members = (response as List)
          .map((json) => GroupMember.fromJson(json))
          .toList();

      for (var member in members) {
        try {
          final userResponse = await _supabase
              .from('users')
              .select('username')
              .eq('id', member.userId)
              .single();
          member.username = userResponse['username'] as String;
        } catch (e) {
          member.username = 'Utilisateur';
        }
      }

      return members;
    } catch (e) {
      throw Exception('Failed to get group members: $e');
    }
  }

  // Envoyer un message de groupe
  Future<GroupMessage> sendGroupMessage({
    required String groupId,
    required String senderId,
    required String content,
  }) async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) throw Exception('Non authentifié');

      final response = await _supabase
          .from('group_messages')
          .insert({
            'group_id': groupId,
            'sender_id': currentUserId, // ← auth.uid() directement
            'content': content,
          })
          .select()
          .single();

      // Mettre à jour updated_at du groupe
      await _supabase
          .from('study_groups')
          .update({'updated_at': DateTime.now().toIso8601String()})
          .eq('id', groupId);

      return GroupMessage.fromJson(response);
    } catch (e) {
      throw Exception('Failed to send group message: $e');
    }
  }

  // Récupérer les messages d'un groupe
  Future<List<GroupMessage>> getGroupMessages(
    String groupId, {
    int limit = 100,
  }) async {
    try {
      final response = await _supabase
          .from('group_messages')
          .select()
          .eq('group_id', groupId)
          .order('created_at', ascending: false)
          .limit(limit);

      final messages = (response as List)
          .map((json) => GroupMessage.fromJson(json))
          .toList();

      for (var message in messages) {
        try {
          final userResponse = await _supabase
              .from('users')
              .select('username')
              .eq('id', message.senderId)
              .single();
          message.senderName = userResponse['username'] as String;
        } catch (e) {
          message.senderName = 'Utilisateur';
        }
      }

      return messages.reversed.toList();
    } catch (e) {
      throw Exception('Failed to get group messages: $e');
    }
  }

  // Supprimer un groupe (admin only)
  Future<void> deleteGroup(String groupId) async {
    try {
      await _supabase.from('study_groups').delete().eq('id', groupId);
    } catch (e) {
      throw Exception('Failed to delete group: $e');
    }
  }
}
