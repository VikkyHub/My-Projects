import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/settings_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final s = ref.watch(settingsProvider);
    final user = ref.watch(authProvider).value;
    final t = Theme.of(context).textTheme;
    final now = DateTime.now();
    final settings = ref.read(settingsProvider.notifier);
    final quizAcc = p.quizTotal == 0 ? 0 : (100 * p.quizCorrect / p.quizTotal).round();
    final speakAcc = p.speakingAttempts == 0 ? 0 : (100 * p.speakingCorrect / p.speakingAttempts).round();
    final name = user?.name ?? (s.displayName.isEmpty ? 'Learner' : s.displayName);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(28)),
            child: Row(children: [
              ProgressRing(
                value: p.levelProgress,
                size: 78,
                color: AppColors.gold,
                child: CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white24,
                  child: Text(name[0].toUpperCase(),
                      style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                  Text('${p.level.label} • ${p.level.labelTe}', style: t.bodyMedium?.copyWith(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text('${p.xp} XP • Best streak ${p.bestStreak} 🔥', style: t.bodyMedium?.copyWith(color: Colors.white)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.95,
            children: [
              StatTile(icon: Icons.local_fire_department_rounded, value: '${p.streakAsOf(now)}', label: 'Streak', color: AppColors.saffron),
              StatTile(icon: Icons.quiz_rounded, value: '$quizAcc', label: 'Quiz accuracy %', color: AppColors.sky),
              StatTile(icon: Icons.mic_rounded, value: '$speakAcc', label: 'Speaking %', color: AppColors.mint),
            ],
          ),
          const SectionHeader('Account'),
          Card(
            child: user == null
                ? ListTile(
                    leading: const Icon(Icons.cloud_upload_rounded),
                    title: const Text('Sign in to back up progress'),
                    subtitle: const Text('AI tutor, cloud sync & reminders'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/auth'),
                  )
                : ListTile(
                    leading: const Icon(Icons.verified_user_rounded, color: AppColors.mint),
                    title: Text(user.email),
                    subtitle: const Text('Progress is synced'),
                    trailing: TextButton(
                      onPressed: () => ref.read(authProvider.notifier).logout(),
                      child: const Text('Sign out'),
                    ),
                  ),
          ),
          const SectionHeader('Daily goal', subtitle: 'రోజువారీ లక్ష్యం'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 5, label: Text('5 min')),
                  ButtonSegment(value: 10, label: Text('10 min')),
                  ButtonSegment(value: 20, label: Text('20 min')),
                  ButtonSegment(value: 30, label: Text('30 min')),
                ],
                selected: {p.dailyGoalMinutes},
                onSelectionChanged: (v) => ref.read(progressProvider.notifier).setDailyGoal(v.first),
              ),
            ),
          ),
          const SectionHeader('Settings'),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.palette_rounded),
                title: const Text('Theme'),
                trailing: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded)),
                    ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded)),
                    ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded)),
                  ],
                  selected: {s.themeMode},
                  onSelectionChanged: (v) => settings.update(s.copyWith(themeMode: v.first)),
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.translate_rounded),
                title: const Text('Show Telugu'),
                subtitle: const Text('తెలుగు అనువాదాలు చూపించు'),
                value: s.showTelugu,
                onChanged: (v) => settings.update(s.copyWith(showTelugu: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.slow_motion_video_rounded),
                title: const Text('Slow audio'),
                subtitle: const Text('నెమ్మదిగా ఉచ్చారణ'),
                value: s.slowAudio,
                onChanged: (v) => settings.update(s.copyWith(slowAudio: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.notifications_active_rounded),
                title: const Text('Daily reminders'),
                value: s.remindersOn,
                onChanged: (v) => settings.update(s.copyWith(remindersOn: v)),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Reset progress?'),
                  content: const Text('This deletes your XP, streak and learned words on this device.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Reset')),
                  ],
                ),
              );
              if (ok == true) ref.read(progressProvider.notifier).reset();
            },
            icon: const Icon(Icons.restart_alt_rounded, color: AppColors.rose),
            label: const Text('Reset progress', style: TextStyle(color: AppColors.rose)),
          ),
          Center(child: Text('SpeakEasy – Telugu to English • v1.0.0', style: t.bodySmall)),
        ],
      ),
    );
  }
}
