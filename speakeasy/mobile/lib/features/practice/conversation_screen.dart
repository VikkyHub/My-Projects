import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/api_client.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/content_models.dart';
import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/progress_repository.dart';

/// AI role-play conversation with polite corrections in Telugu.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.scenarioId, required this.level});
  final String scenarioId;
  final String level;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <ChatMessage>[];
  late String _level = widget.level;
  bool _sending = false;
  bool _listening = false;
  String? _error;
  late final SpeechService _speech;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _speech.cancel();
    super.dispose();
  }

  void _start(Scenario s) {
    if (_messages.isNotEmpty) return;
    _messages.add(ChatMessage(fromUser: false, text: s.opening));
  }

  Future<void> _send(String text) async {
    text = text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _messages.add(ChatMessage(fromUser: true, text: text));
      _sending = true;
      _error = null;
      _input.clear();
    });
    _scrollDown();
    try {
      final reply = await ref.read(aiRepositoryProvider).converse(
            scenarioId: widget.scenarioId,
            level: _level,
            history: _messages,
          );
      if (!mounted) return;
      setState(() {
        // Attach feedback to the user's last message.
        _messages[_messages.length - 1] = ChatMessage(fromUser: true, text: text, feedback: reply.feedback);
        _messages.add(ChatMessage(fromUser: false, text: reply.reply));
        if (reply.suggestedLevel != _level) {
          _level = reply.suggestedLevel;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Great progress! Level changed to ${_level[0].toUpperCase()}${_level.substring(1)} 🚀')),
          );
        }
      });
      ref.read(progressProvider.notifier).addXp(Xp.conversationTurn);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollDown();
    }
  }

  Future<void> _toggleMic() async {
    final speech = _speech;
    if (_listening) {
      await speech.stop();
      setState(() => _listening = false);
      return;
    }
    final start = DateTime.now();
    final ok = await speech.listen(
      onText: (t) => setState(() => _input.text = t),
      onDone: (t) {
        setState(() => _listening = false);
        ref.read(progressProvider.notifier).addStudyTime(DateTime.now().difference(start).inSeconds, speaking: true);
        _send(t);
      },
    );
    setState(() => _listening = ok);
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 200,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ContentBuilder(builder: (context, c) {
      final s = c.scenarios.firstWhere((s) => s.id == widget.scenarioId);
      _start(s);
      return Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.title),
            Text('${s.titleTe} • $_level', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        body: Column(children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.seed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text('🎯 Goal: ${s.goal}', style: Theme.of(context).textTheme.bodyMedium),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == _messages.length) return const _TypingBubble();
                return _Bubble(message: _messages[i]);
              },
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_error!, style: const TextStyle(color: AppColors.rose)),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(children: [
                IconButton.filledTonal(
                  onPressed: _sending ? null : _toggleMic,
                  icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
                  color: _listening ? AppColors.rose : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: const InputDecoration(hintText: 'Reply in English…', isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : () => _send(_input.text),
                  icon: const Icon(Icons.send_rounded),
                ),
              ]),
            ),
          ),
        ]),
      );
    });
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = message.fromUser;
    final fb = message.feedback;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        child: Column(crossAxisAlignment: user ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            decoration: BoxDecoration(
              gradient: user ? AppColors.heroGradient : null,
              color: user ? null : Theme.of(context).cardTheme.color,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(user ? 18 : 4),
                bottomRight: Radius.circular(user ? 4 : 18),
              ),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(message.text,
                    style: TextStyle(color: user ? Colors.white : cs.onSurface, fontSize: 16, height: 1.35)),
              ),
              if (!user) AudioButton(message.text, size: 18),
              if (user) const SizedBox(width: 8),
            ]),
          ),
          if (fb != null && (fb.hasMistake || fb.naturalAlternative != null))
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (fb.hasMistake ? AppColors.saffron : AppColors.mint).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (fb.hasMistake && fb.corrected != null) ...[
                  Row(children: [
                    const Icon(Icons.auto_fix_high_rounded, size: 16, color: AppColors.saffron),
                    const SizedBox(width: 6),
                    Flexible(child: Text(fb.corrected!, style: const TextStyle(fontWeight: FontWeight.w700))),
                    AudioButton(fb.corrected!, size: 16),
                  ]),
                ],
                if (fb.explanationTe != null) ...[
                  const SizedBox(height: 4),
                  Text(fb.explanationTe!),
                ],
                if (fb.naturalAlternative != null) ...[
                  const SizedBox(height: 4),
                  Text('💬 More natural: ${fb.naturalAlternative}', style: const TextStyle(fontStyle: FontStyle.italic)),
                ],
              ]),
            )
          else
            const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: Theme.of(context).cardTheme.color, borderRadius: BorderRadius.circular(18)),
          child: const SizedBox(width: 36, child: LinearProgressIndicator()),
        ),
      );
}
