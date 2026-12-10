import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/data/models/content_models.dart';

void main() {
  final json = jsonDecode(File('assets/content/vocabulary.json').readAsStringSync()) as Map<String, dynamic>;
  final categories = (json['categories'] as List)
      .map((c) => VocabCategory.fromJson(c as Map<String, dynamic>))
      .toList();
  final words = [for (final c in categories) ...c.words];

  test('has at least 1,000 words', () {
    expect(words.length, greaterThanOrEqualTo(1000));
  });

  test('English words are unique across categories', () {
    final seen = <String>{};
    final dups = [for (final w in words) if (!seen.add(w.en.toLowerCase())) w.en];
    expect(dups, isEmpty);
  });

  test('every word has meaning, pronunciation and example', () {
    final bad = words.where((w) =>
        w.te.trim().isEmpty || w.pron.trim().isEmpty || w.example.trim().isEmpty);
    expect(bad.map((w) => w.id), isEmpty);
  });

  test('pronunciations are written in Telugu script', () {
    final telugu = RegExp(r'[ఀ-౿]');
    expect(words.where((w) => !telugu.hasMatch(w.pron)).map((w) => w.id), isEmpty);
  });
}
