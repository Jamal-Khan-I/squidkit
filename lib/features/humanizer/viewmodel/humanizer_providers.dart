import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/slop_lexicon_repository.dart';
import '../domain/human_score_detector.dart';
import '../domain/offline_humanizer_service.dart';
import '../domain/slop_lexicon.dart';

final slopLexiconRepositoryProvider = Provider<SlopLexiconRepository>((ref) {
  return SlopLexiconRepository();
});

final slopLexiconProvider = FutureProvider<SlopLexicon>((ref) {
  return ref.watch(slopLexiconRepositoryProvider).load();
});

final humanScoreDetectorProvider = FutureProvider<HumanScoreDetector>((
  ref,
) async {
  final lexicon = await ref.watch(slopLexiconProvider.future);
  return HumanScoreDetector(lexicon);
});

final offlineHumanizerServiceProvider = FutureProvider<OfflineHumanizerService>(
  (ref) async {
    final lexicon = await ref.watch(slopLexiconProvider.future);
    final detector = await ref.watch(humanScoreDetectorProvider.future);
    return OfflineHumanizerService(lexicon: lexicon, detector: detector);
  },
);
