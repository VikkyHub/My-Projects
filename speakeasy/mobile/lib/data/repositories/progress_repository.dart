import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden in `main()` with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Learner level derived from XP. Thresholds grow so early levels come fast.
enum LearnerLevel {
  beginner('Beginner', 'ప్రారంభ స్థాయి', 0),
  elementary('Elementary', 'ప్రాథమిక స్థాయి', 300),
  intermediate('Intermediate', 'మధ్య స్థాయి', 1000),
  upperIntermediate('Upper Intermediate', 'ఉన్నత మధ్య స్థాయి', 2500),
  advanced('Advanced', 'ఉన్నత స్థాయి', 5000);

  const LearnerLevel(this.label, this.labelTe, this.minXp);
  final String label;
  final String labelTe;
  final int minXp;

  static LearnerLevel forXp(int xp) => values.lastWhere((l) => xp >= l.minXp);
  LearnerLevel? get next => index + 1 < values.length ? values[index + 1] : null;

  /// Conversation difficulty that matches this level.
  String get conversationLevel => switch (this) {
        beginner || elementary => 'beginner',
        intermediate || upperIntermediate => 'intermediate',
        advanced => 'advanced',
      };
}

class UserProgress {
  const UserProgress({
    this.xp = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.lastActiveDay,
    this.wordsLearned = const {},
    this.lessonsCompleted = const {},
    this.speakingSeconds = 0,
    this.dailyGoalMinutes = 10,
    this.todayDay,
    this.todaySeconds = 0,
    this.quizzesTaken = 0,
    this.quizCorrect = 0,
    this.quizTotal = 0,
    this.speakingAttempts = 0,
    this.speakingCorrect = 0,
  });

  final int xp;
  final int currentStreak;
  final int bestStreak;
  final String? lastActiveDay;
  final Set<String> wordsLearned;
  final Set<String> lessonsCompleted;
  final int speakingSeconds;
  final int dailyGoalMinutes;
  final String? todayDay;
  final int todaySeconds;
  final int quizzesTaken;
  final int quizCorrect;
  final int quizTotal;
  final int speakingAttempts;
  final int speakingCorrect;

  LearnerLevel get level => LearnerLevel.forXp(xp);

  /// Learning time today (resets at midnight).
  int todayMinutes(DateTime now) => todayDay == _day(now) ? todaySeconds ~/ 60 : 0;

  double goalProgress(DateTime now) =>
      (todayMinutes(now) / dailyGoalMinutes).clamp(0.0, 1.0).toDouble();

  /// The streak shown to the user: broken if they skipped a full day.
  int streakAsOf(DateTime now) {
    if (lastActiveDay == null) return 0;
    final today = _day(now);
    final yesterday = _day(now.subtract(const Duration(days: 1)));
    return (lastActiveDay == today || lastActiveDay == yesterday) ? currentStreak : 0;
  }

  double get levelProgress {
    final next = level.next;
    if (next == null) return 1;
    return ((xp - level.minXp) / (next.minXp - level.minXp)).clamp(0.0, 1.0).toDouble();
  }

  UserProgress copyWith({
    int? xp,
    int? currentStreak,
    int? bestStreak,
    String? lastActiveDay,
    Set<String>? wordsLearned,
    Set<String>? lessonsCompleted,
    int? speakingSeconds,
    int? dailyGoalMinutes,
    String? todayDay,
    int? todaySeconds,
    int? quizzesTaken,
    int? quizCorrect,
    int? quizTotal,
    int? speakingAttempts,
    int? speakingCorrect,
  }) =>
      UserProgress(
        xp: xp ?? this.xp,
        currentStreak: currentStreak ?? this.currentStreak,
        bestStreak: bestStreak ?? this.bestStreak,
        lastActiveDay: lastActiveDay ?? this.lastActiveDay,
        wordsLearned: wordsLearned ?? this.wordsLearned,
        lessonsCompleted: lessonsCompleted ?? this.lessonsCompleted,
        speakingSeconds: speakingSeconds ?? this.speakingSeconds,
        dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
        todayDay: todayDay ?? this.todayDay,
        todaySeconds: todaySeconds ?? this.todaySeconds,
        quizzesTaken: quizzesTaken ?? this.quizzesTaken,
        quizCorrect: quizCorrect ?? this.quizCorrect,
        quizTotal: quizTotal ?? this.quizTotal,
        speakingAttempts: speakingAttempts ?? this.speakingAttempts,
        speakingCorrect: speakingCorrect ?? this.speakingCorrect,
      );

  Map<String, dynamic> toJson() => {
        'xp': xp,
        'currentStreak': currentStreak,
        'bestStreak': bestStreak,
        'lastActiveDay': lastActiveDay,
        'wordsLearned': wordsLearned.toList(),
        'lessonsCompleted': lessonsCompleted.toList(),
        'speakingSeconds': speakingSeconds,
        'dailyGoalMinutes': dailyGoalMinutes,
        'todayDay': todayDay,
        'todaySeconds': todaySeconds,
        'quizzesTaken': quizzesTaken,
        'quizCorrect': quizCorrect,
        'quizTotal': quizTotal,
        'speakingAttempts': speakingAttempts,
        'speakingCorrect': speakingCorrect,
      };

