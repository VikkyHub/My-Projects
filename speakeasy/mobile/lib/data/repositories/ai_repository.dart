import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/api_client.dart';
import '../../features/speak/answer_evaluator.dart';

class ChatMessage {
  const ChatMessage({required this.fromUser, required this.text, this.feedback});
  final bool fromUser;
  final String text;
  /// AI feedback attached to a *user* message.
  final TurnFeedback? feedback;

  Map<String, dynamic> toJson() => {'role': fromUser ? 'user' : 'assistant', 'content': text};
}

class TurnFeedback {
  const TurnFeedback({
    required this.hasMistake,
    this.corrected,
    this.explanationTe,
    this.naturalAlternative,
  });

  final bool hasMistake;
  final String? corrected;
  final String? explanationTe;
  final String? naturalAlternative;

  factory TurnFeedback.fromJson(Map<String, dynamic> j) => TurnFeedback(
        hasMistake: j['hasMistake'] as bool? ?? false,
        corrected: j['corrected'] as String?,
        explanationTe: j['explanationTe'] as String?,
        naturalAlternative: j['naturalAlternative'] as String?,
      );
}

class ConversationReply {
  const ConversationReply({required this.reply, required this.feedback, required this.suggestedLevel});
  final String reply;
  final TurnFeedback feedback;
  final String suggestedLevel;
}

/// AI features served by the backend (the API key never ships in the app).
class AiRepository {
  AiRepository(this._api);
  final ApiClient _api;

  /// AI review of a spoken answer; accepts any grammatically valid paraphrase.
  Future<EvaluationResult> evaluate({
    required String teluguSentence,
    required List<String> acceptedAnswers,
    required String userAnswer,
    required EvaluationResult local,
    String? expectedTense,
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>('/api/practice/evaluate', data: {
      'teluguSentence': teluguSentence,
      'acceptedAnswers': acceptedAnswers,
      'userAnswer': userAnswer,
      'expectedTense': ?expectedTense,
    });
    final j = res.data!;
    final ok = j['isCorrect'] as bool? ?? false;
    final issues = [
      for (final i in ((j['issues'] as List?) ?? const []).cast<Map<String, dynamic>>())
        GrammarIssue(IssueKind.tense, i['title'] as String? ?? '', i['explanationTe'] as String? ?? ''),
    ];
    return EvaluationResult(
      verdict: ok ? (j['isPerfect'] == true ? Verdict.correct : Verdict.acceptable) : Verdict.incorrect,
      score: (j['score'] as num?)?.round() ?? local.score,
      userSentence: userAnswer,
      correctSentence: j['correctSentence'] as String? ?? local.correctSentence,
      issues: issues.isEmpty ? local.issues : issues,
      missingWords: local.missingWords,
      extraWords: local.extraWords,
      explanationTe: j['explanationTe'] as String?,
      betterAlternative: j['naturalAlternative'] as String?,
      fromAi: true,
    );
  }

  Future<ConversationReply> converse({
    required String scenarioId,
    required String level,
    required List<ChatMessage> history,
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>('/api/conversation/reply', data: {
      'scenarioId': scenarioId,
      'level': level,
      'messages': [for (final m in history) m.toJson()],
    });
    final j = res.data!;
    return ConversationReply(
      reply: j['reply'] as String,
      feedback: TurnFeedback.fromJson((j['feedback'] as Map).cast<String, dynamic>()),
      suggestedLevel: j['suggestedLevel'] as String? ?? level,
    );
  }
}

final aiRepositoryProvider = Provider((ref) => AiRepository(ref.watch(apiClientProvider)));
