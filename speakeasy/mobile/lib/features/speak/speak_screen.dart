import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/ads_service.dart';
import '../../core/services/speech_service.dart';
import '../../core/services/tts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/content_models.dart';
import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/progress_repository.dart';
import 'answer_evaluator.dart';

/// Speaking Practice: see a Telugu sentence, say it in English, get feedback.
class SpeakScreen extends ConsumerWidget {
  const SpeakScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Speaking Practice')),
      body: ContentBuilder(builder: (context, c) => _SpeakingSession(drills: c.speakingDrills)),
    );
  }
}

enum _Phase { ready, listening, checking, result }

class _SpeakingSession extends ConsumerStatefulWidget {
  const _SpeakingSession({required this.drills});
  final List<Phrase> drills;

  @override
  ConsumerState<_SpeakingSession> createState() => _SpeakingSessionState();
}

class _SpeakingSessionState extends ConsumerState<_SpeakingSession> {
  final _rnd = math.Random();
  final _typed = TextEditingController();
  int _level = 0; // 0 = all
  late List<Phrase> _queue;
  int _i = 0;
  _Phase _phase = _Phase.ready;
  String _transcript = '';
  EvaluationResult? _result;
  bool _aiChecking = false;
  bool _showHint = false;
  bool _typing = false;
  DateTime? _listenStart;
  int _attempts = 0;
  int _sessionCorrect = 0;

  late final SpeechService _speech;

  Phrase get _current => _queue[_i];

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
    _buildQueue();
  }

  @override
  void dispose() {
    _typed.dispose();
    _speech.cancel();
    super.dispose();
  }

  void _buildQueue() {
    final pool = _level == 0 ? widget.drills : widget.drills.where((d) => d.level == _level).toList();
    _queue = [...(pool.isEmpty ? widget.drills : pool)]..shuffle(_rnd);
    _i = 0;
    _reset();
  }

  void _reset() {
    _phase = _Phase.ready;
    _transcript = '';
    _result = null;
    _showHint = false;
    _aiChecking = false;
    _typed.clear();
  }

  Future<void> _startListening() async {
    final speech = _speech;
    setState(() {
      _phase = _Phase.listening;
      _transcript = '';
      _result = null;
    });
    _listenStart = DateTime.now();
    final ok = await speech.listen(
      onText: (t) => setState(() => _transcript = t),
      onDone: _evaluate,
    );
    if (!ok && mounted) {
      setState(() {
        _phase = _Phase.ready;
        _typing = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('మైక్ అందుబాటులో లేదు. దయచేసి టైప్ చేయండి. (Microphone unavailable — type your answer)'),
      ));
    }
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (_phase == _Phase.listening) _evaluate(_transcript);
  }

  Future<void> _evaluate(String answer) async {
    if (_phase == _Phase.checking || _phase == _Phase.result) return;
    if (_listenStart != null) {
      final secs = DateTime.now().difference(_listenStart!).inSeconds;
      ref.read(progressProvider.notifier).addStudyTime(math.max(secs, 1), speaking: true);
      _listenStart = null;
    }
    setState(() => _phase = _Phase.checking);

    final phrase = _current;
    final local = const AnswerEvaluator().evaluate(
      userAnswer: answer,
      acceptedAnswers: phrase.acceptedAnswers,
      expectedTense: phrase.tense,
    );
    setState(() {
      _result = local;
      _phase = _Phase.result;
      _aiChecking = local.verdict != Verdict.correct && answer.trim().isNotEmpty;
    });
    _attempts++;

    var finalResult = local;
    // Ask the AI only when the offline checker is not sure: it can accept
    // valid paraphrases and give richer Telugu explanations.
    if (_aiChecking) {
      try {
        finalResult = await ref.read(aiRepositoryProvider).evaluate(
              teluguSentence: phrase.te,
              acceptedAnswers: phrase.acceptedAnswers,
              userAnswer: answer,
              local: local,
              expectedTense: phrase.tense,
            );
      } catch (_) {
        // Offline: keep the local verdict.
      }
      if (!mounted) return;
      setState(() {
        _result = finalResult;
        _aiChecking = false;
      });
    }
    ref.read(progressProvider.notifier).recordSpeaking(passed: finalResult.passed);
    if (finalResult.passed) _sessionCorrect++;
  }

  void _next() {
    setState(() {
      _i = (_i + 1) % _queue.length;
      _reset();
    });
    if (_attempts > 0 && _attempts % 8 == 0) ref.read(adsServiceProvider).onSessionCompleted();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final phrase = _current;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, label) in const ['All', 'Beginner', 'Intermediate', 'Advanced'].indexed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _level == i,
                  onSelected: (_) => setState(() {
                    _level = i;
                    _buildQueue();
                  }),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Text('Sentence ${_i + 1} of ${_queue.length}', style: t.labelLarge),
          const Spacer(),
          Pill('✅ $_sessionCorrect / $_attempts', color: AppColors.mint),
        ]),
        const SizedBox(height: 12),

        // Prompt card
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a), child: child),
          ),
          child: Container(
            key: ValueKey(phrase.id),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(28)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  const Text('ఇంగ్లీష్‌లో చెప్పండి', style: TextStyle(color: Colors.white70)),
                  if (phrase.tense != null) Pill(_tenseLabel(phrase.tense!), color: Colors.white),
                ],
              ),
              const SizedBox(height: 12),
              Text(phrase.te, style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.4)),
              const SizedBox(height: 12),
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 250),
                crossFadeState: _showHint ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                firstChild: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => setState(() => _showHint = true),
                  icon: const Icon(Icons.lightbulb_outline_rounded),
                  label: const Text('Hint'),
                ),
                secondChild: Text(
                  'Starts with: "${phrase.en.split(' ').take(2).join(' ')} …"',
                  style: const TextStyle(color: Colors.white, fontStyle: FontStyle.italic),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 24),

        // Input
        if (_phase != _Phase.result) ...[
          if (!_typing) ...[
            Center(
              child: _MicButton(
                listening: _phase == _Phase.listening,
                busy: _phase == _Phase.checking,
                onTap: _phase == _Phase.listening ? _stopListening : _startListening,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                _phase == _Phase.listening
                    ? (_transcript.isEmpty ? 'Listening… మాట్లాడండి' : _transcript)
                    : 'Tap the mic and speak • మైక్ నొక్కి మాట్లాడండి',
                textAlign: TextAlign.center,
                style: t.titleMedium?.copyWith(color: _transcript.isEmpty ? cs.onSurfaceVariant : cs.onSurface),
              ),
            ),
          ] else
            TextField(
              controller: _typed,
              textInputAction: TextInputAction.done,
              onSubmitted: _evaluate,
              decoration: InputDecoration(
                hintText: 'Type the English sentence',
                suffixIcon: IconButton(icon: const Icon(Icons.send_rounded), onPressed: () => _evaluate(_typed.text)),
              ),
            ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _typing = !_typing),
              icon: Icon(_typing ? Icons.mic_rounded : Icons.keyboard_rounded),
              label: Text(_typing ? 'Speak instead' : 'Type instead'),
            ),
          ),
        ],

        if (_phase == _Phase.result && _result != null) ...[
          _ResultCard(result: _result!, aiChecking: _aiChecking),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(_reset),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Retry'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _next,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Next'),
              ),
            ),
          ]),
        ],
      ],
    );
  }
}