  factory UserProgress.fromJson(Map<String, dynamic> j) => UserProgress(
        xp: j['xp'] as int? ?? 0,
        currentStreak: j['currentStreak'] as int? ?? 0,
        bestStreak: j['bestStreak'] as int? ?? 0,
        lastActiveDay: j['lastActiveDay'] as String?,
        wordsLearned: {...((j['wordsLearned'] as List?) ?? const []).cast<String>()},
        lessonsCompleted: {...((j['lessonsCompleted'] as List?) ?? const []).cast<String>()},
        speakingSeconds: j['speakingSeconds'] as int? ?? 0,
        dailyGoalMinutes: j['dailyGoalMinutes'] as int? ?? 10,
        todayDay: j['todayDay'] as String?,
        todaySeconds: j['todaySeconds'] as int? ?? 0,
        quizzesTaken: j['quizzesTaken'] as int? ?? 0,
        quizCorrect: j['quizCorrect'] as int? ?? 0,
        quizTotal: j['quizTotal'] as int? ?? 0,
        speakingAttempts: j['speakingAttempts'] as int? ?? 0,
        speakingCorrect: j['speakingCorrect'] as int? ?? 0,
      );
}

/// XP rewards.
class Xp {
  const Xp._();
  static const wordLearned = 5;
  static const lessonCompleted = 40;
  static const quizCorrectAnswer = 10;
  static const speakingCorrect = 15;
  static const speakingAttempt = 3;
  static const conversationTurn = 8;
}

class ProgressNotifier extends Notifier<UserProgress> {
  static const _key = 'user_progress_v1';

  /// Injectable clock for tests.
  DateTime Function() clock = DateTime.now;

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  UserProgress build() {
    final raw = _prefs.getString(_key);
    if (raw == null) return const UserProgress();
    try {
      return UserProgress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const UserProgress();
    }
  }

  void _save(UserProgress p) {
    state = p;
    _prefs.setString(_key, jsonEncode(p.toJson()));
  }

  /// Marks today as active and updates the streak.
  UserProgress _touch(UserProgress p) {
    final now = clock();
    final today = _day(now);
    if (p.lastActiveDay == today) return p;
    final yesterday = _day(now.subtract(const Duration(days: 1)));
    final streak = p.lastActiveDay == yesterday ? p.currentStreak + 1 : 1;
    return p.copyWith(
      lastActiveDay: today,
      currentStreak: streak,
      bestStreak: streak > p.bestStreak ? streak : p.bestStreak,
    );
  }

  void addStudyTime(int seconds, {bool speaking = false}) {
    if (seconds <= 0) return;
    final today = _day(clock());
    var p = _touch(state);
    p = p.copyWith(
      todayDay: today,
      todaySeconds: (p.todayDay == today ? p.todaySeconds : 0) + seconds,
      speakingSeconds: speaking ? p.speakingSeconds + seconds : null,
    );
    _save(p);
  }

  void learnWord(String wordId) {
    if (state.wordsLearned.contains(wordId)) return;
    final p = _touch(state);
    _save(p.copyWith(wordsLearned: {...p.wordsLearned, wordId}, xp: p.xp + Xp.wordLearned));
  }

  void completeLesson(String lessonId) {
    final p = _touch(state);
    if (p.lessonsCompleted.contains(lessonId)) return _save(p);
    _save(p.copyWith(lessonsCompleted: {...p.lessonsCompleted, lessonId}, xp: p.xp + Xp.lessonCompleted));
  }

  void recordQuiz({required int correct, required int total}) {
    final p = _touch(state);
    _save(p.copyWith(
      quizzesTaken: p.quizzesTaken + 1,
      quizCorrect: p.quizCorrect + correct,
      quizTotal: p.quizTotal + total,
      xp: p.xp + correct * Xp.quizCorrectAnswer,
    ));
  }

  void recordSpeaking({required bool passed}) {
    final p = _touch(state);
    _save(p.copyWith(
      speakingAttempts: p.speakingAttempts + 1,
      speakingCorrect: p.speakingCorrect + (passed ? 1 : 0),
      xp: p.xp + (passed ? Xp.speakingCorrect : Xp.speakingAttempt),
    ));
  }

  void addXp(int amount) {
    final p = _touch(state);
    _save(p.copyWith(xp: p.xp + amount));
  }

  void setDailyGoal(int minutes) => _save(state.copyWith(dailyGoalMinutes: minutes));

  /// Merges progress downloaded from the server (keeps the larger values).
  void mergeRemote(UserProgress remote) {
    final l = state;
    _save(l.copyWith(
      xp: remote.xp > l.xp ? remote.xp : l.xp,
      bestStreak: remote.bestStreak > l.bestStreak ? remote.bestStreak : l.bestStreak,
      wordsLearned: {...l.wordsLearned, ...remote.wordsLearned},
      lessonsCompleted: {...l.lessonsCompleted, ...remote.lessonsCompleted},
      speakingSeconds: remote.speakingSeconds > l.speakingSeconds ? remote.speakingSeconds : l.speakingSeconds,
    ));
  }

  void reset() => _save(const UserProgress());
}

final progressProvider = NotifierProvider<ProgressNotifier, UserProgress>(ProgressNotifier.new);
