import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'progress_repository.dart';

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.displayName = '',
    this.showTelugu = true,
    this.slowAudio = false,
    this.remindersOn = true,
    this.onboarded = false,
  });

  final ThemeMode themeMode;
  final String displayName;
  /// Show Telugu explanations alongside English.
  final bool showTelugu;
  final bool slowAudio;
  final bool remindersOn;
  final bool onboarded;

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? displayName,
    bool? showTelugu,
    bool? slowAudio,
    bool? remindersOn,
    bool? onboarded,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        displayName: displayName ?? this.displayName,
        showTelugu: showTelugu ?? this.showTelugu,
        slowAudio: slowAudio ?? this.slowAudio,
        remindersOn: remindersOn ?? this.remindersOn,
        onboarded: onboarded ?? this.onboarded,
      );
}

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final p = ref.read(sharedPreferencesProvider);
    return AppSettings(
      themeMode: ThemeMode.values[p.getInt('themeMode') ?? 0],
      displayName: p.getString('displayName') ?? '',
      showTelugu: p.getBool('showTelugu') ?? true,
      slowAudio: p.getBool('slowAudio') ?? false,
      remindersOn: p.getBool('remindersOn') ?? true,
      onboarded: p.getBool('onboarded') ?? false,
    );
  }

  void update(AppSettings s) {
    state = s;
    final p = ref.read(sharedPreferencesProvider);
    p.setInt('themeMode', s.themeMode.index);
    p.setString('displayName', s.displayName);
    p.setBool('showTelugu', s.showTelugu);
    p.setBool('slowAudio', s.slowAudio);
    p.setBool('remindersOn', s.remindersOn);
    p.setBool('onboarded', s.onboarded);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
