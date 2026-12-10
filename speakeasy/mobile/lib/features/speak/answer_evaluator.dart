/// Offline answer evaluator for Speaking Practice.
///
/// It never judges by exact string match alone:
///  1. Both sides are normalised (case, punctuation, contractions, numbers),
///     so "I'm going home" == "I am going home." and "10" == "ten".
///  2. The answer is compared to *every* accepted answer (expected + valid
///     alternatives) using word-level edit distance.
///  3. Rule-based grammar checks catch the mistakes Telugu speakers make most
///     (tense with time words, missing articles, a/an, subject–verb agreement,
///     did/will + wrong verb form, question word order) and explain each one
///     in simple Telugu.
///
/// When the device is online, the backend's AI evaluator refines this result
/// (it can accept any grammatically valid paraphrase). The same algorithm is
/// ported to C# in `backend/src/SpeakEasy.Api/Services/AnswerEvaluator.cs`
/// so both sides agree when the AI is unavailable.
library;

import 'dart:math' as math;

enum Verdict { correct, acceptable, incorrect }

enum IssueKind { tense, article, agreement, verbForm, wordOrder, missingWords }

class GrammarIssue {
  const GrammarIssue(this.kind, this.title, this.explainTe);
  final IssueKind kind;
  final String title;
  final String explainTe;

  @override
  String toString() => '$kind: $title';
}

class EvaluationResult {
  const EvaluationResult({
    required this.verdict,
    required this.score,
    required this.userSentence,
    required this.correctSentence,
    required this.issues,
    required this.missingWords,
    required this.extraWords,
    this.explanationTe,
    this.betterAlternative,
    this.fromAi = false,
  });

  final Verdict verdict;
  /// 0–100
  final int score;
  final String userSentence;
  final String correctSentence;
  final List<GrammarIssue> issues;
  final List<String> missingWords;
  final List<String> extraWords;
  final String? explanationTe;
  final String? betterAlternative;
  final bool fromAi;

  bool get passed => verdict != Verdict.incorrect;

  /// One combined Telugu explanation for display.
  String get summaryTe {
    if (explanationTe != null && explanationTe!.isNotEmpty) return explanationTe!;
    switch (verdict) {
      case Verdict.correct:
        return 'అద్భుతం! మీ వాక్యం పూర్తిగా సరైనది.';
      case Verdict.acceptable:
        return 'బాగుంది! మీ వాక్యం సరైనదే, చిన్న తేడాలు మాత్రమే ఉన్నాయి.';
      case Verdict.incorrect:
        if (issues.isNotEmpty) return issues.map((i) => i.explainTe).join('\n');
        return 'వాక్యంలో కొన్ని పదాలు తేడాగా ఉన్నాయి. సరైన వాక్యాన్ని విని మళ్ళీ ప్రయత్నించండి.';
    }
  }
}

class AnswerEvaluator {
  const AnswerEvaluator();

  static const _contractions = <String, String>{
    "i'm": 'i am', "you're": 'you are', "we're": 'we are', "they're": 'they are',
    "he's": 'he is', "she's": 'she is', "it's": 'it is', "that's": 'that is',
    "what's": 'what is', "where's": 'where is', "there's": 'there is', "who's": 'who is',
    "let's": 'let us', "don't": 'do not', "doesn't": 'does not', "didn't": 'did not',
    "isn't": 'is not', "aren't": 'are not', "wasn't": 'was not', "weren't": 'were not',
    "haven't": 'have not', "hasn't": 'has not', "hadn't": 'had not', "won't": 'will not',
    "can't": 'can not', 'cannot': 'can not', "couldn't": 'could not', "shouldn't": 'should not',
    "wouldn't": 'would not', "i've": 'i have', "you've": 'you have', "we've": 'we have',
    "they've": 'they have', "i'll": 'i will', "you'll": 'you will', "he'll": 'he will',
    "she'll": 'she will', "we'll": 'we will', "they'll": 'they will', "it'll": 'it will',
    "i'd": 'i would', "you'd": 'you would', "o'clock": 'oclock',
  };

  static const _numbers = <String, String>{
    '1': 'one', '2': 'two', '3': 'three', '4': 'four', '5': 'five', '6': 'six', '7': 'seven',
    '8': 'eight', '9': 'nine', '10': 'ten', '11': 'eleven', '12': 'twelve', '20': 'twenty',
    '30': 'thirty', '100': 'hundred', '500': 'five hundred',
  };

