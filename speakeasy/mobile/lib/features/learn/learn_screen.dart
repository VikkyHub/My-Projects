import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/progress_repository.dart';

class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Learn')),
      bottomNavigationBar: const BannerAdView(),
      body: ContentBuilder(builder: (context, c) {
        double done(Iterable<String> ids) {
          final list = ids.toList();
          return list.isEmpty ? 0 : list.where(p.lessonsCompleted.contains).length / list.length;
        }

        final basicsIds = ['alphabet', for (final l in c.basics.lessons) l.id];
        final words = c.allWords;
        final modules = [
          (
            n: 1, title: 'English Basics', te: 'ఇంగ్లీష్ ప్రాథమికాలు • అక్షరాలు, పలకరింపులు, పరిచయం',
            icon: Icons.abc_rounded, color: AppColors.sky, route: '/learn/basics', progress: done(basicsIds),
          ),
          (
            n: 2, title: 'Daily Spoken English', te: 'రోజువారీ మాటలు • తెలుగు → ఇంగ్లీష్',
            icon: Icons.forum_rounded, color: AppColors.mint, route: '/learn/spoken', progress: done(c.spoken.map((l) => l.id)),
          ),
          (
            n: 3, title: 'English Grammar', te: 'వ్యాకరణం • ${c.grammar.length} అంశాలు',
            icon: Icons.account_tree_rounded, color: AppColors.seed, route: '/learn/grammar',
            progress: done(c.grammar.map((g) => 'grammar:${g.id}')),
          ),
          (
            n: 4, title: 'Tenses', te: 'కాలాలు • మొత్తం 12',
            icon: Icons.schedule_rounded, color: AppColors.saffron, route: '/learn/tenses',
            progress: done(c.tenses.map((t) => 'tense:${t.id}')),
          ),
          (
            n: 5, title: 'Vocabulary', te: 'పదజాలం • ${words.length} పదాలు, ${c.vocabulary.length} విభాగాలు',
            icon: Icons.style_rounded, color: AppColors.rose, route: '/learn/vocab',
            progress: words.where((w) => p.wordsLearned.contains(w.id)).length / words.length,
          ),
        ];
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: modules.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final m = modules[i];
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 300 + i * 80),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(offset: Offset(0, 20 * (1 - v)), child: child),
              ),
              child: ModuleCard(
                title: 'Module ${m.n}: ${m.title}',
                subtitle: m.te,
                icon: m.icon,
                color: m.color,
                progress: m.progress,
                onTap: () => context.go(m.route),
              ),
            );
          },
        );
      }),
    );
  }
}
