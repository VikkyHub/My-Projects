import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/progress_repository.dart';

class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  String? _level;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(progressProvider);
    final level = _level ?? p.level.conversationLevel;
    return Scaffold(
      appBar: AppBar(title: const Text('Practice')),
      bottomNavigationBar: const BannerAdView(),
      body: ContentBuilder(builder: (context, c) {
        final width = MediaQuery.sizeOf(context).width;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const SectionHeader('AI English Conversation', subtitle: 'AI తో నిజమైన సంభాషణ సాధన'),
            SegmentedButton<String>(
              segments: [
                for (final l in c.levels) ButtonSegment(value: l.id, label: Text(l.name)),
              ],
              selected: {level},
              onSelectionChanged: (s) => setState(() => _level = s.first),
            ),
            const SizedBox(height: 6),
            Text(c.levels.firstWhere((l) => l.id == level).descTe, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: width >= 720 ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                for (final s in c.scenarios)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/conversation/${s.id}?level=$level'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: AppColors.soft(AppColors.accentFor(s.id)),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(iconFor(s.icon), color: Colors.white),
                          ),
                          const Spacer(),
                          Text(s.title, style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 2),
                          Text(s.titleTe, style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
            const SectionHeader('Quizzes', subtitle: 'క్విజ్‌లు'),
            ModuleCard(
              title: 'Daily Quiz',
              subtitle: '5 vocabulary questions • ప్రతి రోజు కొత్తవి',
              icon: Icons.today_rounded,
              color: AppColors.saffron,
              onTap: () => context.push('/quiz/daily'),
            ),
            const SizedBox(height: 10),
            ModuleCard(
              title: 'Tense Challenge',
              subtitle: 'Mixed questions from all 12 tenses',
              icon: Icons.schedule_rounded,
              color: AppColors.sky,
              onTap: () => context.push('/quiz/tenses'),
            ),
            const SizedBox(height: 10),
            ModuleCard(
              title: 'Grammar Challenge',
              subtitle: 'Mixed grammar practice questions',
              icon: Icons.account_tree_rounded,
              color: AppColors.seed,
              onTap: () => context.push('/quiz/grammar'),
            ),
            const SizedBox(height: 10),
            ModuleCard(
              title: 'Vocabulary Mix',
              subtitle: '10 words from every category',
              icon: Icons.style_rounded,
              color: AppColors.rose,
              onTap: () => context.push('/quiz/vocab'),
            ),
            const SizedBox(height: 10),
            ModuleCard(
              title: 'Speaking Drill',
              subtitle: 'Telugu → spoken English with instant feedback',
              icon: Icons.mic_rounded,
              color: AppColors.mint,
              onTap: () => context.go('/speak'),
            ),
          ],
        );
      }),
    );
  }
}