String _tenseLabel(String id) => id
    .split('_')
    .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
    .join(' ');

class _MicButton extends StatefulWidget {
  const _MicButton({required this.listening, required this.busy, required this.onTap});
  final bool listening;
  final bool busy;
  final VoidCallback onTap;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didUpdateWidget(_MicButton old) {
    super.didUpdateWidget(old);
    widget.listening ? _pulse.repeat() : _pulse.reset();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.listening ? AppColors.rose : AppColors.seed;
    return Semantics(
      button: true,
      label: widget.listening ? 'Stop recording' : 'Start speaking',
      child: GestureDetector(
        onTap: widget.busy ? null : widget.onTap,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, child) => Stack(alignment: Alignment.center, children: [
            if (widget.listening)
              for (final offset in [0.0, 0.5])
                Builder(builder: (_) {
                  final v = (_pulse.value + offset) % 1;
                  return Container(
                    width: 96 + 70 * v,
                    height: 96 + 70 * v,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.25 * (1 - v))),
                  );
                }),
            child!,
          ]),
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.soft(color),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: widget.busy
                ? const Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator(color: Colors.white))
                : Icon(widget.listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 44),
          ),
        ),
      ),
    );
  }
}

class _ResultCard extends ConsumerWidget {
  const _ResultCard({required this.result, required this.aiChecking});
  final EvaluationResult result;
  final bool aiChecking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final (color, title, emoji) = switch (result.verdict) {
      Verdict.correct => (AppColors.mint, 'Excellent!', '🎉'),
      Verdict.acceptable => (AppColors.sky, 'Good! Correct meaning', '👍'),
      Verdict.incorrect => (AppColors.saffron, 'Almost there — let\'s fix it', '💡'),
    };

    Widget row(String label, String text, {Color? c, bool audio = false}) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: t.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Row(children: [
              Expanded(child: Text(text, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: c))),
              if (audio) AudioButton(text),
            ]),
          ]),
        );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      builder: (_, s, child) => Transform.scale(scale: s, child: child),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: color, width: 2)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: color))),
              ProgressRing(
                value: result.score / 100,
                size: 52,
                stroke: 6,
                color: color,
                child: Text('${result.score}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ]),
            row('Your sentence • మీ వాక్యం', result.userSentence.isEmpty ? '—' : result.userSentence,
                c: result.passed ? null : AppColors.rose),
            row('Correct sentence • సరైన వాక్యం', result.correctSentence, c: AppColors.mint, audio: true),
            if (result.betterAlternative != null && result.betterAlternative != result.correctSentence)
              row('More natural • మరింత సహజంగా', result.betterAlternative!, audio: true),
            if (result.missingWords.isNotEmpty && !result.passed) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Text('Missing: ', style: t.labelMedium),
                for (final w in result.missingWords) Pill(w, color: AppColors.saffron),
              ]),
            ],
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('వివరణ (Explanation)', style: t.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(result.summaryTe, style: t.bodyLarge?.copyWith(height: 1.5)),
              ]),
            ),
            if (aiChecking)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Row(children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('AI tutor is reviewing your answer…'),
                ]),
              )
            else if (result.fromAi)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Pill('Checked by AI tutor', icon: Icons.auto_awesome_rounded, color: AppColors.seed),
              ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => ref.read(ttsServiceProvider).speak(result.correctSentence, slow: true),
              icon: const Icon(Icons.slow_motion_video_rounded),
              label: const Text('Listen slowly'),
            ),
          ]),
        ),
      ),
    );
  }
}
