import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/progress_repository.dart';

class AlphabetScreen extends ConsumerWidget {
  const AlphabetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(progressProvider).lessonsCompleted.contains('alphabet');
    return Scaffold(
      appBar: AppBar(title: const Text('English Alphabet')),
      body: ContentBuilder(builder: (context, c) {
        final width = MediaQuery.sizeOf(context).width;
        return CustomScrollView(slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Text(
                'అక్షరం మీద నొక్కి ఉచ్చారణ వినండి. ఆరెంజ్ రంగులో ఉన్నవి అచ్చులు (Vowels): A, E, I, O, U.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid.count(
              crossAxisCount: width >= 720 ? 6 : 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.85,
              children: [
                for (final a in c.basics.alphabet)
                  Card(
                    color: a.isVowel ? AppColors.saffron.withValues(alpha: 0.15) : null,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => ref.read(ttsServiceProvider).speak('${a.letter}. ${a.letter} for ${a.exampleWord}'),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('${a.letter} ${a.letter.toLowerCase()}',
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                          Text(a.teName, style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(a.exampleWord, style: Theme.of(context).textTheme.bodySmall),
                          Text(a.examplePron, style: Theme.of(context).textTheme.labelSmall),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: FilledButton.icon(
                onPressed: done ? null : () => ref.read(progressProvider.notifier).completeLesson('alphabet'),
                icon: Icon(done ? Icons.check_rounded : Icons.flag_rounded),
                label: Text(done ? 'Completed' : 'Mark as completed'),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}
