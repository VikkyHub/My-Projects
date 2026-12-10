import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/content_models.dart';
import '../../data/repositories/progress_repository.dart';

class VocabularyCategoriesScreen extends ConsumerWidget {
  const VocabularyCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final learned = ref.watch(progressProvider).wordsLearned;
    return Scaffold(
      appBar: AppBar(title: const Text('Vocabulary')),
      bottomNavigationBar: const BannerAdView(),
      body: ContentBuilder(builder: (context, c) {
        final width = MediaQuery.sizeOf(context).width;
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: width >= 720 ? 4 : 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.05,
          ),
          itemCount: c.vocabulary.length,
          itemBuilder: (_, i) {
            final cat = c.vocabulary[i];
            final color = AppColors.accentFor(cat.id);
            final n = cat.words.where((w) => learned.contains(w.id)).length;
            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.go('/learn/vocab/${cat.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(gradient: AppColors.soft(color), borderRadius: BorderRadius.circular(14)),
                      child: Icon(iconFor(cat.icon), color: Colors.white),
                    ),
                    const Spacer(),
                    Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 2),
                    Text(cat.nameTe, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: n / cat.words.length,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.15),
                        minHeight: 5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('$n / ${cat.words.length}', style: Theme.of(context).textTheme.labelSmall),
                  ]),
                ),
              ),
            );
          },
        );
      }),
    );
  }
}

class VocabularyWordsScreen extends ConsumerStatefulWidget {
  const VocabularyWordsScreen({super.key, required this.categoryId});
  final String categoryId;

  @override
  ConsumerState<VocabularyWordsScreen> createState() => _VocabularyWordsScreenState();
}

class _VocabularyWordsScreenState extends ConsumerState<VocabularyWordsScreen> {
  bool _cards = false;

  @override
  Widget build(BuildContext context) {
    final learned = ref.watch(progressProvider).wordsLearned;
    return ContentBuilder(builder: (context, c) {
      final VocabCategory cat = c.vocabulary.firstWhere((v) => v.id == widget.categoryId);
      return Scaffold(
        appBar: AppBar(
          title: Text(cat.name),
          actions: [
            IconButton(
              tooltip: _cards ? 'List' : 'Flashcards',
              icon: Icon(_cards ? Icons.view_list_rounded : Icons.style_rounded),
              onPressed: () => setState(() => _cards = !_cards),
            ),
            IconButton(
              tooltip: 'Quiz',
              icon: const Icon(Icons.quiz_rounded),
              onPressed: () => context.push('/quiz/vocab:${cat.id}'),
            ),
          ],
        ),
        body: _cards
            ? _Flashcards(words: cat.words)
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: cat.words.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final w = cat.words[i];
                  final isLearned = learned.contains(w.id);
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Flexible(
                                child: Text(w.en, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                              ),
                              const SizedBox(width: 8),
                              Text(w.pron, style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                            ]),
                            Text(w.te, style: Theme.of(context).textTheme.bodyLarge),
                            const SizedBox(height: 4),
                            Text(w.example, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
                          ]),
                        ),
                        AudioButton(w.en),
                        IconButton(
                          tooltip: isLearned ? 'Learned' : 'Mark learned',
                          onPressed: () => ref.read(progressProvider.notifier).learnWord(w.id),
                          icon: Icon(
                            isLearned ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            color: isLearned ? AppColors.mint : null,
                          ),
                        ),
                      ]),
                    ),
                  );
                },
              ),
      );
    });
  }
}

/// Swipeable flip cards: English on the front, Telugu + example on the back.
class _Flashcards extends ConsumerStatefulWidget {
  const _Flashcards({required this.words});
  final List<VocabWord> words;

  @override
  ConsumerState<_Flashcards> createState() => _FlashcardsState();
}

class _FlashcardsState extends ConsumerState<_Flashcards> {
  final _flipped = <int>{};

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: PageController(viewportFraction: 0.86),
      itemCount: widget.words.length,
      itemBuilder: (_, i) {
        final w = widget.words[i];
        final back = _flipped.contains(i);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 32),
          child: GestureDetector(
            onTap: () {
              setState(() => back ? _flipped.remove(i) : _flipped.add(i));
              if (!back) ref.read(progressProvider.notifier).learnWord(w.id);
            },
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: back ? 1 : 0),
              duration: const Duration(milliseconds: 350),
              builder: (_, v, _) {
                final showBack = v > 0.5;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateY(3.1416 * v),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(showBack ? 3.1416 : 0),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: showBack ? AppColors.soft(AppColors.mint) : AppColors.heroGradient,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        if (!showBack) ...[
                          Text(w.en, style: const TextStyle(fontSize: 36, color: Colors.white, fontWeight: FontWeight.w900), textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          Text(w.pron, style: const TextStyle(fontSize: 18, color: Colors.white70)),
                          const SizedBox(height: 24),
                          AudioButton(w.en, size: 30, color: Colors.white),
                          const SizedBox(height: 24),
                          const Text('Tap to see meaning • అర్థం కోసం నొక్కండి', style: TextStyle(color: Colors.white70)),
                        ] else ...[
                          Text(w.te, style: const TextStyle(fontSize: 30, color: Colors.white, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                          const SizedBox(height: 20),
                          Text(w.example, style: const TextStyle(fontSize: 18, color: Colors.white), textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          AudioButton(w.example, color: Colors.white),
                        ],
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
