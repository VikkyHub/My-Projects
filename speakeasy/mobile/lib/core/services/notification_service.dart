import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Firebase Cloud Messaging: daily-practice reminders and streak alerts.
///
/// Firebase is optional during development: without `google-services.json`
/// initialisation fails quietly and the rest of the app works normally.
class NotificationService {
  bool _available = false;
  String? token;

  bool get available => _available;

  Future<void> init({Future<void> Function(String token)? onToken}) async {
    try {
      await Firebase.initializeApp();
      final fcm = FirebaseMessaging.instance;
      await fcm.requestPermission();
      await fcm.subscribeToTopic('daily-reminder');
      // Emits the token after register() and again whenever it rotates.
      fcm.onRegistered.listen((t) {
        token = t;
        onToken?.call(t);
      });
      await fcm.register();
      _available = true;
    } catch (e) {
      debugPrint('Push notifications disabled: $e');
    }
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());
