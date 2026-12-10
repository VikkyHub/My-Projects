# SpeakEasy – Telugu to English

An Android app that helps Telugu speakers learn English from beginner to advanced level, with the main focus on **speaking**. Every explanation is in simple Telugu.

| Part | Stack |
|---|---|
| `mobile/` | Flutter (Material 3, Riverpod, go_router), light and dark themes, phone and tablet layouts |
| `backend/` | ASP.NET Core 8 Web API, EF Core + PostgreSQL, JWT, optional Redis, Claude AI tutor, Firebase push |
| `mobile/assets/content/` | **All learning content.** The app bundles these files for offline use, and the backend seeds PostgreSQL from the same files. |
| `tools/import_vocabulary.py` | Adds words from a CSV to the vocabulary file |

## Features

- **Home dashboard**: a greeting, your level with XP progress, a daily-goal ring, your day streak, words learned, lessons completed, speaking minutes, today's lesson with a *Continue learning* button, word of the day, sentence of the day and a daily quiz.
- **Learn**, with five modules:
  1. *English Basics*: the alphabet with audio, vowels and consonants (with the a/an rule), basic words, greetings, introducing yourself and common expressions.
  2. *Daily Spoken English*: Telugu sentences with the English translation, a pronunciation guide written in Telugu script, audio, usage examples and accepted alternatives.
  3. *Grammar*: 13 topics. Each has a Telugu explanation, an English definition, a formula, examples, common mistakes and practice questions.
  4. *Tenses*: all 12. Each has its structure, positive, negative and question forms with Telugu translations, a short dialogue and a quiz.
  5. *Vocabulary*: 23 categories and 1,059 words (daily life, office, business, travel, shopping, food, family, emotions, health, technology, interview, common verbs, describing words, numbers & time, home, education, nature, body parts, places, clothes, animals, sports & hobbies, banking). Each word has its Telugu meaning, pronunciation, an example sentence and audio. You can view them as a list or as flip flashcards, and take a quiz per category.
- **Speak** (the core feature): you see a Telugu sentence and say it in English. Your speech is turned into text and checked, and you get feedback in Telugu. The check is never an exact string match:
  1. An offline checker (`answer_evaluator.dart`) normalises contractions, numbers and punctuation. It compares your answer with every accepted answer and then runs grammar rules: tense versus time words, missing articles, a/an, subject–verb agreement, did/modal + the wrong verb form, and question word order.
  2. If the answer is not clearly correct, the backend asks Claude. Claude accepts **any grammatically valid paraphrase** and returns a corrected sentence, a more natural alternative and a Telugu explanation. If the AI is unavailable, the server falls back to the same rules, which are ported to C#.
  3. You also get a retry option, slow playback, a hint, level filters, and the option to type instead of speaking.
- **Practice**: AI conversation in 10 role-play scenarios at Beginner, Intermediate or Advanced level. The AI corrects mistakes politely with a Telugu explanation, suggests more natural English, and moves the level up or down at most one step per turn. There are also a daily quiz, a tense challenge, a grammar challenge, a vocabulary mix and a speaking drill.
- **Profile**: level and XP, quiz and speaking accuracy, an optional account with cloud sync, the daily goal, theme, a Telugu on/off switch, slow audio, reminders and a progress reset.
- **Ads**: an AdMob banner on list screens, and an interstitial after every third finished session. Ads never appear during speaking. **Push notifications**: FCM daily reminders, plus a personal "streak in danger" alert for signed-in users.

The app works fully offline as a guest. Signing in adds cloud backup of progress and push reminders.

## Running it

### Backend

```bash
cp .env.example .env     # set JWT_KEY (32+ chars) and ANTHROPIC_API_KEY
docker compose up --build   # API on http://localhost:5080, Swagger only in Development
```

Without Docker, you need .NET 8 and PostgreSQL running:

```bash
cd backend/src/SpeakEasy.Api
dotnet run    # Development profile: dev JWT key, http://0.0.0.0:5080, Swagger at /swagger
```

On startup the API applies EF migrations and seeds the content. It only re-seeds when the content files change.

