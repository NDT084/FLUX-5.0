import 'dart:async';
import 'package:flutter/material.dart';
import '../models/study_session.dart';
import '../services/study_service.dart';

class StudyProvider with ChangeNotifier {
  final StudyService _studyService = StudyService();

  StudySession? _activeSession;
  Timer? _timer;
  int _elapsedSeconds = 0;
  int _totalStudyTimeSeconds = 0; // ← NOUVEAU : temps total
  bool _isBreak = false;

  StudySession? get activeSession => _activeSession;
  int get elapsedSeconds => _elapsedSeconds;
  int get totalStudyTimeSeconds => _totalStudyTimeSeconds; // ← NOUVEAU
  bool get isBreak => _isBreak;
  bool get hasActiveSession => _activeSession != null;

  // Temps restant en secondes
  int get remainingSeconds {
    if (_activeSession == null) return 0;
    final targetSeconds = _isBreak
        ? _activeSession!.breakMinutes * 60
        : _activeSession!.durationMinutes * 60;
    return targetSeconds - _elapsedSeconds;
  }

  // Formater le temps MM:SS
  String get formattedTime {
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  // Démarrer une session
  Future<void> startSession({
    required String conversationId,
    required String subject,
    required List<String> participants,
    int durationMinutes = 25,
    int breakMinutes = 5,
  }) async {
    try {
      _activeSession = await _studyService.createSession(
        conversationId: conversationId,
        subject: subject,
        participants: participants,
        durationMinutes: durationMinutes,
        breakMinutes: breakMinutes,
      );

      _elapsedSeconds = 0;
      _totalStudyTimeSeconds = 0; // ← RESET le temps total
      _isBreak = false;
      _startTimer();
      notifyListeners();
    } catch (e) {
      debugPrint('Error starting session: $e');
      rethrow;
    }
  }

  // Charger une session active existante
  Future<void> loadActiveSession(String conversationId) async {
    try {
      _activeSession = await _studyService.getActiveSession(conversationId);

      if (_activeSession != null) {
        // Calculer le temps écoulé depuis le début
        final elapsed = DateTime.now().difference(_activeSession!.startedAt);
        _totalStudyTimeSeconds = elapsed.inSeconds;
        _elapsedSeconds =
            elapsed.inSeconds % (_activeSession!.durationMinutes * 60);
        _isBreak = false;
        _startTimer();
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error loading session: $e');
    }
  }

  // Timer
  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _elapsedSeconds++;

      // Incrémenter le temps total SEULEMENT si pas en pause
      if (!_isBreak) {
        _totalStudyTimeSeconds++; // ← AJOUTE le temps uniquement pendant travail
      }

      // Vérifier si le temps est écoulé
      if (remainingSeconds <= 0) {
        if (_isBreak) {
          // Fin de la pause, recommencer le travail
          _isBreak = false;
          _elapsedSeconds = 0;
          _showNotification(
            '⏱️ Pause terminée !',
            'C\'est reparti pour ${_activeSession!.durationMinutes} min de travail !',
          );
        } else {
          // Fin du travail, commencer la pause
          _isBreak = true;
          _elapsedSeconds = 0;
          _showNotification(
            '☕ Temps de pause !',
            'Repose-toi ${_activeSession!.breakMinutes} minutes.',
          );
        }
      }

      notifyListeners();
    });
  }

  // Fonction pour afficher une notification
  void _showNotification(String title, String body) {
    // On utilisera NotificationService plus tard
    debugPrint('NOTIFICATION: $title - $body');
  }

  // Pause/Reprendre
  void togglePause() {
    if (_timer?.isActive ?? false) {
      _timer?.cancel();
    } else {
      _startTimer();
    }
    notifyListeners();
  }

  // Terminer la session
  Future<void> endSession() async {
    if (_activeSession == null) return;

    try {
      await _studyService.endSession(
        _activeSession!.id,
        _totalStudyTimeSeconds, // ← UTILISE le temps total
      );

      _timer?.cancel();
      _activeSession = null;
      _elapsedSeconds = 0;
      _totalStudyTimeSeconds = 0;
      _isBreak = false;
      notifyListeners();
    } catch (e) {
      debugPrint('Error ending session: $e');
      rethrow;
    }
  }

  // Nettoyer
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
