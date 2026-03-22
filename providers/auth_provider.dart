import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../services/supabase_auth_service.dart';

class AuthProvider with ChangeNotifier {
  final SupabaseAuthService _authService = SupabaseAuthService();

  User? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _currentUser != null;

  // Vérifie si l'utilisateur est déjà connecté
  Future<void> checkAuthStatus() async {
    _isLoading = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id');

      if (userId != null) {
        _currentUser = await _authService.getCurrentUser(userId);
      }
    } catch (e) {
      debugPrint('Erreur checkAuthStatus: $e');
      _currentUser = null;
    }

    _isLoading = false;
  }

  // Inscription avec named parameters
  Future<bool> register({
    required String username,
    required String email,
    required String password,
    required String phoneNumber,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authService.register(
        username: username,
        email: email,
        password: password,
        phoneNumber: phoneNumber,
      );

      // Sauvegarde l'ID utilisateur
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_id', _currentUser!.id);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Erreur register: $e');
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Connexion
  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authService.login(email: email, password: password);

      // Sauvegarde l'ID utilisateur
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_id', _currentUser!.id);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Erreur login: $e');
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Déconnexion
  Future<void> logout() async {
    try {
      if (_currentUser != null) {
        await _authService.logout(_currentUser!.id);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_id');
    } catch (e) {
      debugPrint('Erreur logout: $e');
    }

    _currentUser = null;
    notifyListeners();
  }

  // Mise à jour du profil utilisateur
  Future<bool> updateProfile({
    String? username,
    String? email,
    String? phoneNumber,
  }) async {
    if (_currentUser == null) return false;

    _isLoading = true;
    notifyListeners();

    try {
      final updatedUser = await _authService.updateUserProfile(
        userId: _currentUser!.id,
        username: username,
        email: email,
        phoneNumber: phoneNumber,
      );

      if (updatedUser != null) {
        _currentUser = updatedUser;
        _isLoading = false;
        notifyListeners();
        return true;
      }

      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('Erreur updateProfile: $e');
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
