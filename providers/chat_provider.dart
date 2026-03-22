import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user.dart' as app_user;
import '../models/conversation.dart';
import '../models/message.dart';
import '../services/supabase_chat_service.dart';
import '../services/notification_service.dart';
import 'dart:async';

class ChatProvider with ChangeNotifier {
  final SupabaseChatService _chatService = SupabaseChatService();
  final SupabaseClient _supabase = Supabase.instance.client;

  List<app_user.User> _users = [];
  List<Conversation> _conversations = [];
  Map<String, List<Message>> _messagesByConversation = {};
  String? _currentUserId;

  bool _isLoadingUsers = false;
  bool _isLoadingConversations = false;
  bool _isLoadingMessages = false;

  String? _errorMessage;

  // Subscription Realtime
  RealtimeChannel? _messagesSubscription;
  RealtimeChannel? _usersSubscription; // ← AJOUTÉ

  List<app_user.User> get users => _users;
  List<Conversation> get conversations => _conversations;
  bool get isLoadingUsers => _isLoadingUsers;
  bool get isLoadingConversations => _isLoadingConversations;
  bool get isLoadingMessages => _isLoadingMessages;
  String? get errorMessage => _errorMessage;

  void setCurrentUserId(String userId) {
    _currentUserId = userId;
  }

  List<Message> getMessages(String conversationId) {
    return _messagesByConversation[conversationId] ?? [];
  }

  // Charge tous les utilisateurs
  Future<void> loadUsers({int retries = 2}) async {
    _isLoadingUsers = true;
    _errorMessage = null;
    notifyListeners();

    int attempts = 0;
    while (attempts <= retries) {
      try {
        _users = await _chatService.getAllUsers();
        _isLoadingUsers = false;
        notifyListeners();
        return;
      } catch (e) {
        attempts++;
        debugPrint(
          '❌ Erreur chargement users (tentative $attempts/${retries + 1}): $e',
        );

        if (attempts > retries) {
          _errorMessage = 'Erreur lors du chargement des utilisateurs';
          _isLoadingUsers = false;
          notifyListeners();
          rethrow;
        }

        await Future.delayed(Duration(seconds: attempts));
      }
    }
  }

  // Enrichit une conversation avec les infos de l'autre utilisateur
  Future<void> _enrichConversation(Conversation conversation) async {
    if (_currentUserId == null) return;

    final otherUserId = conversation.user1Id == _currentUserId
        ? conversation.user2Id
        : conversation.user1Id;

    app_user.User? otherUser;
    try {
      otherUser = _users.firstWhere((u) => u.id == otherUserId);
    } catch (e) {
      // Si pas trouvé dans la liste, cherche dans la DB
      otherUser = await _chatService.getUserById(otherUserId);
    }

    if (otherUser != null) {
      conversation.otherUserName = otherUser.username;
      conversation.otherUserEmail = otherUser.email;
      conversation.otherUserIsOnline = otherUser.isOnline;
    }

    final messages = _messagesByConversation[conversation.id];
    if (messages != null && messages.isNotEmpty) {
      final lastMsg = messages.last;
      conversation.lastMessageContent = lastMsg.content;
      conversation.lastMessageSenderId = lastMsg.senderId;
    }
  }

  // Charge toutes les conversations
  Future<void> loadConversations({int retries = 2}) async {
    if (_currentUserId == null) return;

    _isLoadingConversations = true;
    _errorMessage = null;
    notifyListeners();

    int attempts = 0;
    while (attempts <= retries) {
      try {
        if (_users.isEmpty) {
          await loadUsers();
        }

        _conversations = await _chatService.getConversations(_currentUserId!);

        for (var conversation in _conversations) {
          await _enrichConversation(conversation);
        }

        // Écoute les changements de statut des utilisateurs
        _subscribeToUserStatus(); // ← AJOUTÉ

        _isLoadingConversations = false;
        notifyListeners();
        return;
      } catch (e) {
        attempts++;
        debugPrint(
          '❌ Erreur chargement conversations (tentative $attempts/${retries + 1}): $e',
        );

        if (attempts > retries) {
          _errorMessage = 'Erreur lors du chargement des conversations';
          _isLoadingConversations = false;
          notifyListeners();
          rethrow;
        }

        await Future.delayed(Duration(seconds: attempts));
      }
    }
  }

