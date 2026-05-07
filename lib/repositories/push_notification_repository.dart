import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';

import '../core/supabase/client.dart';

class PushNotificationRepository {
  /// Requests notification permission and registers the FCM token.
  /// Silent no-op if Firebase is not configured or permission is denied.
  Future<void> registerToken() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      final token = await messaging.getToken();
      if (token == null) return;

      final platform = Platform.isIOS ? 'ios' : 'android';
      await supabase.functions.invoke(
        'register-push-token',
        body: {'token': token, 'platform': platform},
      );
    } catch (_) {
      // Firebase not configured or token registration failed — safe to ignore
    }
  }

  /// Call this from app startup to refresh the token if it rotates.
  void listenForTokenRefresh() {
    try {
      FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
        try {
          final platform = Platform.isIOS ? 'ios' : 'android';
          await supabase.functions.invoke(
            'register-push-token',
            body: {'token': token, 'platform': platform},
          );
        } catch (_) {}
      });
    } catch (_) {}
  }

  /// Sets up tap handler for notifications received while app is terminated
  /// or in background. [onTap] receives the notification data map.
  Future<void> setupNotificationTapHandler(
    void Function(Map<String, dynamic> data) onTap,
  ) async {
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial?.data != null) {
        onTap(initial!.data);
      }

      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (message.data.isNotEmpty) onTap(message.data);
      });
    } catch (_) {}
  }
}
