import 'package:flutter/services.dart';

import '../domain/slop_lexicon.dart';

/// Loads and caches the editable offline `assets/data/slop_lexicon.json` lexicon.
class SlopLexiconRepository {
  SlopLexiconRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const String assetPath = 'assets/data/slop_lexicon.json';

  final AssetBundle _bundle;
  SlopLexicon? _cached;

  Future<SlopLexicon> load() async {
    final existing = _cached;
    if (existing != null) return existing;
    final raw = await _bundle.loadString(assetPath);
    final parsed = SlopLexicon.fromJson(raw);
    _cached = parsed;
    return parsed;
  }
}