  // Crée ou récupère une conversation
  Future<Conversation?> createOrGetConversation(String otherUserId) async {
    debugPrint('currentUserId: $_currentUserId');
    debugPrint('otherUserId: $otherUserId');
    if (_currentUserId == null) return null;

    try {
      final conversation = await _chatService.createOrGetConversation(
        _currentUserId!,
        otherUserId,
      );

      await _enrichConversation(conversation);

      if (!_conversations.any((c) => c.id == conversation.id)) {
        _conversations.insert(0, conversation);
        notifyListeners();
      }

      return conversation;
    } catch (e) {
      debugPrint('Erreur création conversation: $e');
      _errorMessage = 'Erreur lors de la création de la conversation';
      notifyListeners();
      return null;
    }
  }

  // Charge les messages d'une conversation
  Future<void> loadMessages(String conversationId, {int retries = 2}) async {
    _isLoadingMessages = true;
    _errorMessage = null;
    notifyListeners();

    int attempts = 0;
    while (attempts <= retries) {
      try {
        final messages = await _chatService.getMessages(conversationId);
        _messagesByConversation[conversationId] = messages;

        final convIndex = _conversations.indexWhere(
          (c) => c.id == conversationId,
        );
        if (convIndex != -1 && messages.isNotEmpty) {
          _conversations[convIndex].lastMessageContent = messages.last.content;
          _conversations[convIndex].lastMessageSenderId =
              messages.last.senderId;
        }

        _isLoadingMessages = false;
        notifyListeners();

        // Écoute les nouveaux messages en temps réel
        _subscribeToMessages(conversationId);
        return;
      } catch (e) {
        attempts++;
        debugPrint(
          '❌ Erreur chargement messages (tentative $attempts/${retries + 1}): $e',
        );

        if (attempts > retries) {
          _errorMessage = 'Erreur lors du chargement des messages';
          _isLoadingMessages = false;
          notifyListeners();
          rethrow;
        }

        await Future.delayed(Duration(seconds: attempts));
      }
    }
  }

