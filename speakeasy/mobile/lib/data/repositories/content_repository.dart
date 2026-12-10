import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/content_models.dart';

/// Loads learning content from the bundled JSON assets.
///
/// Content is offline-first. When the backend publishes a newer content
/// version (see `GET /api/content/version`) a remote source can be plugged in
/// here without touching any screen: screens only depend on [ContentBundle].
class ContentRepository {
  ContentRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  // Decoded on the UI isolate on purpose: files are small (<100 KB) and
  // loadString() would hop to a background isolate for each one.
  Future<Map<String, dynamic>> _json(String name) async {
    final bytes = await _bundle.load('assets/content/$name.json');
    return jsonDecode(utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes)))
        as Map<String, dynamic>;
  }

  Future<ContentBundle> load() async {
    final results = await Future.wait([
      _json('basics'),
      _json('spoken'),
      _json('grammar'),
      _json('tenses'),
      _json('vocabulary'),
      _json('scenarios'),
    ]);
    final [basics, spoken, grammar, tenses, vocab, scenarios] = results;

    return ContentBundle(
      basics: BasicsContent.fromJson(basics),
      spoken: [
        for (final l in (spoken['lessons'] as List).cast<Map<String, dynamic>>()) PhraseLesson.fromJson(l),
      ],
      grammar: [
        for (final t in (grammar['topics'] as List).cast<Map<String, dynamic>>()) GrammarTopic.fromJson(t),
      ],
      tenses: [
        for (final t in (tenses['tenses'] as List).cast<Map<String, dynamic>>()) TenseLesson.fromJson(t),
      ],
      vocabulary: [
        for (final c in (vocab['categories'] as List).cast<Map<String, dynamic>>()) VocabCategory.fromJson(c),
      ],
      levels: [
        for (final l in (scenarios['levels'] as List).cast<Map<String, dynamic>>())
          ConversationLevel(l['id'] as String, l['name'] as String, l['nameTe'] as String, l['descTe'] as String),
      ],
      scenarios: [
        for (final s in (scenarios['scenarios'] as List).cast<Map<String, dynamic>>()) Scenario.fromJson(s),
      ],
    );
  }
}

final contentRepositoryProvider = Provider((ref) => ContentRepository());

final contentProvider = FutureProvider<ContentBundle>(
  (ref) => ref.watch(contentRepositoryProvider).load(),
);
