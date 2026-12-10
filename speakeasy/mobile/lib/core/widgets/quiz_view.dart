import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/content_models.dart';
import '../../data/repositories/progress_repository.dart';
import '../services/ads_service.dart';
import '../theme/app_theme.dart';

/// Reusable multiple-choice quiz with instant Telugu feedback.
class QuizView extends ConsumerStatefulWidget {
  const QuizView({super.key, required this.questions, this.onFinished, this.lessonId});
  final List<QuizQuestion> questions;
  final void Function(int correct, int total)? onFinished;
  /// Marked complete when the learner scores 60% or more.
  final String? lessonId;

  @override
  ConsumerState<QuizView> createState() => _QuizViewState();
}

class _QuizViewState extends ConsumerState<QuizView> {
  int _index = 0;
  int? _selected;
  int _correct = 0;
  bool _done = false;

  QuizQuestion get _q => widget.questions[_index];

  void _choose(int i) {
    if (_selected != null) return;
    setState(() {
      _selected = i;
      if (i == _q.answerIndex) _correct++;
    });
  }

  void _next() {
    if (_index + 1 < widget.questions.length) {
      setState(() {
        _index++;
        _selected = null;
      });
      return;
    }
    final total = widget.questions.length;
    ref.read(progressProvider.notifier).recordQuiz(correct: _correct, total: total);
    if (widget.lessonId != null && _correct / total >= 0.6) {
      ref.read(progressProvider.notifier).completeLesson(widget.lessonId!);
    }
    ref.read(adsServiceProvider).onSessionCompleted();
    widget.onFinished?.call(_correct, total);
    setState(() => _done = true);
  }

  void _restart() => setState(() {
        _index = 0;
        _selected = null;
        _correct = 0;
        _done = false;
      });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    if (widget.questions.isEmpty) return const Center(child: Text('No questions yet.'));

    if (_done) {
      final pct = _correct / widget.questions.length;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(pct >= 0.8 ? '🏆' : pct >= 0.6 ? '🎉' : '💪', style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 12),
            Text('$_correct / ${widget.questions.length}', style: t.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              pct >= 0.8
                  ? 'అద్భుతం! మీరు చాలా బాగా చేశారు.'
                  : pct >= 0.6
                      ? 'బాగుంది! ఇంకొంచెం సాధన చేయండి.'
                      : 'పరవాలేదు! పాఠం మళ్ళీ చదివి ప్రయత్నించండి.',
              textAlign: TextAlign.center,
              style: t.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('+${_correct * Xp.quizCorrectAnswer} XP', style: t.titleMedium?.copyWith(color: AppColors.saffron, fontWeight: FontWeight.w800)),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: _restart, icon: const Icon(Icons.replay_rounded), label: const Text('Try again')),
          ]),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          Text('Question ${_index + 1}/${widget.questions.length}', style: t.labelLarge),
          const Spacer(),
          Text('✅ $_correct', style: t.labelLarge),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: (_index + 1) / widget.questions.length, minHeight: 6),
        ),
        const SizedBox(height: 24),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Text(_q.question, key: ValueKey(_index), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < _q.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OptionTile(
              text: _q.options[i],
              state: _selected == null
                  ? _OptionState.idle
                  : i == _q.answerIndex
                      ? _OptionState.correct
                      : i == _selected
                          ? _OptionState.wrong
                          : _OptionState.idle,
              onTap: () => _choose(i),
            ),
          ),
        if (_selected != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (_selected == _q.answerIndex ? AppColors.mint : AppColors.rose).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(_selected == _q.answerIndex ? Icons.check_circle_rounded : Icons.lightbulb_rounded,
                  color: _selected == _q.answerIndex ? AppColors.mint : AppColors.saffron),
              const SizedBox(width: 10),
              Expanded(child: Text(_q.explainTe, style: t.bodyMedium)),
            ]),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _next,
            child: Text(_index + 1 < widget.questions.length ? 'Next' : 'Finish'),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text('Tap an answer', textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: cs.outline)),
        ),
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong }

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.text, required this.state, required this.onTap});
  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = switch (state) {
      _OptionState.correct => AppColors.mint,
      _OptionState.wrong => AppColors.rose,
      _OptionState.idle => cs.outlineVariant,
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: state == _OptionState.idle ? Theme.of(context).cardTheme.color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: state == _OptionState.idle ? 1 : 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            if (state == _OptionState.correct) const Icon(Icons.check_rounded, color: AppColors.mint),
            if (state == _OptionState.wrong) const Icon(Icons.close_rounded, color: AppColors.rose),
          ]),
        ),
      ),
    );
  }
}
