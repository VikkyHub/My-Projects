import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/content_models.dart';
import '../../data/repositories/progress_repository.dart';

enum PhraseModule { basics, spoken }

/// Lesson list for Module 1 (Basics) and Module 2 (Daily Spoken English).
class PhraseModuleScreen extends ConsumerWidget {
  const PhraseModuleScreen({super.key, required this.module});
  final PhraseModule module;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completed = ref.watch(progressProvider).lessonsCompleted;
    final isBasics = module == PhraseModule.basics;
    return Scaffold(
      appBar: AppBar(title: Text(isBasics ? 'English Basics' : 'Daily Spoken English')),
      bottomNavigationBar: const BannerAdView(),
      body: ContentBuilder(builder: (context, c) {
        final lessons = isBasics ? c.basics.lessons : c.spoken;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (isBasics) ...[
              ModuleCard(
                title: 'English Alphabet',
                subtitle: 'ఇంగ్లీష్ అక్షరాలు • A to Z',
                icon: Icons.sort_by_alpha_rounded,
                color: AppColors.sky,
                badge: completed.contains('alphabet') ? '✓' : null,
                onTap: () => context.go('/learn/alphabet'),
              ),
              const SizedBox(height: 12),
            ],
            for (final l in lessons) ...[
              ModuleCard(
                title: l.title,
                subtitle: '${l.titleTe} • ${l.items.length} phrases',
                icon: isBasics ? Icons.waving_hand_rounded : Icons.chat_rounded,
                color: AppColors.accentFor(l.id),
                badge: completed.contains(l.id) ? '✓' : null,
                onTap: () => context.go('/learn/phrases/${l.id}'),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      }),
    );
  }
}

class PhraseLessonScreen extends ConsumerWidget {
  const PhraseLessonScreen({super.key, required this.lessonId});
  final String lessonId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(progressProvider).lessonsCompleted.contains(lessonId);
    return ContentBuilder(builder: (context, c) {
      final PhraseLesson lesson = [...c.basics.lessons, ...c.spoken].firstWhere((l) => l.id == lessonId);
      return Scaffold(
        appBar: AppBar(title: Text(lesson.title)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(lesson.titleTe, style: Theme.of(context).textTheme.titleMedium),
            if (lesson.intro != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.lightbulb_rounded, color: AppColors.saffron),
                  const SizedBox(width: 10),
                  Expanded(child: Text(lesson.intro!)),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            for (final p in lesson.items) ...[
              BilingualTile(
                en: p.en,
                te: p.te,
                pron: p.pron,
                note: [
                  if (p.usage != null) p.usage!,
                  if (p.alternatives.isNotEmpty) 'Also: ${p.alternatives.join(' • ')}',
                ].join('\n'),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () {
                ref.read(progressProvider.notifier).completeLesson(lesson.id);
                ref.read(adsServiceProvider).onSessionCompleted();
                if (!done) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('🎉 Lesson complete! +${Xp.lessonCompleted} XP')),
                  );
                }
                context.pop();
              },
              icon: Icon(done ? Icons.check_rounded : Icons.flag_rounded),
              label: Text(done ? 'Completed • Back' : 'Complete lesson'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => context.go('/speak'),
              icon: const Icon(Icons.mic_rounded),
              label: const Text('Practise speaking these'),
            ),
          ],
        ),
      );
    });
  }
}
