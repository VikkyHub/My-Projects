import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/quiz_view.dart';
import '../../data/models/content_models.dart';
import '../home/daily_content.dart';

/// Full-screen quiz. [kind]: daily | tenses | grammar | vocab | `vocab:<categoryId>`
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key, required this.kind});
  final String kind;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  List<QuizQuestion>? _questions;
  final _seed = DateTime.now().millisecondsSinceEpoch;

  List<QuizQuestion> _build(ContentBundle c) {
    final rnd = math.Random(_seed);
    List<QuizQuestion> sample(List<QuizQuestion> all, int n) => ([...all]..shuffle(rnd)).take(n).toList();
    final k = widget.kind;
    if (k == 'daily') return DailyContent(c, DateTime.now()).dailyQuiz();
    if (k == 'tenses') return sample([for (final t in c.tenses) ...t.quiz], 10);
    if (k == 'grammar') return sample([for (final g in c.grammar) ...g.practice], 10);
    if (k.startsWith('vocab:')) {
      final cat = c.vocabulary.firstWhere((v) => v.id == k.substring(6));
      return vocabQuiz(cat.words, count: 10, seed: _seed);
    }
    return vocabQuiz(c.allWords, count: 10, seed: _seed);
  }

  String get _title => switch (widget.kind) {
        'daily' => 'Daily Quiz',
        'tenses' => 'Tense Challenge',
        'grammar' => 'Grammar Challenge',
        _ => 'Vocabulary Quiz',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: ContentBuilder(builder: (context, c) {
        final q = _questions ??= _build(c);
        return QuizView(questions: q);
      }),
    );
  }
}
