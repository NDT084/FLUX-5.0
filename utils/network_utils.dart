import 'package:flutter/material.dart';

class NetworkUtils {
  static void showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 14)),
            ),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'OK',
          textColor: Colors.white,
          onPressed: () {},
        ),
      ),
    );
  }

  static void showSuccessSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 14)),
            ),
          ],
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static void showNetworkErrorDialog(
    BuildContext context, {
    required VoidCallback onRetry,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.wifi_off, color: Colors.red),
            SizedBox(width: 12),
            Text('Pas de connexion'),
          ],
        ),
        content: const Text('Vérifiez votre connexion Internet et réessayez.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              onRetry();
            },
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }

  static bool isNetworkError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    return errorString.contains('socket') ||
        errorString.contains('network') ||
        errorString.contains('connection') ||
        errorString.contains('failed to fetch') ||
        errorString.contains('timeout');
  }

  static String getUserFriendlyError(dynamic error) {
    if (isNetworkError(error)) {
      return 'Problème de connexion. Vérifiez votre Internet.';
    }

    final errorString = error.toString();

    if (errorString.contains('Email already registered')) {
      return 'Cet email est déjà utilisé.';
    }
    if (errorString.contains('Username already taken')) {
      return 'Ce nom d\'utilisateur est déjà pris.';
    }
    if (errorString.contains('Invalid credentials')) {
      return 'Email ou mot de passe incorrect.';
    }
    if (errorString.contains('User not found')) {
      return 'Utilisateur introuvable.';
    }
    if (errorString.contains('Conversation not found')) {
      return 'Conversation introuvable.';
    }
    if (errorString.contains('401')) {
      return 'Session expirée. Reconnectez-vous.';
    }
    if (errorString.contains('403')) {
      return 'Accès refusé.';
    }
    if (errorString.contains('404')) {
      return 'Ressource introuvable.';
    }
    if (errorString.contains('500')) {
      return 'Erreur serveur. Réessayez plus tard.';
    }

    return 'Une erreur est survenue. Réessayez.';
  }
}
