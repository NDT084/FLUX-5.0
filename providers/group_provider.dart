import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/study_group.dart';
import '../models/group_member.dart';
import '../models/group_message.dart';
import '../services/group_service.dart';

class GroupProvider with ChangeNotifier {
  final GroupService _groupService = GroupService();
  final SupabaseClient _supabase = Supabase.instance.client;

  List<StudyGroup> _myGroups = [];
  List<GroupMessage> _currentGroupMessages = [];
  List<GroupMember> _currentGroupMembers = [];
  bool _isLoadingGroups = false;
  bool _isLoadingMessages = false;
  // ignore: unused_field
  String? _currentGroupId;

  RealtimeChannel? _messagesSubscription;

  List<StudyGroup> get myGroups => _myGroups;
  List<GroupMessage> get currentGroupMessages => _currentGroupMessages;
  List<GroupMember> get currentGroupMembers => _currentGroupMembers;
  bool get isLoadingGroups => _isLoadingGroups;
  bool get isLoadingMessages => _isLoadingMessages;

  // Charger mes groupes
  Future<void> loadMyGroups(String userId) async {
    _isLoadingGroups = true;
    notifyListeners();

    try {
      _myGroups = await _groupService.getUserGroups(userId);
    } catch (e) {
      debugPrint('Error loading groups: $e');
    } finally {
      _isLoadingGroups = false;
      notifyListeners();
    }
  }

  // Créer un groupe
  Future<StudyGroup?> createGroup({
    required String name,
    required String subject,
    String? description,
    required String createdBy,
  }) async {
    try {
      final group = await _groupService.createGroup(
        name: name,
        subject: subject,
        description: description,
        createdBy: createdBy,
      );

      _myGroups.insert(0, group);
      notifyListeners();
      return group;
    } catch (e) {
      debugPrint('Error creating group: $e');
      return null;
    }
  }

  // Rejoindre un groupe
  Future<bool> joinGroup(String groupId, String userId) async {
    try {
      await _groupService.joinGroup(groupId, userId);
      await loadMyGroups(userId);
      return true;
    } catch (e) {
      debugPrint('Error joining group: $e');
      return false;
    }
  }

  // Quitter un groupe
  Future<bool> leaveGroup(String groupId, String userId) async {
    try {
      await _groupService.leaveGroup(groupId, userId);
      _myGroups.removeWhere((g) => g.id == groupId);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error leaving group: $e');
      return false;
    }
  }

  // Charger les messages d'un groupe
  Future<void> loadGroupMessages(String groupId) async {
    _currentGroupId = groupId;
    _isLoadingMessages = true;
    notifyListeners();

    try {
      _currentGroupMessages = await _groupService.getGroupMessages(groupId);
      _subscribeToGroupMessages(groupId);
    } catch (e) {
      debugPrint('Error loading group messages: $e');
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  // Charger les membres d'un groupe
  Future<void> loadGroupMembers(String groupId) async {
    try {
      _currentGroupMembers = await _groupService.getGroupMembers(groupId);
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading group members: $e');
    }
  }

  // S'abonner aux messages en temps réel
  void _subscribeToGroupMessages(String groupId) {
    _messagesSubscription?.unsubscribe();

    _messagesSubscription = _supabase
        .channel('group_messages:$groupId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'group_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'group_id',
            value: groupId,
          ),
          callback: (payload) {
            final newMessage = GroupMessage.fromJson(payload.newRecord);
            _addMessageLocally(newMessage);
          },
        )
        .subscribe();
  }

  // Ajouter un message localement
  void _addMessageLocally(GroupMessage message) async {
    // Charger le nom de l'expéditeur
    try {
      final userResponse = await _supabase
          .from('users')
          .select('username')
          .eq('id', message.senderId)
          .single();
      message.senderName = userResponse['username'] as String;
    } catch (e) {
      debugPrint('Error loading sender name: $e');
    }

    _currentGroupMessages.add(message);
    notifyListeners();
  }

  // Envoyer un message
  Future<void> sendGroupMessage(
    String groupId,
    String content,
    String senderId,
  ) async {
    try {
      await _groupService.sendGroupMessage(
        groupId: groupId,
        senderId: senderId,
        content: content,
      );
    } catch (e) {
      debugPrint('Error sending group message: $e');
      rethrow;
    }
  }

  // Rechercher des groupes
  Future<List<StudyGroup>> searchGroups(String query) async {
    try {
      return await _groupService.searchGroups(query);
    } catch (e) {
      debugPrint('Error searching groups: $e');
      return [];
    }
  }

  // Supprimer un groupe
  Future<bool> deleteGroup(String groupId) async {
    try {
      await _groupService.deleteGroup(groupId);
      _myGroups.removeWhere((g) => g.id == groupId);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error deleting group: $e');
      return false;
    }
  }

  // Nettoyer
  void clear() {
    _messagesSubscription?.unsubscribe();
    _myGroups.clear();
    _currentGroupMessages.clear();
    _currentGroupMembers.clear();
    _currentGroupId = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _messagesSubscription?.unsubscribe();
    super.dispose();
  }
}
