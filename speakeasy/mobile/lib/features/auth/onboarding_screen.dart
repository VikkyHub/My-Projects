import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/settings_repository.dart';

/// First-launch: name and daily goal. Takes ~10 seconds.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  int _goal = 10;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _finish() {
    final s = ref.read(settingsProvider);
    ref.read(settingsProvider.notifier).update(s.copyWith(displayName: _name.text.trim(), onboarded: true));
    ref.read(progressProvider.notifier).setDailyGoal(_goal);
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(padding: const EdgeInsets.all(28), shrinkWrap: true, children: [
                const Text('🗣️', style: TextStyle(fontSize: 72), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text('SpeakEasy',
                    textAlign: TextAlign.center,
                    style: t.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
                Text('Telugu to English',
                    textAlign: TextAlign.center, style: t.titleMedium?.copyWith(color: Colors.white70)),
                const SizedBox(height: 8),
                Text('తెలుగులో నేర్చుకోండి, ఇంగ్లీష్‌లో ధైర్యంగా మాట్లాడండి!',
                    textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: Colors.white)),
                const SizedBox(height: 32),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Your name • మీ పేరు',
                    fillColor: Colors.white,
                    prefixIcon: Icon(Icons.person_rounded),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Daily goal • రోజుకు ఎన్ని నిమిషాలు?', style: t.titleSmall?.copyWith(color: Colors.white)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final m in [5, 10, 20, 30])
                    ChoiceChip(
                      label: Text('$m min'),
                      selected: _goal == m,
                      onSelected: (_) => setState(() => _goal = m),
                    ),
                ]),
                const SizedBox(height: 32),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.seed),
                  onPressed: _finish,
                  child: const Text("Let's start • మొదలుపెడదాం"),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
