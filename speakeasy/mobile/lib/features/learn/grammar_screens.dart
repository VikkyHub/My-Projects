import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/quiz_view.dart';
import '../../data/repositories/progress_repository.dart';

class GrammarListScreen extends ConsumerWidget {
  const GrammarListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completed = ref.watch(progressProvider).lessonsCompleted;
    return Scaffold(
      appBar: AppBar(title: const Text('English Grammar')),
      bottomNavigationBar: const BannerAdView(),
      body: ContentBuilder(builder: (context, c) {
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: c.grammar.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            final g = c.grammar[i];
            return ModuleCard(
              title: g.name,
              subtitle: g.nameTe,
              icon: Icons.account_tree_rounded,
              color: AppColors.accentFor(g.id),
              badge: completed.contains('grammar:${g.id}') ? '✓' : null,
              onTap: () => context.go('/learn/grammar/${g.id}'),
            );
          },
        );
      }),
    );
  }
}

class GrammarDetailScreen extends ConsumerWidget {
  const GrammarDetailScreen({super.key, required this.topicId});
  final String topicId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ContentBuilder(builder: (context, c) {
      final g = c.grammar.firstWhere((g) => g.id == topicId);
      final t = Theme.of(context).textTheme;
      return DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(g.name),
            bottom: const TabBar(tabs: [Tab(text: 'Lesson • పాఠం'), Tab(text: 'Practice • సాధన')]),
          ),
          body: TabBarView(children: [
            ListView(padding: const EdgeInsets.all(16), children: [
              _InfoBlock(icon: Icons.translate_rounded, color: AppColors.seed, title: 'తెలుగులో వివరణ', body: g.explainTe),
              _InfoBlock(icon: Icons.menu_book_rounded, color: AppColors.sky, title: 'Definition', body: g.definition),
              _InfoBlock(icon: Icons.functions_rounded, color: AppColors.saffron, title: 'Formula', body: g.formula, mono: true),
              const SectionHeader('Examples', subtitle: 'ఉదాహరణలు'),
              for (final e in g.examples) ...[BilingualTile(en: e.en, te: e.te), const SizedBox(height: 8)],
              const SectionHeader('Common mistakes', subtitle: 'సాధారణ తప్పులు'),
              for (final m in g.mistakes)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.close_rounded, color: AppColors.rose, size: 20),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(m.wrong,
                              style: t.bodyLarge?.copyWith(decoration: TextDecoration.lineThrough, color: AppColors.rose)),
                        ),
                      ]),
                      const SizedBox(height: 6),
                      Row(children: [
                        const Icon(Icons.check_rounded, color: AppColors.mint, size: 20),
                        const SizedBox(width: 6),
                        Expanded(child: Text(m.right, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700))),
                        AudioButton(m.right, size: 18),
                      ]),
                      const SizedBox(height: 6),
                      Text(m.whyTe, style: t.bodyMedium),
                    ]),
                  ),
                ),
              const SizedBox(height: 16),
              Builder(
                builder: (ctx) => FilledButton.icon(
                  onPressed: () => DefaultTabController.of(ctx).animateTo(1),
                  icon: const Icon(Icons.quiz_rounded),
                  label: const Text('Practice questions'),
                ),
              ),
            ]),
            QuizView(questions: g.practice, lessonId: 'grammar:${g.id}'),
          ]),
        ),
      );
    });
  }
}

class _InfoBlock extends StatelessWidget {
  const _InfoBlock({required this.icon, required this.color, required this.title, required this.body, this.mono = false});
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: color)),
                const SizedBox(height: 4),
                Text(body, style: TextStyle(fontFamily: mono ? 'monospace' : null, fontSize: 15, height: 1.4)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