Without `ANTHROPIC_API_KEY`, the backend still works:
- answer checking falls back to the rule-based evaluator;
- AI conversation returns `503` with a friendly message.

### Mobile

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080   # emulator → host machine
flutter test
```

## Key API endpoints

| Method | Path | Notes |
|---|---|---|
| POST | `/api/auth/register`, `/api/auth/login` | Returns a JWT |
| GET | `/api/auth/me` | Needs auth |
| GET/POST | `/api/progress`, `/api/progress/sync` | Offline-first merge: union of learned items, max of counters |
| POST | `/api/practice/evaluate` | Rules first, then AI. Results are cached in Redis or in memory. Rate limited. |
| POST | `/api/conversation/reply` | Stateless: the client sends the history and the server trims it. Rate limited. |
| GET | `/api/content/version`, `vocabulary`, `vocabulary/categories`, `lessons`, `lessons/{id}`, `speaking-drills`, `grammar`, `tenses`, `scenarios` | Output-cached. `vocabulary` supports `q`, `category` and paging. |
| POST/DELETE | `/api/notifications/devices` | FCM device registration |
| GET | `/health` | Includes a database check |

AI rate limits: 30 requests per minute per signed-in user, and 10 per minute per IP for guests.

## AI configuration

`Ai:Model` defaults to `claude-opus-5-5` at `Effort=low`. Replies use JSON-schema structured outputs, so they always parse, and server-side refusal fallbacks are turned on (beta `server-side-fallback-2026-07-01`). For a high-volume consumer app, consider `claude-haiku-5-5`. It is far cheaper, but test the quality of the Telugu explanations first. The API key stays on the server and is never put in the app.

## Before releasing to the Play Store

1. **AdMob**: replace Google's test IDs in two places:
   - the app ID in `android/app/src/main/AndroidManifest.xml`;
   - the unit IDs, through `--dart-define=ADMOB_BANNER_ID=… --dart-define=ADMOB_INTERSTITIAL_ID=…`.
2. **Firebase**:
   - add `android/app/google-services.json` and the `com.google.gms.google-services` Gradle plugin;
   - mount a service-account JSON on the server and point `Notifications:FirebaseCredentialsPath` at it.
3. **Signing**: create an upload keystore and `key.properties`, then build with `flutter build appbundle --dart-define=API_BASE_URL=https://your-api`.
4. **Secrets**: set a strong `Jwt__Key` and HTTPS. The Android network config allows plain HTTP only to `10.0.2.2` and `localhost`.
5. **Privacy policy**: required by Play, because the app uses the microphone, ads and an account.

## Content and growing the vocabulary

All content is plain JSON in `mobile/assets/content/`. The 1,059 words were added in batches from `tools/vocab/*.tsv`, which are kept so they can be reviewed and edited.

To add words, write a CSV (or a `.tsv`, which is handy when examples contain commas) with the columns `category,en,te,pron,example` and run:

```bash
python3 tools/import_vocabulary.py words.csv            # or add --new-category "sports:Sports:క్రీడలు:sports"
```

Then rebuild the app and restart the API. A new category also needs its icon name mapped in `iconFor` (`mobile/lib/core/theme/app_theme.dart`); unknown names fall back to a generic icon.

The backend stores words relationally, with indexes, search and paging, so the dictionary can grow to tens of thousands of words.

## Project layout

```
mobile/lib/
  core/        config, theme, router, services (TTS, speech, ads, FCM, API), shared widgets, quiz
  data/        content models, repositories (content, progress/streaks, settings, auth, AI)
  features/    home, learn, speak (+ answer_evaluator), practice (quiz, AI conversation), profile, auth, shell
backend/src/SpeakEasy.Api/
  Ai/          IAiTutor, ClaudeAiTutor (prompts + schemas), DisabledAiTutor
  Controllers/ Auth, Content, Progress, Practice (+ conversation), Notifications
  Data/        AppDbContext, ContentSeeder, Migrations
  Services/    AnswerEvaluator (C# port), JWT/password, DailyReminderService (FCM)
```
