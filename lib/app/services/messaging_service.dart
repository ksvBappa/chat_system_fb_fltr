import 'package:firebase_messaging/firebase_messaging.dart';
import 'notificationservices.dart';

class MessagingService {
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  static Future<void> init() async {
    // Request permission
    await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        NotificationService.showNotification(
          title: message.notification!.title ?? 'New Message',
          body: message.notification!.body ?? 'You have a new message',
          senderId: message.data['senderId'] ?? '',
          chatId: message.data['chatId'] ?? '',
          // messageId: message.data['messageId'] ?? '',
        );
      }
    });

    // Handle background/terminated messages
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      // Navigate to chat screen based on message.data['chatId']
      print('Notification opened: ${message.data}');
    });

    // Handle background messages
    FirebaseMessaging.onBackgroundMessage(_backgroundHandler);
  }

  static Future<void> _backgroundHandler(RemoteMessage message) async {
    if (message.notification != null) {
      await NotificationService.showNotification(
        title: message.notification!.title ?? 'New Message',
        body: message.notification!.body ?? 'You have a new message',
        senderId: message.data['senderId'] ?? '',
        chatId: message.data['chatId'] ?? '',
        // messageId: message.data['messageId'] ?? '',
      );
    }
  }
}