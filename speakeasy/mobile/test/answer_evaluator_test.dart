import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/features/speak/answer_evaluator.dart';

void main() {
  const ev = AnswerEvaluator();
  const movie = ['I watched a movie yesterday.', 'I saw a movie yesterday.', 'Yesterday I watched a movie.'];

  test('exact answer is correct', () {
    final r = ev.evaluate(userAnswer: 'i watched a movie yesterday', acceptedAnswers: movie);
    expect(r.verdict, Verdict.correct);
    expect(r.score, 100);
  });

  test('valid alternative answer is accepted', () {
    final r = ev.evaluate(userAnswer: 'Yesterday I watched a movie', acceptedAnswers: movie);
    expect(r.verdict, Verdict.correct);
  });

  test('contractions and numbers are normalised', () {
    final r = ev.evaluate(userAnswer: "I'm going home", acceptedAnswers: const ['I am going home.']);
    expect(r.verdict, Verdict.correct);
    final r2 = ev.evaluate(
        userAnswer: 'The meeting starts at 10',
        acceptedAnswers: const ['The meeting starts at ten.']);
    expect(r2.verdict, Verdict.correct);
  });

  test('spec example: wrong tense and missing article are explained', () {
    final r = ev.evaluate(
      userAnswer: 'I am watching movie yesterday',
      acceptedAnswers: movie,
      expectedTense: 'simple_past',
    );
    expect(r.verdict, Verdict.incorrect);
    expect(r.correctSentence, 'I watched a movie yesterday.');
    expect(r.issues.map((i) => i.kind), containsAll([IssueKind.tense, IssueKind.article]));
    expect(r.summaryTe, contains('Past Simple Tense'));
  });

  test('small harmless differences are acceptable', () {
    final r = ev.evaluate(
        userAnswer: 'please switch off the light now', acceptedAnswers: const ['Switch off the light.']);
    expect(r.verdict, isNot(Verdict.incorrect));
  });

  test('subject-verb agreement', () {
    final issues = AnswerEvaluator.checkGrammar(AnswerEvaluator.tokens('she go to school'));
    expect(issues.single.kind, IssueKind.agreement);
    expect(issues.single.title, contains('goes'));
  });

  test('did + past form', () {
    final issues = AnswerEvaluator.checkGrammar(AnswerEvaluator.tokens('did you went there'));
    expect(issues.any((i) => i.kind == IssueKind.verbForm), isTrue);
  });

  test('a / an', () {
    expect(AnswerEvaluator.checkGrammar(AnswerEvaluator.tokens('he is a honest man')).first.title,
        contains('an'));
    expect(AnswerEvaluator.checkGrammar(AnswerEvaluator.tokens('she is a university student')), isEmpty);
  });

  test('question word order', () {
    final issues = AnswerEvaluator.checkGrammar(AnswerEvaluator.tokens('where you are going'));
    expect(issues.any((i) => i.kind == IssueKind.wordOrder), isTrue);
  });

  test('future marker with past verb', () {
    final r = ev.evaluate(
        userAnswer: 'I went to the market tomorrow',
        acceptedAnswers: const ['I will go to the market tomorrow.']);
    expect(r.issues.any((i) => i.kind == IssueKind.tense), isTrue);
  });

  test('empty answer', () {
    final r = ev.evaluate(userAnswer: '  ', acceptedAnswers: movie);
    expect(r.verdict, Verdict.incorrect);
    expect(r.score, 0);
  });
}
