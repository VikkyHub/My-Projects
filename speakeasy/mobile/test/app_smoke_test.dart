import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speakeasy/app.dart';
import 'package:speakeasy/data/repositories/ai_repository.dart';
import 'package:speakeasy/data/repositories/auth_repository.dart';
import 'package:speakeasy/data/repositories/progress_repository.dart';
import 'package:speakeasy/features/speak/answer_evaluator.dart';

class _OfflineAi implements AiRepository {
  @override
  Future<EvaluationResult> evaluate({
    required String teluguSentence,
    required List<String> acceptedAnswers,
    required String userAnswer,
    required EvaluationResult local,
    String? expectedTense,
  }) async =>
      throw Exception('offline');

  @override
  Future<ConversationReply> converse({
    required String scenarioId,
    required String level,
    required List<ChatMessage> history,
  }) async =>
      const ConversationReply(
        reply: 'Nice! What did you do on the weekend?',
        feedback: TurnFeedback(
          hasMistake: true,
          corrected: 'I went to the movies.',
          explanationTe: 'గతంలో జరిగింది కాబట్టి went వాడాలి.',
        ),
        suggestedLevel: 'beginner',
      );
}

class _NoAuth extends AuthNotifier {
  @override
  Future<AuthUser?> build() async => null;
}

Future<void> _pumpApp(WidgetTester tester, {Size size = const Size(412, 915)}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'onboarded': true, 'displayName': 'Ravi'});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      aiRepositoryProvider.overrideWithValue(_OfflineAi()),
      authProvider.overrideWith(_NoAuth.new),
    ],
    child: const SpeakEasyApp(),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('dashboard shows stats and daily content', (tester) async {
    await _pumpApp(tester);
    expect(find.textContaining('Ravi'), findsOneWidget);
    expect(find.text('Day streak'), findsOneWidget);
    expect(find.text('Words learned'), findsOneWidget);
    expect(find.text('Continue learning'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Daily Vocabulary Quiz'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Word of the day'), findsOneWidget);
  });

  testWidgets('all bottom tabs open', (tester) async {
    await _pumpApp(tester);
    for (final (tab, expected) in [
      ('Learn', 'Module 1: English Basics'),
      ('Speak', 'Speaking Practice'),
      ('Practice', 'AI English Conversation'),
      ('Profile', 'Daily goal'),
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(find.text(expected), findsWidgets, reason: tab);
    }
  });

  testWidgets('learn modules open: tenses, grammar, vocab', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Learn').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Module 4: Tenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simple Past'));
    await tester.pumpAndSettle();
    expect(find.text('I watched a movie yesterday.'), findsWidgets);
    await tester.tap(find.text('Quiz • క్విజ్'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('watched'));
    await tester.pumpAndSettle();
    expect(find.textContaining('simple past'), findsWidgets);
  });

  testWidgets('speaking practice gives Telugu feedback for a typed answer', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Speak').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type instead'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'I am watching movie yesterday');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Correct sentence • సరైన వాక్యం'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Retry'), 200, scrollable: find.ancestor(of: find.text('Correct sentence • సరైన వాక్యం'), matching: find.byType(Scrollable)).first);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('AI conversation shows reply and correction', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Talking with Friends'));
    await tester.pumpAndSettle();
    expect(find.text('Hey! Long time no see. How have you been?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'I go to movies');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Nice! What did you do on the weekend?'), findsOneWidget);
    expect(find.text('I went to the movies.'), findsOneWidget);
  });

  testWidgets('tablet layout uses a navigation rail', (tester) async {
    await _pumpApp(tester, size: const Size(1024, 1366));
    expect(find.byType(NavigationRail), findsOneWidget);
  });
}