  /// Words that change nothing about correctness when added or dropped.
  static const _softWords = {'please', 'very', 'so', 'just', 'really', 'now', 'okay', 'ok', 'oh', 'um', 'uh'};

  static const _articles = {'a', 'an', 'the'};
  static const _determiners = {
    'a', 'an', 'the', 'my', 'your', 'his', 'her', 'its', 'our', 'their', 'this', 'that',
    'these', 'those', 'some', 'any', 'one', 'every', 'each', 'no',
  };

  static const _pastMarkers = {'yesterday', 'ago', 'last', 'earlier', 'previously'};
  static const _futureMarkers = {'tomorrow', 'next', 'tonight', 'later', 'soon'};

  /// Common irregular past (V2) forms.
  static const _pastForms = {
    'went', 'came', 'saw', 'ate', 'drank', 'did', 'was', 'were', 'had', 'got', 'took', 'gave',
    'made', 'said', 'told', 'wrote', 'read', 'bought', 'brought', 'thought', 'found', 'left',
    'met', 'sat', 'slept', 'spoke', 'stood', 'understood', 'woke', 'won', 'lost', 'paid',
    'sent', 'spent', 'taught', 'caught', 'kept', 'knew', 'ran', 'began', 'broke', 'chose',
    'forgot', 'heard', 'felt', 'became', 'built', 'drove', 'flew', 'grew', 'sang', 'swam',
  };

  static const _thirdPersonForms = {
    'goes', 'comes', 'does', 'has', 'gets', 'makes', 'takes', 'plays', 'works', 'eats',
    'wants', 'likes', 'needs', 'calls', 'sends', 'finishes', 'meets', 'gives', 'helps',
  };

  static const _baseVerbsAfterHeShe ={'do', 'have', 'go', 'are', 'am', 'were', 'like', 'want', 'need', 'live', 'work', 'eat', 'come', 'play', 'know'};

  static String normalize(String input) {
    var s = input.toLowerCase().replaceAll('’', "'").replaceAll('‘', "'");
    s = s.replaceAll(RegExp(r"[^a-z0-9'\s]"), ' ');
    final words = <String>[];
    for (final raw in s.split(RegExp(r'\s+'))) {
      if (raw.isEmpty) continue;
      final w = raw.replaceAll(RegExp(r"^'+|'+$"), '');
      if (w.isEmpty) continue;
      final expanded = _contractions[w] ?? _numbers[w] ?? w.replaceAll("'", '');
      words.add(expanded);
    }
    return words.join(' ');
  }

  static List<String> tokens(String s) {
    final n = normalize(s);
    return n.isEmpty ? <String>[] : n.split(' ');
  }

