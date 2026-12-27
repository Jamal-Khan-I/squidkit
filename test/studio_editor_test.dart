import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:squidkit/app/app.dart';
import 'package:squidkit/core/database/app_database.dart';
import 'package:squidkit/features/editor/data/draft_media_service.dart';
import 'package:squidkit/features/editor/view/widgets/linkedin_preview_sheet.dart';
import 'package:squidkit/features/humanizer/domain/slop_lexicon.dart';
import 'package:squidkit/features/humanizer/viewmodel/humanizer_providers.dart';
import 'package:squidkit/features/studio/data/draft_repository.dart';
import 'package:squidkit/features/studio/domain/draft_models.dart';

// Valid 1x1 transparent PNG bytes for real Image.file / Image.memory rendering.
final Uint8List _tinyPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  late SlopLexicon testLexicon;
  late Directory tempMediaDir;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    final raw = File('assets/data/slop_lexicon.json').readAsStringSync();
    testLexicon = SlopLexicon.fromJson(raw);
    tempMediaDir = Directory.systemTemp.createTempSync('squidkit_media_test_');
  });

  tearDownAll(() {
    if (tempMediaDir.existsSync()) {
      tempMediaDir.deleteSync(recursive: true);
    }
  });

  List<String> createTempImages(int count, String prefix) {
    final paths = <String>[];
    for (var i = 0; i < count; i++) {
      final f = File('${tempMediaDir.path}/${prefix}_$i.png')
        ..writeAsBytesSync(_tinyPngBytes);
      paths.add(f.path);
    }
    return paths;
  }

  Future<AppDatabase> createReadyDb({String themeMode = 'light'}) async {
    final db = AppDatabase(NativeDatabase.memory());
    await db.setOnboardingCompleted(true);
    await db.updateThemeMode(themeMode);
    return db;
  }

  Widget wrapApp(AppDatabase db, {List<dynamic> extraOverrides = const []}) {
    return ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        slopLexiconProvider.overrideWith((_) async => testLexicon),
        ...extraOverrides.cast(),
      ],
      child: const SquidkitApp(),
    );
  }

  testWidgets(
    'lazy draft creation discards empty draft on Back without saving to Drift',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = await createReadyDb();
      try {
        await tester.pumpWidget(wrapApp(db));
        await tester.pumpAndSettle();

        expect(find.text('Your writing studio is empty'), findsOneWidget);

        // Tap "+" FAB -> opens clean blank editor without inserting a row.
        await tester.tap(find.bySemanticsLabel('Create'));
        await tester.pumpAndSettle();

        expect(find.text('0/3,000'), findsOneWidget);
        expect(find.text('Media'), findsOneWidget);
        expect(find.text('Check'), findsOneWidget);
        expect(find.text('Preview'), findsOneWidget);
        expect(find.text('Saved'), findsNothing);
        expect(find.text('Builder'), findsNothing);
        expect(find.text('Storyteller'), findsNothing);
        expect(await db.getDrafts(), isEmpty);

        // Press Back without writing text or attaching media -> zero drafts created!
        await tester.tap(find.byIcon(LucideIcons.arrowLeft));
        await tester.pumpAndSettle();

        expect(await db.getDrafts(), isEmpty);
        expect(find.text('Your writing studio is empty'), findsOneWidget);
        expect(find.text('Untitled draft'), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await db.close();
      }
    },
  );

  testWidgets(
    'saves draft lazily once text typed, zero Creator mode, clean top bar at 360x780, and strips invisible chars on copy',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final db = await createReadyDb();
      try {
        await tester.pumpWidget(wrapApp(db));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Write first post'));
        await tester.pumpAndSettle();

        // Enter 20+ words with invisible char & slop cliché.
        const rawDraft =
            "In today's fast-paced world, we leverage robust systems to ship cleaner updates.\u200B "
            'Here is a second sentence with enough words to cross twenty words cleanly.';
        await tester.enterText(find.byType(TextField), rawDraft);
        await tester.pump(const Duration(milliseconds: 550));
        await tester.pumpAndSettle();

        // "Saved" is visible and does not overflow at 360px.
        expect(find.text('Saved'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect((await db.getDrafts()).length, 1);

        // Open Media sheet -> shows exactly Add photos & Add PDF document.
        await tester.tap(find.text('Media'));
        await tester.pumpAndSettle();
        expect(find.text('Add photos'), findsOneWidget);
        expect(find.text('Add PDF document'), findsOneWidget);
        Navigator.of(tester.element(find.text('Attach media'))).pop();
        await tester.pumpAndSettle();

        // Open Preview (text-only): no fake ratio chips, no Share media button.
        await tester.tap(find.text('Preview'));
        await tester.pumpAndSettle();
        expect(find.text('LinkedIn preview'), findsOneWidget);
        expect(find.textContaining('Media ratio'), findsNothing);
        expect(find.textContaining('Media frame'), findsNothing);
        expect(find.text('Share media'), findsNothing);
        expect(find.text('Copy for LinkedIn'), findsOneWidget);

        // Copy strips invisible U+200B while preserving wording.
        await tester.tap(find.text('Copy for LinkedIn'));
        await tester.pumpAndSettle();
        expect(copiedText, isNotNull);
        expect(copiedText!.contains('\u200B'), isFalse);

        Navigator.of(tester.element(find.text('LinkedIn preview'))).pop();
        await tester.pumpAndSettle();

        // Return to Studio Home -> no Creator mode badge anywhere!
        await tester.tap(find.byIcon(LucideIcons.arrowLeft));
        await tester.pumpAndSettle();
        expect(find.text('Builder'), findsNothing);
        expect(find.text('Storyteller'), findsNothing);
        expect(find.text('All'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await db.close();
      }
    },
  );

  testWidgets(
    'persists real photos and PDF metadata in Drift and renders Studio media chips',
    (tester) async {
      final db = await createReadyDb();
      try {
        final repo = DraftRepository(db);
        final photos = createTempImages(3, 'persist');
        final fakePdf = File('${tempMediaDir.path}/deck.pdf')
          ..writeAsStringSync('%PDF-1.4 fake');

        await repo.createDraft(
          body: 'Photo carousel launch post with real images.',
          mediaType: DraftMediaType.images,
          mediaPaths: photos,
        );
        await repo.createDraft(
          body: 'PDF guide post with swipeable slides.',
          mediaType: DraftMediaType.pdf,
          mediaPaths: [fakePdf.path],
          pdfTitle: 'Creator Playbook',
        );

        await tester.pumpWidget(
          wrapApp(
            db,
            extraOverrides: [
              pdfSummaryProvider(fakePdf.path).overrideWith(
                (_) async =>
                    PdfDocumentSummary(coverPng: _tinyPngBytes, pageCount: 6),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('3 photos'), findsOneWidget);
        expect(find.textContaining('PDF · 6p'), findsOneWidget);
        expect(find.text('Good morning'), findsNothing);
        expect(find.text('Good afternoon'), findsNothing);
        expect(find.text('Good evening'), findsNothing);
        expect(find.text('Builder'), findsNothing);
        expect(find.text('Storyteller'), findsNothing);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await db.close();
      }
    },
  );

  for (final theme in ['light', 'dark']) {
    testWidgets(
      'LinkedIn Preview renders 1, 2, 3, and 4+ (+N) photo grids and PDF carousel cleanly in $theme mode',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = await createReadyDb(themeMode: theme);
        try {
          final photos = createTempImages(6, 'grid_$theme');
          final fakePdf = File('${tempMediaDir.path}/carousel_$theme.pdf')
            ..writeAsStringSync('%PDF-1.4');

          // Render preview directly via a simple host button inside SquidkitApp theme.
          Future<void> openPreview({
            required DraftMediaType mediaType,
            required List<String> mediaPaths,
            String? pdfTitle,
          }) async {
            final ctx = tester.element(find.text('Studio').first);
            showLinkedInPreviewSheet(
              ctx,
              body:
                  'Line one hook.\n\nLine two detail.\n\n'
                  'Line three extends past the fold so see more triggers cleanly '
                  'when media is attached below.',
              mediaType: mediaType,
              mediaPaths: mediaPaths,
              pdfTitle: pdfTitle,
            );
            await tester.pumpAndSettle();
          }

          await tester.pumpWidget(
            wrapApp(
              db,
              extraOverrides: [
                pdfCarouselProvider(fakePdf.path).overrideWith(
                  (_) async => PdfCarouselData(
                    pages: [_tinyPngBytes, _tinyPngBytes, _tinyPngBytes],
                    totalPages: 3,
                  ),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();

          // 1 photo
          await openPreview(
            mediaType: DraftMediaType.images,
            mediaPaths: photos.take(1).toList(),
          );
          expect(find.text('Share media'), findsOneWidget);
          expect(find.textContaining('Media ratio'), findsNothing);
          expect(find.textContaining('Media frame'), findsNothing);
          expect(find.byType(Image), findsOneWidget);
          expect(tester.takeException(), isNull);
          Navigator.of(tester.element(find.text('LinkedIn preview'))).pop();
          await tester.pumpAndSettle();

          // 2 photos
          await openPreview(
            mediaType: DraftMediaType.images,
            mediaPaths: photos.take(2).toList(),
          );
          expect(find.byType(Image), findsNWidgets(2));
          expect(tester.takeException(), isNull);
          Navigator.of(tester.element(find.text('LinkedIn preview'))).pop();
          await tester.pumpAndSettle();

          // 3 photos
          await openPreview(
            mediaType: DraftMediaType.images,
            mediaPaths: photos.take(3).toList(),
          );
          expect(find.byType(Image), findsNWidgets(3));
          expect(tester.takeException(), isNull);
          Navigator.of(tester.element(find.text('LinkedIn preview'))).pop();
          await tester.pumpAndSettle();

          // 6 photos -> 2x2 grid with +2 overlay on tile 4
          await openPreview(
            mediaType: DraftMediaType.images,
            mediaPaths: photos,
          );
          expect(find.byType(Image), findsNWidgets(4));
          expect(find.text('+2'), findsOneWidget);
          expect(tester.takeException(), isNull);
          Navigator.of(tester.element(find.text('LinkedIn preview'))).pop();
          await tester.pumpAndSettle();

          // PDF Carousel -> header with page count + 1 / 3 indicator + right arrow
          await openPreview(
            mediaType: DraftMediaType.pdf,
            mediaPaths: [fakePdf.path],
            pdfTitle: 'Growth Notes',
          );
          expect(find.text('Growth Notes · 3 pages'), findsOneWidget);
          expect(find.text('1 / 3'), findsOneWidget);
          await tester.tap(find.byIcon(LucideIcons.chevronRight));
          await tester.pumpAndSettle();
          expect(find.text('2 / 3'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(Duration.zero);
          await db.close();
        }
      },
    );
  }

  for (final theme in ['light', 'dark']) {
    testWidgets(
      'compact Studio Home, centered + dock, and grouped Settings fit cleanly at 360x780 ($theme)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = await createReadyDb(themeMode: theme);
        try {
          final repo = DraftRepository(db);
          final photos = createTempImages(2, 'compact_$theme');
          await repo.createDraft(
            body:
                'First hook line for the compact draft row.\n\n'
                'Second line preview snippet showing concise body copy with enough words to score cleanly.',
            status: DraftStatus.ready,
            humanScore: 92,
            mediaType: DraftMediaType.images,
            mediaPaths: photos,
          );
          final pinned = await repo.createDraft(
            body: 'Short draft note\n\nStill shaping the opening idea.',
            status: DraftStatus.draft,
          );
          await repo.saveDraft(id: pinned.id, isPinned: true);

          await tester.pumpWidget(wrapApp(db));
          await tester.pumpAndSettle();

          expect(find.text('Good morning'), findsNothing);
          expect(find.text('Good afternoon'), findsNothing);
          expect(find.text('Good evening'), findsNothing);
          expect(find.textContaining('2 photos'), findsOneWidget);
          expect(find.textContaining('Human 92'), findsOneWidget);
          expect(find.bySemanticsLabel('Create'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Open Settings -> compact single-row Account + WORKSPACE + APPEARANCE
          await tester.tap(find.byIcon(LucideIcons.settings));
          await tester.pumpAndSettle();

          expect(find.text('WORKSPACE'), findsOneWidget);
          expect(find.text('APPEARANCE'), findsOneWidget);
          expect(find.text('Local workspace'), findsOneWidget);
          expect(find.text('Stored on this device'), findsOneWidget);
          expect(find.text('Sign in'), findsOneWidget);
          expect(find.text('Vermilion'), findsOneWidget);
          expect(find.text('Cobalt'), findsOneWidget);
          expect(find.text('Monochrome'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(Duration.zero);
          await db.close();
        }
      },
    );
  }
}
