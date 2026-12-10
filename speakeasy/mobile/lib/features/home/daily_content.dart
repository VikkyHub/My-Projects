import 'dart:math' as math;

import '../../data/models/content_models.dart';

/// Deterministic "of the day" picks: everyone gets the same word/sentence on
/// the same day, and it changes at midnight.
class DailyContent {
  DailyContent(this.content, DateTime now) : _day = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ 86400000;

  final ContentBundle content;
  final int _day;

  VocabWord get wordOfTheDay {
    final words = content.allWords;
    return words[_day % words.length];
  }

  Phrase get sentenceOfTheDay {
    final drills = content.speakingDrills;
    return drills[(_day * 7) % drills.length];
  }

  /// Next lesson in the learning path that is not yet completed.
  String todaysLessonId(Set<String> completed) =>
      content.lessonPath.firstWhere((id) => !completed.contains(id), orElse: () => content.lessonPath.first);

  /// Five vocabulary questions, different every day.
  List<QuizQuestion> dailyQuiz() => vocabQuiz(content.allWords, count: 5, seed: _day);
}

/// Builds "choose the Telugu meaning" questions, alternating with
/// "choose the English word" questions.
List<QuizQuestion> vocabQuiz(List<VocabWord> pool, {int count = 10, int? seed}) {
  if (pool.length < 4) return const [];
  final rnd = math.Random(seed);
  final picked = [...pool]..shuffle(rnd);
  final questions = <QuizQuestion>[];
  for (var i = 0; i < math.min(count, picked.length); i++) {
    final w = picked[i];
    final distractors = ([...pool]..remove(w)..shuffle(rnd)).take(3).toList();
    final reverse = i.isOdd;
    final options = [
      reverse ? w.en : w.te,
      for (final d in distractors) reverse ? d.en : d.te,
    ]..shuffle(rnd);
    questions.add(QuizQuestion(
      question: reverse ? '"${w.te}" ను ఇంగ్లీష్‌లో ఏమంటారు?' : 'What is the Telugu meaning of "${w.en}"?',
      options: options,
      answerIndex: options.indexOf(reverse ? w.en : w.te),
      explainTe: '${w.en} = ${w.te}  •  ${w.example}',
    ));
  }
  return questions;
}

/// Maps a lesson-path id to its route and a display title.
({String route, String title, String titleTe}) lessonInfo(ContentBundle c, String id) {
  if (id == 'alphabet') return (route: '/learn/alphabet', title: 'English Alphabet', titleTe: 'ఇంగ్లీష్ అక్షరాలు');
  if (id.startsWith('tense:')) {
    final t = c.tenses.firstWhere((t) => 'tense:${t.id}' == id);
    return (route: '/learn/tenses/${t.id}', title: t.name, titleTe: t.nameTe);
  }
  if (id.startsWith('grammar:')) {
    final g = c.grammar.firstWhere((g) => 'grammar:${g.id}' == id);
    return (route: '/learn/grammar/${g.id}', title: g.name, titleTe: g.nameTe);
  }
  final l = [...c.basics.lessons, ...c.spoken].firstWhere((l) => l.id == id);
  return (route: '/learn/phrases/${l.id}', title: l.title, titleTe: l.titleTe);
}
