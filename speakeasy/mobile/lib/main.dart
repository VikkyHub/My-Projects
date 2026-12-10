import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/services/ads_service.dart';
import 'core/services/notification_service.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/progress_repository.dart';
import 'data/repositories/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);

  runApp(UncontrolledProviderScope(container: container, child: const SpeakEasyApp()));

  // Non-blocking start-up work: the first frame is never delayed by these.
  container.read(adsServiceProvider).init();
  if (container.read(settingsProvider).remindersOn) {
    container.read(notificationServiceProvider).init(onToken: (token) async {
      if (await container.read(authProvider.future) != null) {
        await container.read(authRepositoryProvider).registerDevice(token);
      }
    });
  }
}
