import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/content_models.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/settings_repository.dart';
import 'daily_content.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: ContentBuilder(builder: (context, content) => _HomeBody(content: content)),
      ),
      bottomNavigationBar: const BannerAdView(),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.content});
  final ContentBundle content;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final name = ref.watch(settingsProvider).displayName;
    final now = DateTime.now();
    final daily = DailyContent(content, now);
    final lesson = lessonInfo(content, daily.todaysLessonId(p.lessonsCompleted));
    final word = daily.wordOfTheDay;
    final sentence = daily.sentenceOfTheDay;
    final streak = p.streakAsOf(now);
    final wide = MediaQuery.sizeOf(context).width >= 600;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _Hero(name: name, progress: p, now: now, streak: streak),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: wide ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: [
            StatTile(icon: Icons.local_fire_department_rounded, value: '$streak', label: 'Day streak', color: AppColors.saffron),
            StatTile(icon: Icons.translate_rounded, value: '${p.wordsLearned.length}', label: 'Words learned', color: AppColors.mint),
            StatTile(icon: Icons.task_alt_rounded, value: '${p.lessonsCompleted.length}', label: 'Lessons done', color: AppColors.sky),
            StatTile(icon: Icons.record_voice_over_rounded, value: '${p.speakingSeconds ~/ 60}', label: 'Speaking mins', color: AppColors.rose),
          ],
        ),
        const SectionHeader("Today's lesson", subtitle: 'ఈ రోజు పాఠం'),
        Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.go(lesson.route),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Pill('Up next', icon: Icons.bolt_rounded, color: AppColors.seed),
                    const SizedBox(height: 10),
                    Text(lesson.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    Text(lesson.titleTe, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => context.go(lesson.route),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Continue learning'),
                    ),
                  ]),
                ),
                const SizedBox(width: 12),
                ProgressRing(
                  value: p.lessonsCompleted.length / content.lessonPath.length,
                  size: 76,
                  color: AppColors.seed,
                  child: Text(
                    '${(100 * p.lessonsCompleted.length / content.lessonPath.length).round()}%',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const SectionHeader('Word of the day', subtitle: 'ఈ రోజు పదం'),
        _WordOfDayCard(word: word, learned: p.wordsLearned.contains(word.id)),
        const SectionHeader('Sentence of the day', subtitle: 'ఈ రోజు వాక్యం'),
        BilingualTile(en: sentence.en, te: sentence.te, pron: sentence.pron, note: sentence.usage),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => context.go('/speak'),
            icon: const Icon(Icons.mic_rounded),
            label: const Text('Practise speaking it'),
          ),
        ),
        const SectionHeader('Daily quiz', subtitle: '5 ప్రశ్నలు • 2 నిమిషాలు'),
        ModuleCard(
          title: 'Daily Vocabulary Quiz',
          subtitle: 'Earn up to ${5 * Xp.quizCorrectAnswer} XP today',
          icon: Icons.quiz_rounded,
          color: AppColors.saffron,
          onTap: () => context.push('/quiz/daily'),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.name, required this.progress, required this.now, required this.streak});
  final String name;
  final UserProgress progress;
  final DateTime now;
  final int streak;

  String get _greeting {
    final h = now.hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final level = progress.level;
    final mins = progress.todayMinutes(now);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: AppColors.seed.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$_greeting${name.isEmpty ? '' : ', $name'} 👋',
                style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text('ఈ రోజు కూడా ఇంగ్లీష్ నేర్చుకుందాం!', style: t.bodyMedium?.copyWith(color: Colors.white70)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Pill(level.label, icon: Icons.school_rounded, color: Colors.white),
              Pill('🔥 $streak day${streak == 1 ? '' : 's'}', color: Colors.white),
              Pill('${progress.xp} XP', icon: Icons.star_rounded, color: Colors.white),
            ]),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress.levelProgress,
                minHeight: 6,
                color: AppColors.gold,
                backgroundColor: Colors.white24,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              level.next == null ? 'Top level reached!' : '${level.next!.minXp - progress.xp} XP to ${level.next!.label}',
              style: t.bodySmall?.copyWith(color: Colors.white70),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Column(children: [
          ProgressRing(
            value: progress.goalProgress(now),
            size: 84,
            stroke: 9,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$mins', style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              Text('/${progress.dailyGoalMinutes} min', style: t.labelSmall?.copyWith(color: Colors.white70)),
            ]),
          ),
          const SizedBox(height: 6),
          Text('Daily goal', style: t.labelSmall?.copyWith(color: Colors.white)),
        ]),
      ]),
    );
  }
}

class _WordOfDayCard extends ConsumerWidget {
  const _WordOfDayCard({required this.word, required this.learned});
  final VocabWord word;
  final bool learned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(word.en, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                Text('🔊 ${word.pron}', style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.primary)),
              ]),
            ),
            AudioButton(word.en, size: 26),
          ]),
          const SizedBox(height: 8),
          Text(word.te, style: t.titleMedium),
          const SizedBox(height: 8),
          Text('“${word.example}”', style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 12),
          Row(children: [
            AudioButton(word.example, size: 18),
            const Spacer(),
            learned
                ? const Pill('Learned', icon: Icons.check_rounded, color: AppColors.mint)
                : OutlinedButton.icon(
                    onPressed: () => ref.read(progressProvider.notifier).learnWord(word.id),
                    icon: const Icon(Icons.add_task_rounded),
                    label: const Text('I learned it'),
                  ),
          ]),
        ]),
      ),
    );
  }
}
