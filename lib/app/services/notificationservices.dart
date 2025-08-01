import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import '../modules/chatscreen/controllers/chatscreen_controller.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
  FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    print("notification initialization called");
    // Android initialization
    const AndroidInitializationSettings androidSettings =
    AndroidInitializationSettings('ic_notification'); // Updated icon name

    // iOS initialization
     DarwinInitializationSettings iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      notificationCategories: [
        DarwinNotificationCategory(
          'chat_category',
          actions: [
            DarwinNotificationAction.text(
              'reply_action',
              'Reply',
              buttonTitle: 'Send',
              placeholder: 'Type your reply...',
            ),
          ],
        ),
      ],
    );

    // Combine initializations
     InitializationSettings initializationSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    // Initialize plugin
    try {
      await _notificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) async {
          if (response.actionId == 'reply_action' && response.input != null) {
            final payload = response.payload?.split('|');
            if (payload != null && payload.length == 3) {
              final chatId = payload[0];
              final senderId = payload[1];
              // final messageId = payload[2];
              // Send reply to Firestore
              try {
                Get.find<ChatscreenController>().handleReply(chatId, response.input!);
                print("Reply handled for chatId: $chatId");
              } catch (e) {
                print("Error handling reply: $e");
              }
            }
          }
        },
      );
      print("Notification plugin initialized successfully");
    } catch (e) {
      print("Error initializing notifications: $e");
    }

    // Create high-priority channel for Android
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'chat_notifications',
      'Chat Notifications',
      description: 'Notifications for new chat messages',
      importance: Importance.max,
    );

    try {
      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
      print("Notification channel created");
    } catch (e) {
      print("Error creating notification channel: $e");
    }
  }

  static Future<void> showNotification({
    required String title,
    required String body,
    required String senderId,
    required String chatId,
    // String? messageId,
  }) async {
    try {
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'chat_notifications',
        'Chat Notifications',
        channelDescription: 'Notifications for new chat messages',
        importance: Importance.max,
        priority: Priority.high,
        actions: [
          AndroidNotificationAction(
            'reply_action',
            'Reply',
            showsUserInterface: false,
            allowGeneratedReplies: true,
          ),
        ],
      );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        categoryIdentifier: 'chat_category',
      );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notificationsPlugin.show(
        DateTime.now().millisecondsSinceEpoch, // Fallback ID if messageId is null
        title,
        body,
        platformDetails,
        payload: '$chatId|$senderId',
      );
      print("Notification shown: $title - $body");
    } catch (e) {
      print("Error showing notification: $e");
    }
  }
}