  // Écoute les nouveaux messages en temps réel (Realtime Supabase)
  void _subscribeToMessages(String conversationId) {
    // Annule l'ancienne subscription
    _messagesSubscription?.unsubscribe();

    // Crée une nouvelle subscription
    _messagesSubscription = _supabase
        .channel('messages:$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            try {
              final newMessage = Message.fromJson(payload.newRecord);
              _addMessageLocally(newMessage);
            } catch (e) {
              debugPrint('Erreur parsing message Realtime: $e');
            }
          },
        )
        .subscribe();
  }

  // Écoute les changements de statut des utilisateurs (online/offline)  ← FONCTION AJOUTÉE
  void _subscribeToUserStatus() {
    // Annule l'ancienne subscription
    _usersSubscription?.unsubscribe();

    // Crée une nouvelle subscription
    _usersSubscription = _supabase
        .channel('users_status')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'users',
          callback: (payload) {
            try {
              final updatedUser = app_user.User.fromJson(payload.newRecord);

              // Met à jour l'utilisateur dans la liste
              final userIndex = _users.indexWhere(
                (u) => u.id == updatedUser.id,
              );
              if (userIndex != -1) {
                _users[userIndex] = updatedUser;
              }

              // Met à jour le statut dans les conversations
              for (var conv in _conversations) {
                final otherUserId = conv.user1Id == _currentUserId
                    ? conv.user2Id
                    : conv.user1Id;

                if (otherUserId == updatedUser.id) {
                  conv.otherUserIsOnline = updatedUser.isOnline;
                }
              }

              notifyListeners();
              debugPrint(
                '✅ Statut utilisateur mis à jour: ${updatedUser.username} - ${updatedUser.isOnline ? "En ligne" : "Hors ligne"}',
              );
            } catch (e) {
              debugPrint('Erreur parsing user status Realtime: $e');
            }
          },
        )
        .subscribe();
  }

  // Ajoute un message localement (reçu via Realtime)
  void _addMessageLocally(Message message) {
    if (_messagesByConversation[message.conversationId] != null) {
      final exists = _messagesByConversation[message.conversationId]!.any(
        (m) => m.id == message.id,
      );

      if (!exists) {
        _messagesByConversation[message.conversationId]!.add(message);

        final convIndex = _conversations.indexWhere(
          (c) => c.id == message.conversationId,
        );
        if (convIndex != -1) {
          _conversations[convIndex].lastMessageContent = message.content;
          _conversations[convIndex].lastMessageSenderId = message.senderId;
          _conversations[convIndex].lastMessageAt = message.createdAt;

          final conv = _conversations.removeAt(convIndex);
          _conversations.insert(0, conv);

          // Affiche la notification (seulement si ce n'est pas mon message)
          if (message.senderId != _currentUserId) {
            NotificationService.showMessageNotification(
              senderName: conv.otherUserName ?? 'Utilisateur',
              message: message.content,
              conversationId: message.conversationId,
            );
          }
        }

        notifyListeners();
        debugPrint('✅ Message ajouté via Realtime: ${message.content}');
      }
    } else {
      _messagesByConversation[message.conversationId] = [message];
      notifyListeners();
    }
  }

  // Envoie un message
  Future<void> sendMessage(String conversationId, String content) async {
    if (_currentUserId == null) return;

    try {
      await _chatService.sendMessage(
        conversationId: conversationId,
        senderId: _currentUserId!,
        content: content,
      );
      // Le message sera ajouté automatiquement via Realtime
    } catch (e) {
      debugPrint('Erreur envoi message: $e');
      _errorMessage = 'Erreur lors de l\'envoi du message';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteMessage(String messageId, String conversationId) async {
    try {
      await _chatService.deleteMessage(messageId);
      // Supprime localement
      _messagesByConversation[conversationId]?.removeWhere(
        (m) => m.id == messageId,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Erreur suppression message: $e');
      rethrow;
    }
  }

  // Marque les messages comme lus
  Future<void> markMessagesAsRead(String conversationId) async {
    if (_currentUserId == null) return;

    try {
      await _chatService.markMessagesAsRead(conversationId, _currentUserId!);

      // Met à jour localement
      final messages = _messagesByConversation[conversationId];
      if (messages != null) {
        for (var message in messages) {
          if (message.senderId != _currentUserId && !message.isRead) {
            // On ne peut pas modifier directement, on recharge
          }
        }
      }
    } catch (e) {
      debugPrint('Erreur mark as read: $e');
    }
  }

  // Supprime une conversation  ← FONCTION AJOUTÉE
  Future<bool> deleteConversation(String conversationId) async {
    try {
      await _chatService.deleteConversation(conversationId);

      // Supprime localement
      _conversations.removeWhere((c) => c.id == conversationId);
      _messagesByConversation.remove(conversationId);

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Erreur suppression conversation: $e');
      _errorMessage = 'Erreur lors de la suppression de la conversation';
      notifyListeners();
      return false;
    }
  }

  // Récupère ou crée une conversation entre deux utilisateurs
  Future<Conversation> getOrCreateConversation(
    String userId1,
    String userId2,
  ) async {
    try {
      // Cherche si une conversation existe déjà
      final existingConv = _conversations.firstWhere(
        (conv) =>
            (conv.user1Id == userId1 && conv.user2Id == userId2) ||
            (conv.user1Id == userId2 && conv.user2Id == userId1),
        orElse: () => Conversation(
          id: '',
          user1Id: '',
          user2Id: '',
          lastMessageContent: null,
          lastMessageAt: DateTime.now(),
          lastMessageSenderId: null,
          createdAt: DateTime.now(), // ← AJOUTE CETTE LIGNE
        ),
      );

      if (existingConv.id.isNotEmpty) {
        return existingConv;
      }

      // Sinon, crée une nouvelle conversation
      final newConv = await _chatService.createConversation(userId1, userId2);
      _conversations.insert(0, newConv);
      notifyListeners();
      return newConv;
    } catch (e) {
      debugPrint('Error getting or creating conversation: $e');
      rethrow;
    }
  }

  // Nettoie tout
  void clear() {
    _users = [];
    _conversations = [];
    _messagesByConversation = {};
    _currentUserId = null;
    _errorMessage = null;
    _messagesSubscription?.unsubscribe();
    _usersSubscription?.unsubscribe(); // ← MODIFIÉ
    notifyListeners();
  }

  @override
  void dispose() {
    _messagesSubscription?.unsubscribe();
    _usersSubscription?.unsubscribe(); // ← MODIFIÉ
    super.dispose();
  }
}
