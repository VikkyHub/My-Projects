import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/quiz_view.dart';
import '../../data/models/content_models.dart';
import '../../data/repositories/progress_repository.dart';

Color _groupColor(String g) => switch (g) { 'present' => AppColors.mint, 'past' => AppColors.sky, _ => AppColors.saffron };

class TenseListScreen extends ConsumerWidget {
  const TenseListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completed = ref.watch(progressProvider).lessonsCompleted;
    return Scaffold(
      appBar: AppBar(title: const Text('12 Tenses')),
      bottomNavigationBar: const BannerAdView(),
      body: ContentBuilder(builder: (context, c) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final group in const [('present', 'Present • వర్తమానం'), ('past', 'Past • భూతం'), ('future', 'Future • భవిష్యత్తు')]) ...[
              SectionHeader(group.$2),
              for (final t in c.tenses.where((t) => t.group == group.$1)) ...[
                ModuleCard(
                  title: t.name,
                  subtitle: '${t.nameTe}\n${t.structure['positive']}',
                  icon: Icons.schedule_rounded,
                  color: _groupColor(t.group),
                  badge: completed.contains('tense:${t.id}') ? '✓' : null,
                  onTap: () => context.go('/learn/tenses/${t.id}'),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
        );
      }),
    );
  }
}

class TenseDetailScreen extends ConsumerWidget {
  const TenseDetailScreen({super.key, required this.tenseId});
  final String tenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ContentBuilder(builder: (context, c) {
      final TenseLesson t = c.tenses.firstWhere((t) => t.id == tenseId);
      final color = _groupColor(t.group);
      final text = Theme.of(context).textTheme;
      Widget forms(String key, String label, List<Bilingual> items, IconData icon) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(label, trailing: Icon(icon, color: color)),
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Text(t.structure[key] ?? '', style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700)),
              ),
              for (final e in items) ...[BilingualTile(en: e.en, te: e.te), const SizedBox(height: 8)],
            ],
          );

      return DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(t.name),
            bottom: const TabBar(tabs: [Tab(text: 'Lesson • పాఠం'), Tab(text: 'Quiz • క్విజ్')]),
          ),
          body: TabBarView(children: [
            ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(gradient: AppColors.soft(color), borderRadius: BorderRadius.circular(20)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.nameTe, style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(t.useTe, style: text.bodyMedium?.copyWith(color: Colors.white)),
                ]),
              ),
              forms('positive', 'Positive', t.positive, Icons.add_circle_rounded),
              forms('negative', 'Negative', t.negative, Icons.remove_circle_rounded),
              forms('question', 'Questions', t.question, Icons.help_rounded),
              const SectionHeader('Daily conversation', subtitle: 'రోజువారీ సంభాషణ'),
              for (final line in t.conversation)
                Align(
                  alignment: line.speaker == 'A' ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxWidth: 320),
                    decoration: BoxDecoration(
                      color: line.speaker == 'A'
                          ? Theme.of(context).cardTheme.color
                          : color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(line.en, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(line.te, style: text.bodySmall),
                        ]),
                      ),
                      AudioButton(line.en, size: 18),
                    ]),
                  ),
                ),
              const SizedBox(height: 16),
              Builder(
                builder: (ctx) => FilledButton.icon(
                  onPressed: () => DefaultTabController.of(ctx).animateTo(1),
                  icon: const Icon(Icons.quiz_rounded),
                  label: const Text('Take the quiz'),
                ),
              ),
            ]),
            QuizView(questions: t.quiz, lessonId: 'tense:${t.id}'),
          ]),
        ),
      );
    });
  }
}
