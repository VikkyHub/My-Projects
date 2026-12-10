/// Content models shared by every learning module.
///
/// The JSON files in `assets/content/` are the single source of truth: the
/// app bundles them for offline use and the backend seeds PostgreSQL from the
/// very same files, so the schema here mirrors `backend/.../Content/*.cs`.
library;

/// A Telugu ⇄ English sentence or phrase. Used by Basics, Daily Spoken
/// English and the Speaking Practice drills.
class Phrase {
  const Phrase({
    required this.id,
    required this.te,
    required this.en,
    required this.pron,
    this.alternatives = const [],
    this.usage,
    this.level = 1,
    this.tense,
  });

  final String id;
  final String te;
  final String en;
  /// English pronunciation written in Telugu script.
  final String pron;
  /// Other grammatically valid answers that must be accepted.
  final List<String> alternatives;
  final String? usage;
  final int level;
  final String? tense;

  List<String> get acceptedAnswers => [en, ...alternatives];

  factory Phrase.fromJson(Map<String, dynamic> j, {String? fallbackId}) => Phrase(
        id: (j['id'] as String?) ?? fallbackId ?? j['en'] as String,
        te: j['te'] as String,
        en: j['en'] as String,
        pron: (j['pron'] as String?) ?? '',
        alternatives: ((j['alt'] as List?) ?? const []).cast<String>(),
        usage: j['usage'] as String?,
        level: (j['level'] as int?) ?? 1,
        tense: j['tense'] as String?,
      );
}

class PhraseLesson {
  const PhraseLesson({
    required this.id,
    required this.title,
    required this.titleTe,
    required this.items,
    this.intro,
  });

  final String id;
  final String title;
  final String titleTe;
  final String? intro;
  final List<Phrase> items;

  factory PhraseLesson.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    final items = (j['items'] as List).cast<Map<String, dynamic>>();
    return PhraseLesson(
      id: id,
      title: j['title'] as String,
      titleTe: j['titleTe'] as String,
      intro: j['intro'] as String?,
      items: [
        for (var i = 0; i < items.length; i++)
          Phrase.fromJson(items[i], fallbackId: '$id-$i'),
      ],
    );
  }
}

class AlphabetLetter {
  const AlphabetLetter(this.letter, this.teName, this.exampleWord, this.examplePron);
  final String letter;
  final String teName;
  final String exampleWord;
  final String examplePron;

  bool get isVowel => 'AEIOU'.contains(letter);
}

class BasicsContent {
  const BasicsContent({required this.alphabet, required this.lessons});
  final List<AlphabetLetter> alphabet;
  final List<PhraseLesson> lessons;

  factory BasicsContent.fromJson(Map<String, dynamic> j) => BasicsContent(
        alphabet: [
          for (final a in (j['alphabet'] as List).cast<List>())
            AlphabetLetter(a[0] as String, a[1] as String, a[2] as String, a[3] as String),
        ],
        lessons: [
          for (final l in (j['lessons'] as List).cast<Map<String, dynamic>>())
            PhraseLesson.fromJson(l),
        ],
      );
}

class VocabWord {
  const VocabWord({
    required this.id,
    required this.en,
    required this.te,
    required this.pron,
    required this.example,
    required this.categoryId,
  });

  final String id;
  final String en;
  final String te;
  final String pron;
  final String example;
  final String categoryId;
}

class VocabCategory {
  const VocabCategory({
    required this.id,
    required this.name,
    required this.nameTe,
    required this.icon,
    required this.words,
  });

  final String id;
  final String name;
  final String nameTe;
  final String icon;
  final List<VocabWord> words;

  factory VocabCategory.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    return VocabCategory(
      id: id,
      name: j['name'] as String,
      nameTe: j['nameTe'] as String,
      icon: j['icon'] as String,
      words: [
        for (final w in (j['words'] as List).cast<List>())
          VocabWord(
            id: '$id:${w[0]}',
            en: w[0] as String,
            te: w[1] as String,
            pron: w[2] as String,
            example: w[3] as String,
            categoryId: id,
          ),
      ],
    );
  }
}

/// A multiple-choice question (grammar practice, tense quiz, vocab quiz).
class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.options,
    required this.answerIndex,
    required this.explainTe,
  });

  final String question;
  final List<String> options;
  final int answerIndex;
  final String explainTe;

  factory QuizQuestion.fromJson(Map<String, dynamic> j) => QuizQuestion(
        question: j['q'] as String,
        options: (j['options'] as List).cast<String>(),
        answerIndex: j['answer'] as int,
        explainTe: j['explainTe'] as String,
      );
}

/// An English sentence with its Telugu translation.
typedef Bilingual = ({String en, String te});

List<Bilingual> _pairs(dynamic list) => [
      for (final p in (list as List).cast<List>()) (en: p[0] as String, te: p[1] as String),
    ];

