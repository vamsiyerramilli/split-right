import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'repositories/push_notification_repository.dart';

// NOTE: Firebase config files must be added manually after running
// `flutterfire configure`:
//   Android: android/app/google-services.json
//   iOS:     ios/Runner/GoogleService-Info.plist

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: const String.fromEnvironment('SUPABASE_URL'),
    anonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
  );

  // Firebase init — graceful no-op if firebase config files not present
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase not configured — push notifications will be unavailable
  }

  // Listen for FCM token rotations in the background
  PushNotificationRepository().listenForTokenRefresh();

  runApp(const ProviderScope(child: SplitRightApp()));
}