  /// Word-level Levenshtein distance; soft words cost half.
  static double _distance(List<String> a, List<String> b) {
    double cost(String w) => _softWords.contains(w) ? 0.5 : 1;
    final dp = List.generate(a.length + 1, (_) => List<double>.filled(b.length + 1, 0));
    for (var i = 1; i <= a.length; i++) {
      dp[i][0] = dp[i - 1][0] + cost(a[i - 1]);
    }
    for (var j = 1; j <= b.length; j++) {
      dp[0][j] = dp[0][j - 1] + cost(b[j - 1]);
    }
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final same = a[i - 1] == b[j - 1];
        dp[i][j] = [
          dp[i - 1][j] + cost(a[i - 1]),
          dp[i][j - 1] + cost(b[j - 1]),
          dp[i - 1][j - 1] + (same ? 0 : 1),
        ].reduce(math.min);
      }
    }
    return dp[a.length][b.length];
  }

  static double similarity(List<String> a, List<String> b) {
    final len = math.max(a.length, b.length);
    if (len == 0) return 1;
    return math.max(0, 1 - _distance(a, b) / len);
  }

  EvaluationResult evaluate({
    required String userAnswer,
    required List<String> acceptedAnswers,
    String? expectedTense,
  }) {
    assert(acceptedAnswers.isNotEmpty);
    final user = tokens(userAnswer);

    // Best matching accepted answer.
    var best = acceptedAnswers.first;
    var bestTokens = tokens(best);
    var bestSim = -1.0;
    for (final a in acceptedAnswers) {
      final t = tokens(a);
      final sim = similarity(user, t);
      if (sim > bestSim) {
        bestSim = sim;
        best = a;
        bestTokens = t;
      }
    }

    if (user.isEmpty) {
      return EvaluationResult(
        verdict: Verdict.incorrect,
        score: 0,
        userSentence: userAnswer,
        correctSentence: acceptedAnswers.first,
        issues: const [],
        missingWords: bestTokens,
        extraWords: const [],
        explanationTe: 'మీ మాట వినిపించలేదు. మైక్ నొక్కి స్పష్టంగా మాట్లాడండి.',
      );
    }

    final missing = [for (final w in bestTokens) if (!user.contains(w) && !_softWords.contains(w)) w];
    final extra = [for (final w in user) if (!bestTokens.contains(w) && !_softWords.contains(w)) w];

    if (bestSim >= 0.999 || (missing.isEmpty && extra.isEmpty && _sameOrder(user, bestTokens))) {
      return EvaluationResult(
        verdict: Verdict.correct,
        score: 100,
        userSentence: userAnswer,
        correctSentence: best,
        issues: const [],
        missingWords: const [],
        extraWords: const [],
      );
    }

    final issues = checkGrammar(user, reference: bestTokens, expectedTense: expectedTense);
    final score = (bestSim * 100).round().clamp(0, 99);
    final verdict = (issues.isEmpty && bestSim >= 0.8) ? Verdict.acceptable : Verdict.incorrect;

    return EvaluationResult(
      verdict: verdict,
      score: verdict == Verdict.acceptable ? math.max(score, 85) : score,
      userSentence: userAnswer,
      correctSentence: verdict == Verdict.acceptable ? best : acceptedAnswers.first,
      issues: issues,
      missingWords: missing,
      extraWords: extra,
    );
  }

  static bool _sameOrder(List<String> a, List<String> b) {
    final fa = a.where((w) => !_softWords.contains(w)).toList();
    final fb = b.where((w) => !_softWords.contains(w)).toList();
    if (fa.length != fb.length) return false;
    for (var i = 0; i < fa.length; i++) {
      if (fa[i] != fb[i]) return false;
    }
    return true;
  }

  static bool _isContinuous(List<String> t) {
    for (var i = 0; i < t.length - 1; i++) {
      if ({'am', 'is', 'are'}.contains(t[i]) && t[i + 1].endsWith('ing')) return true;
    }
    return false;
  }

  static bool _hasPastVerb(List<String> t) =>
      t.any((w) => _pastForms.contains(w) || (w.length > 4 && w.endsWith('ed')));

  static bool _hasFutureForm(List<String> t) {
    final s = ' ${t.join(' ')} ';
    return s.contains(' will ') || s.contains(' shall ') || s.contains(' going to ') || _isContinuous(t);
  }

  static bool _startsWithVowelSound(String w) {
    const consonantSoundVowels = ['uni', 'use', 'usu', 'one', 'once', 'euro', 'uk'];
    const silentH = ['hour', 'honest', 'honour', 'honor', 'heir'];
    if (silentH.any(w.startsWith)) return true;
    if (consonantSoundVowels.any(w.startsWith)) return false;
    return 'aeiou'.contains(w[0]);
  }

  /// Rule-based grammar checks. [reference] is the closest correct answer.
  static List<GrammarIssue> checkGrammar(
    List<String> user, {
    List<String> reference = const [],
    String? expectedTense,
  }) {
    final issues = <GrammarIssue>[];
    final hasPastMarker = user.any(_pastMarkers.contains) || reference.any(_pastMarkers.contains);
    final hasFutureMarker = user.any(_futureMarkers.contains) && !hasPastMarker;

    // 1. Tense vs. time words.
    final expectsPast = expectedTense == 'simple_past' || (hasPastMarker && expectedTense == null);
    if ((hasPastMarker || expectedTense == 'simple_past') && expectsPast) {
      if (_isContinuous(user) || user.contains('will') || !_hasPastVerb(user)) {
        issues.add(const GrammarIssue(
          IssueKind.tense,
          'Use the Simple Past tense',
          'నిన్న / గతంలో జరిగిన పని కాబట్టి Past Simple Tense (V2: watched, went, saw) ఉపయోగించాలి.',
        ));
      }
    } else if (hasFutureMarker || expectedTense == 'simple_future') {
      if (!_hasFutureForm(user) && _hasPastVerb(user)) {
        issues.add(const GrammarIssue(
          IssueKind.tense,
          'Use the Future tense',
          'రేపు / తర్వాత జరిగే పని కాబట్టి "will + V1" (Future Tense) ఉపయోగించాలి.',
        ));
      }
    }

    // 2. Missing article: reference has "a/an/the X" but user has bare "X".
    for (var i = 0; i < reference.length - 1; i++) {
      if (!_articles.contains(reference[i])) continue;
      final noun = reference[i + 1];
      final idx = user.indexOf(noun);
      if (idx < 0) continue;
      final prev = idx > 0 ? user[idx - 1] : '';
      if (!_determiners.contains(prev)) {
        issues.add(GrammarIssue(
          IssueKind.article,
          'Missing article: "${reference[i]} $noun"',
          '"$noun" ముందు "${reference[i]}" (article) చేర్చాలి. తెలుగులో articles ఉండవు, కానీ ఇంగ్లీష్‌లో ఒక్క వస్తువు గురించి చెప్పేటప్పుడు a / an / the తప్పనిసరి.',
        ));
        break;
      }
    }

    // 3. a / an misuse.
    for (var i = 0; i < user.length - 1; i++) {
      final next = user[i + 1];
      if (user[i] == 'a' && _startsWithVowelSound(next)) {
        issues.add(GrammarIssue(IssueKind.article, 'Use "an" before "$next"',
            '"$next" అచ్చు శబ్దంతో మొదలవుతుంది కాబట్టి "a" కాదు, "an" వాడాలి.'));
        break;
      }
      if (user[i] == 'an' && !_startsWithVowelSound(next)) {
        issues.add(GrammarIssue(IssueKind.article, 'Use "a" before "$next"',
            '"$next" హల్లు శబ్దంతో మొదలవుతుంది కాబట్టి "an" కాదు, "a" వాడాలి.'));
        break;
      }
    }

    // 4. Subject–verb agreement.
    for (var i = 0; i < user.length - 1; i++) {
      final s = user[i], v = user[i + 1];
      if ({'he', 'she', 'it'}.contains(s) && _baseVerbsAfterHeShe.contains(v)) {
        final fix = switch (v) {
          'do' => 'does', 'have' => 'has', 'go' => 'goes', 'are' || 'am' => 'is', 'were' => 'was', _ => '${v}s',
        };
        issues.add(GrammarIssue(IssueKind.agreement, '"$s $v" → "$s $fix"',
            'He / She / It తో క్రియ మారుతుంది: "$s $fix" అనాలి.'));
        break;
      }
      if ({'i', 'you', 'we', 'they'}.contains(s) && {'does', 'has', 'is'}.contains(v) ||
          {'you', 'we', 'they'}.contains(s) && v == 'was' ||
          s == 'i' && v == 'are') {
        final fix = switch (v) {
          'does' => 'do', 'has' => 'have', 'was' => 'were', 'is' || 'are' => s == 'i' ? 'am' : 'are', _ => v,
        };
        issues.add(GrammarIssue(IssueKind.agreement, '"$s $v" → "$s $fix"',
            '"$s" తో "$fix" వాడాలి, "$v" కాదు.'));
        break;
      }
    }

    // 5. did / will / modal + wrong verb form.
    for (var i = 0; i < user.length - 1; i++) {
      final aux = user[i];
      var j = i + 1;
      if (j < user.length && user[j] == 'not') j++;
      if (j < user.length && {'i', 'you', 'he', 'she', 'it', 'we', 'they'}.contains(user[j])) j++;
      if (j >= user.length) continue;
      final v = user[j];
      if (aux == 'did' && (_pastForms.contains(v) || (v.length > 4 && v.endsWith('ed')))) {
        issues.add(GrammarIssue(IssueKind.verbForm, 'After "did" use the base verb',
            '"did" తర్వాత ఎప్పుడూ V1 (మూల క్రియ) రావాలి — "$v" కాదు.'));
        break;
      }
      if ({'will', 'can', 'should', 'must', 'may', 'could', 'would'}.contains(aux) &&
          (_pastForms.contains(v) && v != 'read' || _thirdPersonForms.contains(v) || v == 'to')) {
        issues.add(GrammarIssue(IssueKind.verbForm, 'After "$aux" use the base verb',
            '"$aux" తర్వాత V1 మాత్రమే వస్తుంది (to, s/es, V2 రావు).'));
        break;
      }
    }

    // 6. Question word order: "where you are going" → "where are you going".
    const wh = {'what', 'where', 'when', 'why', 'how', 'who', 'which'};
    const pronouns = {'i', 'you', 'he', 'she', 'it', 'we', 'they'};
    if (user.length >= 3 && wh.contains(user[0]) && pronouns.contains(user[1])) {
      issues.add(const GrammarIssue(IssueKind.wordOrder, 'Question word order',
          'ప్రశ్నలో సహాయక క్రియ (is / are / do / did) subject ముందుకు రావాలి: "Where are you going?"'));
    }

    return issues;
  }
}
