import 'package:flutter/rendering.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../models/user.dart' as app_user;

class SupabaseAuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Hash le mot de passe (backup pour custom auth)
  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Inscription avec vérification email
  Future<app_user.User> register({
    required String username,
    required String email,
    required String password,
    required String phoneNumber,
  }) async {
    try {
      // Formater le numéro
      String formattedPhone = phoneNumber.replaceAll(' ', '');
      if (!formattedPhone.startsWith('+')) {
        formattedPhone = '+221$formattedPhone';
      }

      // VALIDATION STRICTE
      _validateEmail(email);
      _validatePassword(password);
      _validatePhoneNumber(formattedPhone);

      // Vérifie si le username existe déjà
      final existingUsername = await _supabase
          .from('users')
          .select()
          .eq('username', username)
          .maybeSingle();

      if (existingUsername != null) {
        throw Exception('Ce nom d\'utilisateur est déjà pris');
      }

      // Vérifie si le numéro existe déjà
      final existingPhone = await _supabase
          .from('users')
          .select()
          .eq('phone_number', formattedPhone)
          .maybeSingle();

      if (existingPhone != null) {
        throw Exception('Ce numéro est déjà utilisé');
      }

      // Inscription Supabase Auth (avec email confirmation)
      final authResponse = await _supabase.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: 'studyflux://login-callback',
      );

      if (authResponse.user == null) {
        throw Exception('Erreur lors de l\'inscription');
      }

      // Crée le profil utilisateur
      final userResponse = await _supabase
          .from('users')
          .insert({
            'id': authResponse.user!.id,
            'username': username,
            'email': email,
            'phone_number': formattedPhone,
            'password_hash': _hashPassword(password),
            'is_online': false,
            'email_confirmed': false,
          })
          .select()
          .single();

      return app_user.User.fromJson(userResponse);
    } catch (e) {
      debugPrint('Registration error: $e');
      rethrow;
    }
  }

  // VALIDATION EMAIL STRICTE
  void _validateEmail(String email) {
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      throw Exception('Format d\'email invalide');
    }

    final bannedDomains = [
      'tempmail.com',
      'throwaway.email',
      'guerrillamail.com',
      '10minutemail.com',
      'mailinator.com',
      'temp-mail.org',
    ];

    final domain = email.split('@')[1].toLowerCase();
    if (bannedDomains.contains(domain)) {
      throw Exception('Les emails jetables ne sont pas acceptés');
    }
  }

  // VALIDATION MOT DE PASSE STRICT
  void _validatePassword(String password) {
    if (password.length < 8) {
      throw Exception('Le mot de passe doit contenir au moins 8 caractères');
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      throw Exception('Le mot de passe doit contenir au moins une majuscule');
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      throw Exception('Le mot de passe doit contenir au moins un chiffre');
    }
    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) {
      throw Exception(
        'Le mot de passe doit contenir au moins un caractère spécial (!@#\$%^&*)',
      );
    }
  }

  // VALIDATION NUMÉRO SÉNÉGALAIS
  void _validatePhoneNumber(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');

    if (!cleaned.startsWith('+221')) {
      throw Exception('Le numéro doit commencer par +221');
    }
    if (cleaned.length != 13) {
      throw Exception('Format invalide. Exemple: +221771234567');
    }

    final operatorCode = cleaned.substring(4, 6);
    final validOperators = ['77', '78', '76', '70', '75'];

    if (!validOperators.contains(operatorCode)) {
      throw Exception('Opérateur invalide. Utilisez 77, 78, 76, 70 ou 75');
    }
  }

  // Connexion (vérifie si email confirmé)
  Future<app_user.User> login({
    required String email,
    required String password,
  }) async {
    try {
      final authResponse = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        throw Exception('Email ou mot de passe incorrect');
      }

      if (authResponse.user!.emailConfirmedAt == null) {
        await _supabase.auth.signOut();
        throw Exception(
          'Veuillez confirmer votre email avant de vous connecter. Vérifiez votre boîte de réception.',
        );
      }

      // Met à jour le statut en ligne D'ABORD ← CORRIGÉ
      await _supabase
          .from('users')
          .update({
            'is_online': true,
            'last_seen': DateTime.now().toIso8601String(),
            'email_confirmed': true,
          })
          .eq('id', authResponse.user!.id);

      // Récupère le profil APRÈS la mise à jour ← CORRIGÉ
      final userResponse = await _supabase
          .from('users')
          .select()
          .eq('id', authResponse.user!.id)
          .single();

      return app_user.User.fromJson(userResponse);
    } catch (e) {
      debugPrint('Login error: $e');
      rethrow;
    }
  }

  // Renvoyer l'email de confirmation
  Future<void> resendConfirmationEmail(String email) async {
    try {
      await _supabase.auth.resend(type: OtpType.signup, email: email);
    } catch (e) {
      debugPrint('Resend confirmation error: $e');
      rethrow;
    }
  }

  // Récupère l'utilisateur actuel et remet en ligne ← CORRIGÉ
  Future<app_user.User?> getCurrentUser(String userId) async {
    try {
      // Met à jour is_online au démarrage de l'app
      await _supabase
          .from('users')
          .update({
            'is_online': true,
            'last_seen': DateTime.now().toIso8601String(),
          })
          .eq('id', userId);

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

  // Déconnexion
  Future<void> logout(String userId) async {
    try {
      await _supabase
          .from('users')
          .update({
            'is_online': false,
            'last_seen': DateTime.now().toIso8601String(),
          })
          .eq('id', userId);

      await _supabase.auth.signOut();
    } catch (e) {
      throw Exception('Logout failed: $e');
    }
  }

  // Met à jour l'email
  Future<void> updateEmail(String userId, String newEmail) async {
    try {
      _validateEmail(newEmail);

      final existingUser = await _supabase
          .from('users')
          .select()
          .eq('email', newEmail)
          .neq('id', userId)
          .maybeSingle();

      if (existingUser != null) {
        throw Exception('Cet email est déjà utilisé');
      }

      await _supabase.auth.updateUser(UserAttributes(email: newEmail));
      await _supabase
          .from('users')
          .update({'email': newEmail})
          .eq('id', userId);
    } catch (e) {
      throw Exception('Failed to update email: $e');
    }
  }

  // Met à jour le username
  Future<void> updateUsername(String userId, String newUsername) async {
    try {
      final existingUser = await _supabase
          .from('users')
          .select()
          .eq('username', newUsername)
          .neq('id', userId)
          .maybeSingle();

      if (existingUser != null) {
        throw Exception('Ce nom d\'utilisateur est déjà pris');
      }

      await _supabase
          .from('users')
          .update({'username': newUsername})
          .eq('id', userId);
    } catch (e) {
      throw Exception('Failed to update username: $e');
    }
  }

  // Met à jour le mot de passe
  Future<void> updatePassword(
    String userId,
    String oldPassword,
    String newPassword,
  ) async {
    try {
      _validatePassword(newPassword);

      await _supabase.auth.updateUser(UserAttributes(password: newPassword));

      final newHash = _hashPassword(newPassword);
      await _supabase
          .from('users')
          .update({'password_hash': newHash})
          .eq('id', userId);
    } catch (e) {
      throw Exception('Failed to update password: $e');
    }
  }

  // Mettre à jour le profil
  Future<app_user.User?> updateUserProfile({
    required String userId,
    String? username,
    String? email,
    String? phoneNumber,
  }) async {
    try {
      Map<String, dynamic> updates = {};

      if (username != null) {
        final existingUsername = await _supabase
            .from('users')
            .select()
            .eq('username', username)
            .neq('id', userId)
            .maybeSingle();

        if (existingUsername != null) {
          throw Exception('Ce nom d\'utilisateur est déjà pris');
        }
        updates['username'] = username;
      }

      if (email != null) {
        _validateEmail(email);
        final existingEmail = await _supabase
            .from('users')
            .select()
            .eq('email', email)
            .neq('id', userId)
            .maybeSingle();

        if (existingEmail != null) {
          throw Exception('Cet email est déjà utilisé');
        }
        updates['email'] = email;
      }

      if (phoneNumber != null) {
        String formattedPhone = phoneNumber.replaceAll(' ', '');
        if (!formattedPhone.startsWith('+')) {
          formattedPhone = '+221$formattedPhone';
        }
        _validatePhoneNumber(formattedPhone);

        final existingPhone = await _supabase
            .from('users')
            .select()
            .eq('phone_number', formattedPhone)
            .neq('id', userId)
            .maybeSingle();

        if (existingPhone != null) {
          throw Exception('Ce numéro est déjà utilisé');
        }
        updates['phone_number'] = formattedPhone;
      }

      if (updates.isEmpty) return null;

      final response = await _supabase
          .from('users')
          .update(updates)
          .eq('id', userId)
          .select()
          .single();

      return app_user.User.fromJson(response);
    } catch (e) {
      debugPrint('Update profile error: $e');
      rethrow;
    }
  }

  // Récupère tous les utilisateurs
  Future<List<dynamic>> getAllUsers() async {
    try {
      final response = await _supabase
          .from('users')
          .select('id, username, email, phone_number')
          .order('username', ascending: true);

      return response as List<dynamic>;
    } catch (e) {
      debugPrint('Error getting all users: $e');
      return [];
    }
  }

  // Crée une nouvelle conversation
  Future<dynamic> createConversation(String userId1, String userId2) async {
    try {
      final existing = await _supabase
          .from('conversations')
          .select()
          .or(
            'and(user1_id.eq.$userId1,user2_id.eq.$userId2),and(user1_id.eq.$userId2,user2_id.eq.$userId1)',
          )
          .maybeSingle();

      if (existing != null) {
        return existing;
      }

      final response = await _supabase
          .from('conversations')
          .insert({
            'user1_id': userId1,
            'user2_id': userId2,
            'last_message_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      return response;
    } catch (e) {
      debugPrint('Error creating conversation: $e');
      rethrow;
    }
  }
}
