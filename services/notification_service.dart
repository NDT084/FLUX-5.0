import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  // Initialise les notifications
  static Future<void> initialize() async {
    if (_initialized) return;

    // Configuration Android
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    // Configuration iOS
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (details) {
        // Gérer le clic sur la notification
        print('Notification cliquée: ${details.payload}');
      },
    );

    _initialized = true;
  }

  // Demande la permission (Android 13+)
  static Future<bool> requestPermission() async {
    if (await Permission.notification.isGranted) {
      return true;
    }

    final status = await Permission.notification.request();
    return status.isGranted;
  }

  // Affiche une notification de nouveau message
  static Future<void> showMessageNotification({
    required String senderName,
    required String message,
    String? conversationId,
  }) async {
    await initialize();

    // Demande la permission si nécessaire
    final hasPermission = await requestPermission();
    if (!hasPermission) return;

    const androidDetails = AndroidNotificationDetails(
      'messages_channel',
      'Messages',
      channelDescription: 'Notifications des nouveaux messages',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      conversationId.hashCode, // ID unique par conversation
      '💬 $senderName',
      message,
      details,
      payload: conversationId,
    );
  }

  // Annule toutes les notifications
  static Future<void> cancelAll() async {
    await _notifications.cancelAll();
  }

  // Annule une notification spécifique
  static Future<void> cancel(int id) async {
    await _notifications.cancel(id);
  }
}
