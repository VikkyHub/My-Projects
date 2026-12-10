import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/auth_screen.dart';
import '../../features/auth/onboarding_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/learn/alphabet_screen.dart';
import '../../features/learn/grammar_screens.dart';
import '../../features/learn/learn_screen.dart';
import '../../features/learn/phrase_lesson_screen.dart';
import '../../features/learn/tense_screens.dart';
import '../../features/learn/vocabulary_screens.dart';
import '../../features/practice/conversation_screen.dart';
import '../../features/practice/practice_screen.dart';
import '../../features/practice/quiz_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/shell/main_shell.dart';
import '../../features/speak/speak_screen.dart';
import '../../data/repositories/settings_repository.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final rootKey = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/home',
    redirect: (context, state) {
      final onboarded = ref.read(settingsProvider).onboarded;
      if (!onboarded && state.matchedLocation != '/welcome') return '/welcome';
      return null;
    },
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/auth', parentNavigatorKey: rootKey, builder: (_, _) => const AuthScreen()),
      GoRoute(
        path: '/quiz/:kind',
        parentNavigatorKey: rootKey,
        builder: (_, s) => QuizScreen(kind: s.pathParameters['kind']!),
      ),
      GoRoute(
        path: '/conversation/:scenario',
        parentNavigatorKey: rootKey,
        builder: (_, s) => ConversationScreen(
          scenarioId: s.pathParameters['scenario']!,
          level: s.uri.queryParameters['level'] ?? 'beginner',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/learn', builder: (_, _) => const LearnScreen(), routes: [
              GoRoute(path: 'alphabet', builder: (_, _) => const AlphabetScreen()),
              GoRoute(path: 'basics', builder: (_, _) => const PhraseModuleScreen(module: PhraseModule.basics)),
              GoRoute(path: 'spoken', builder: (_, _) => const PhraseModuleScreen(module: PhraseModule.spoken)),
              GoRoute(path: 'phrases/:id', builder: (_, s) => PhraseLessonScreen(lessonId: s.pathParameters['id']!)),
              GoRoute(path: 'grammar', builder: (_, _) => const GrammarListScreen()),
              GoRoute(path: 'grammar/:id', builder: (_, s) => GrammarDetailScreen(topicId: s.pathParameters['id']!)),
              GoRoute(path: 'tenses', builder: (_, _) => const TenseListScreen()),
              GoRoute(path: 'tenses/:id', builder: (_, s) => TenseDetailScreen(tenseId: s.pathParameters['id']!)),
              GoRoute(path: 'vocab', builder: (_, _) => const VocabularyCategoriesScreen()),
              GoRoute(path: 'vocab/:id', builder: (_, s) => VocabularyWordsScreen(categoryId: s.pathParameters['id']!)),
            ]),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/speak', builder: (_, _) => const SpeakScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/practice', builder: (_, _) => const PracticeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
        ],
      ),
    ],
  );
});