class CommonMistake {
  const CommonMistake(this.wrong, this.right, this.whyTe);
  final String wrong;
  final String right;
  final String whyTe;
}

class GrammarTopic {
  const GrammarTopic({
    required this.id,
    required this.name,
    required this.nameTe,
    required this.explainTe,
    required this.definition,
    required this.formula,
    required this.examples,
    required this.mistakes,
    required this.practice,
  });

  final String id;
  final String name;
  final String nameTe;
  final String explainTe;
  final String definition;
  final String formula;
  final List<Bilingual> examples;
  final List<CommonMistake> mistakes;
  final List<QuizQuestion> practice;

  factory GrammarTopic.fromJson(Map<String, dynamic> j) => GrammarTopic(
        id: j['id'] as String,
        name: j['name'] as String,
        nameTe: j['nameTe'] as String,
        explainTe: j['explainTe'] as String,
        definition: j['definition'] as String,
        formula: j['formula'] as String,
        examples: _pairs(j['examples']),
        mistakes: [
          for (final m in (j['mistakes'] as List).cast<Map<String, dynamic>>())
            CommonMistake(m['wrong'] as String, m['right'] as String, m['whyTe'] as String),
        ],
        practice: [
          for (final q in (j['practice'] as List).cast<Map<String, dynamic>>())
            QuizQuestion.fromJson(q),
        ],
      );
}

class ConversationLine {
  const ConversationLine(this.speaker, this.en, this.te);
  final String speaker;
  final String en;
  final String te;
}

class TenseLesson {
  const TenseLesson({
    required this.id,
    required this.name,
    required this.nameTe,
    required this.group,
    required this.useTe,
    required this.structure,
    required this.positive,
    required this.negative,
    required this.question,
    required this.conversation,
    required this.quiz,
  });

  final String id;
  final String name;
  final String nameTe;
  /// present | past | future
  final String group;
  final String useTe;
  /// keys: positive, negative, question
  final Map<String, String> structure;
  final List<Bilingual> positive;
  final List<Bilingual> negative;
  final List<Bilingual> question;
  final List<ConversationLine> conversation;
  final List<QuizQuestion> quiz;

  factory TenseLesson.fromJson(Map<String, dynamic> j) => TenseLesson(
        id: j['id'] as String,
        name: j['name'] as String,
        nameTe: j['nameTe'] as String,
        group: j['group'] as String,
        useTe: j['useTe'] as String,
        structure: (j['structure'] as Map).cast<String, String>(),
        positive: _pairs(j['positive']),
        negative: _pairs(j['negative']),
        question: _pairs(j['question']),
        conversation: [
          for (final c in (j['conversation'] as List).cast<List>())
            ConversationLine(c[0] as String, c[1] as String, c[2] as String),
        ],
        quiz: [
          for (final q in (j['quiz'] as List).cast<Map<String, dynamic>>()) QuizQuestion.fromJson(q),
        ],
      );
}

class ConversationLevel {
  const ConversationLevel(this.id, this.name, this.nameTe, this.descTe);
  final String id;
  final String name;
  final String nameTe;
  final String descTe;
}

class Scenario {
  const Scenario({
    required this.id,
    required this.title,
    required this.titleTe,
    required this.icon,
    required this.goal,
    required this.opening,
  });

  final String id;
  final String title;
  final String titleTe;
  final String icon;
  final String goal;
  final String opening;

  factory Scenario.fromJson(Map<String, dynamic> j) => Scenario(
        id: j['id'] as String,
        title: j['title'] as String,
        titleTe: j['titleTe'] as String,
        icon: j['icon'] as String,
        goal: j['goal'] as String,
        opening: j['opening'] as String,
      );
}

/// Everything the app needs, loaded once at start-up.
class ContentBundle {
  const ContentBundle({
    required this.basics,
    required this.spoken,
    required this.grammar,
    required this.tenses,
    required this.vocabulary,
    required this.levels,
    required this.scenarios,
  });

  final BasicsContent basics;
  final List<PhraseLesson> spoken;
  final List<GrammarTopic> grammar;
  final List<TenseLesson> tenses;
  final List<VocabCategory> vocabulary;
  final List<ConversationLevel> levels;
  final List<Scenario> scenarios;

  List<VocabWord> get allWords => [for (final c in vocabulary) ...c.words];

  /// Sentences used for speaking drills: daily spoken English + basics.
  List<Phrase> get speakingDrills => [
        for (final l in spoken) ...l.items,
        for (final l in basics.lessons)
          for (final p in l.items)
            if (p.en.split(' ').length >= 3) p,
      ];

  /// All lesson ids in recommended learning order (used for "Today's lesson").
  List<String> get lessonPath => [
        'alphabet',
        for (final l in basics.lessons) l.id,
        for (final l in spoken) l.id,
        for (final t in tenses) 'tense:${t.id}',
        for (final g in grammar) 'grammar:${g.id}',
      ];
}
