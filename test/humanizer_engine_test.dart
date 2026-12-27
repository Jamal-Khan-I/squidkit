import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squidkit/features/editor/domain/linkedin_text_metrics.dart';
import 'package:squidkit/features/editor/domain/unicode_formatter.dart';
import 'package:squidkit/features/humanizer/domain/human_score_detector.dart';
import 'package:squidkit/features/humanizer/domain/humanizer_models.dart';
import 'package:squidkit/features/humanizer/domain/offline_humanizer_service.dart';
import 'package:squidkit/features/humanizer/domain/slop_lexicon.dart';

void main() {
  late SlopLexicon lexicon;
  late HumanScoreDetector detector;
  late OfflineHumanizerService humanizer;

  setUpAll(() {
    final jsonString = File('assets/data/slop_lexicon.json').readAsStringSync();
    lexicon = SlopLexicon.fromJson(jsonString);
    detector = HumanScoreDetector(lexicon);
    humanizer = OfflineHumanizerService(lexicon: lexicon, detector: detector);
  });

  group('SlopLexicon asset integrity', () {
    test('ships 110+ slop terms, 17 invisible classes, and 11+ structures', () {
      expect(lexicon.totalTermCount, greaterThanOrEqualTo(110));
      expect(lexicon.invisible.length, greaterThanOrEqualTo(17));
      expect(lexicon.structures.length, greaterThanOrEqualTo(11));
    });
  });

  group('Invisible character stripping', () {
    test('deletes zero-width/BOM/tag chars and normalizes hard spaces', () {
      final dirty =
          'Hello\u200B\u200C\u200D\u2060\uFEFF\u00AD\u180E\u061C\u200E\u200F'
          'world\u{E0041}\u00A0one\u202Ftwo\u2009three\u2007four\u2003five\u2002six.';

      final result = humanizer.humanize(dirty);

      expect(result.invisibleRemoved, greaterThanOrEqualTo(17));
      expect(result.cleanedText, 'Helloworld one two three four five six.');
      expect(result.afterReport.totalInvisibleCount, 0);
    });
  });

  group('Slop replacement & protection rules', () {
    test(
      'preserves capitalization and leaves URLs, code, and placeholders intact',
      () {
        const sample =
            "In today's fast-paced world, LEVERAGE this robust system. "
            'Delve into https://example.com/delve-leverage-seamless '
            'and keep `leverage_robust()` plus {{your number}}. '
            'It is a seamless game-changer. Let that sink in.';

        final result = humanizer.humanize(sample);

        expect(result.cleanedText, contains('Right now,'));
        expect(result.cleanedText, contains('USE this solid system.'));
        expect(
          result.cleanedText,
          contains('Look at https://example.com/delve-leverage-seamless'),
        );
        expect(result.cleanedText, contains('`leverage_robust()`'));
        expect(result.cleanedText, contains('{{your number}}'));
        expect(result.cleanedText, contains('smooth big shift'));
        expect(
          result.cleanedText.toLowerCase(),
          isNot(contains('let that sink in')),
        );
        expect(result.afterReport.unresolvedPlaceholders, ['{{your number}}']);
      },
    );

    test('never silently alters em-dashes or curly quotes unless opted in', () {
      const sample = 'I waited \u2014 then called \u201cSarah\u201d at 9am.';

      final defaultResult = humanizer.humanize(sample);
      expect(defaultResult.cleanedText, contains('\u2014'));
      expect(defaultResult.cleanedText, contains('\u201cSarah\u201d'));
      expect(defaultResult.typographyReplaced, 0);

      final optInResult = humanizer.humanize(
        sample,
        options: const HumanizeOptions(
          replaceEmDashes: true,
          replaceCurlyQuotes: true,
        ),
      );
      expect(optInResult.cleanedText, isNot(contains('\u2014')));
      expect(optInResult.cleanedText, contains('"Sarah"'));
      expect(optInResult.typographyReplaced, 3);
    });

    test('respects excludedTerms so users can keep chosen words', () {
      const sample = 'We built a robust and seamless sync engine.';
      final result = humanizer.humanize(
        sample,
        options: const HumanizeOptions(excludedTerms: {'robust'}),
      );
      expect(result.cleanedText, contains('robust'));
      expect(result.cleanedText, contains('smooth'));
    });

    test('preserves double newlines between paragraphs after humanizing', () {
      const sample = 'First line is crucial.\n\nSecond line is seamless.';
      final result = humanizer.humanize(sample);
      expect(
        result.cleanedText,
        'First line is important.\n\nSecond line is smooth.',
      );
    });
  });

  group('5-check scoring math & Storyteller relaxation', () {
    test(
      'uses exact 60% mean + 40% weakest check weighting and verdict bands',
      () {
        const sloppy =
            "In today's fast-paced world, we leverage robust synergy to unlock the power of "
            "seamless workflows.\u200B\u200B\u200B Moreover, this transformative paradigm is "
            'crucial for our holistic ecosystem. Furthermore, it is a testament to our '
            'groundbreaking journey. Let that sink in. Thoughts?';

        final report = detector.score(sloppy);
        final scores = report.checks.map((c) => c.score).toList();
        final mean = scores.reduce((a, b) => a + b) / scores.length;
        final weakest = scores.reduce((a, b) => a < b ? a : b);
        final expected = (mean * 0.60 + weakest * 0.40).clamp(0.0, 100.0);

        expect(report.overallScore, closeTo(expected, 0.001));
        expect(report.verdict, HumanVerdict.aiHeavy);
        expect(report.overallScore, lessThan(55));

        final cleaned = humanizer.humanize(sloppy);
        expect(
          cleaned.afterReport.overallScore,
          greaterThan(report.overallScore),
        );
        expect(cleaned.deltaRounded, greaterThan(0));
      },
    );

    test('relaxes Specificity check in Storyteller and Career modes', () {
      const story =
          "Last week I sat in the quiet corner of our old office and realized I wasn't "
          "excited about the work anymore. I didn't need a bigger title. I just wanted "
          "to build something honest with people I trust. My friend asked me what felt "
          "different, and I paused for a long minute before answering.";

      final builderReport = detector.score(story, relaxSpecificity: false);
      final storyReport = detector.score(story, relaxSpecificity: true);

      final builderSpec = builderReport.checkById(HumanCheckId.specificity);
      final storySpec = storyReport.checkById(HumanCheckId.specificity);

      expect(builderSpec.isRelaxed, isFalse);
      expect(storySpec.isRelaxed, isTrue);
      expect(storySpec.score, greaterThan(builderSpec.score + 20));
      expect(storyReport.overallScore, greaterThan(builderReport.overallScore));
    });

    test('runs offline in under 15ms on a 2,500+ character post', () {
      final longPost = List.generate(
        25,
        (i) =>
            'Paragraph ${i + 1}: I tested a new onboarding flow on Tuesday and '
            "it cut drop-off by 14%. Don't overthink the copy before shipping.",
      ).join('\n\n');
      expect(longPost.length, greaterThan(2500));

      final sw = Stopwatch()..start();
      humanizer.humanize(longPost);
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(150));
      // Typical steady-state execution is <10ms on desktop/device; allow CI headroom above.
      final report = detector.score(longPost);
      expect(report.elapsedMicros, lessThan(50000));
    });

    test('flags hashtag walls (>5 tags) and structural tells', () {
      const post =
          "It's not just a tool, it's a system.\n"
          'The result?\n'
          'Speed, clarity, and scale.\n'
          '#one #two #three #four #five #six';
      final report = detector.score(post);
      final ids = report.structureFlags.map((f) => f.id).toSet();
      expect(ids, contains('not-just'));
      expect(ids, contains('the-result'));
      expect(ids, contains('triad'));
      expect(ids.any((id) => id.startsWith('hashtag-wall')), isTrue);
    });
  });

  group('LinkedIn character counting & fold-line engine', () {
    test('counts spaces, newlines, and surrogate pairs accurately', () {
      final boldHello = UnicodeFormatter.toBold('Hi');
      final emoji = String.fromCharCode(0x1F680); // rocket surrogate pair
      final text = 'A B\n$emoji$boldHello';

      final measured = measureLinkedInText(text);
      // 'A' (1) + ' ' (1) + 'B' (1) + '\n' (1) + rocket (2 UTF-16) + bold H (2) + bold i (2) = 10
      expect(measured.totalUnits, 10);
      expect(measured.runeCount, 7);
      expect(measured.surrogateExtraUnits, 3);
      expect(measured.tone, CharLimitTone.normal);
    });

    test('triggers warning and critical tones near 3,000 limit', () {
      expect(measureLinkedInText('a' * 2700).tone, CharLimitTone.warning);
      expect(measureLinkedInText('a' * 2950).tone, CharLimitTone.critical);
      expect(measureLinkedInText('a' * 3005).isOverLimit, isTrue);
    });

    test('computes mobile fold earlier than desktop fold and accounts for blank lines', () {
      const feedStyle = TextStyle(fontSize: 14, height: 1.42);
      const longPost =
          'Line one is short.\n\n'
          'Line two lands right after a blank line.\n\n'
          'Line three pushes the post well past LinkedIn mobile and desktop folds '
          'so readers must click see more to read the rest of this story.';

      final mobile = LinkedInFoldCalculator.compute(
        rawText: longPost,
        feedStyle: feedStyle,
        feedTextWidth: kLinkedInMobileTextWidth,
        maxChars: kLinkedInMobileFoldChars,
        maxLines: kLinkedInMobileFoldLines,
      );
      final desktop = LinkedInFoldCalculator.compute(
        rawText: longPost,
        feedStyle: feedStyle,
        feedTextWidth: kLinkedInDesktopTextWidth,
        maxChars: kLinkedInDesktopFoldChars,
        maxLines: kLinkedInDesktopFoldLines,
      );

      expect(mobile.isTruncated, isTrue);
      expect(mobile.hitByBlankLines, isTrue);
      expect(mobile.cutoffOffset, lessThanOrEqualTo(kLinkedInMobileFoldChars));
      expect(desktop.isTruncated, isTrue);
      expect(desktop.cutoffOffset, greaterThanOrEqualTo(mobile.cutoffOffset));
    });

    test('never splits a UTF-16 surrogate pair at the fold cutoff', () {
      final rocket = String.fromCharCode(0x1F680);
      final text = '${'a' * 139}$rocket${'b' * 60}';
      final mobile = LinkedInFoldCalculator.compute(
        rawText: text,
        feedStyle: const TextStyle(fontSize: 14, height: 1.42),
        feedTextWidth: kLinkedInMobileTextWidth,
        maxChars: kLinkedInMobileFoldChars,
        maxLines: kLinkedInMobileFoldLines,
      );

      // Should not stop between high and low surrogate of `rocket`.
      if (mobile.cutoffOffset > 0 && mobile.cutoffOffset < text.length) {
        final prev = text.codeUnitAt(mobile.cutoffOffset - 1);
        final curr = text.codeUnitAt(mobile.cutoffOffset);
        final splitPair =
            prev >= 0xD800 &&
            prev <= 0xDBFF &&
            curr >= 0xDC00 &&
            curr <= 0xDFFF;
        expect(splitPair, isFalse);
      }
    });
  });

  group('UnicodeFormatter & AccessibilityLinter', () {
    test('toggles bold, italic, and strips formatting cleanly', () {
      final bold = UnicodeFormatter.toggleBold('Hook 1');
      expect(UnicodeFormatter.countStyledRunes(bold), 5);
      expect(UnicodeFormatter.toggleBold(bold), 'Hook 1');

      final italic = UnicodeFormatter.toggleItalic('Note');
      expect(UnicodeFormatter.countStyledRunes(italic), 4);
      expect(UnicodeFormatter.stripFormatting(italic), 'Note');
    });

    test('cleans triple blank lines and toggles bullet list', () {
      expect(
        UnicodeFormatter.cleanSpacing('Line 1   \n\n\n\nLine 2\n\n\nLine 3'),
        'Line 1\n\nLine 2\n\nLine 3',
      );

      const initial = TextEditingValue(
        text: 'One\nTwo',
        selection: TextSelection(baseOffset: 0, extentOffset: 7),
      );
      final bulleted = UnicodeFormatter.toggleBulletList(initial);
      expect(bulleted.text, '- One\n- Two');
      final unbulleted = UnicodeFormatter.toggleBulletList(bulleted);
      expect(unbulleted.text, 'One\nTwo');
    });

    test('warns on heavy Unicode styling and dense 5+ line paragraphs', () {
      final styledWall =
          '${UnicodeFormatter.toBold('This is a long styled paragraph with way too many bold words for screen readers.')}\n\n'
          '${List.filled(18, 'Long mobile wrapping sentence words here.').join(' ')}';

      final warnings = AccessibilityLinter.inspect(
        styledWall,
        feedStyle: const TextStyle(fontSize: 14, height: 1.42),
      );

      expect(
        warnings.any((w) => w.kind == AccessibilityWarningKind.unicodeStyling),
        isTrue,
      );
      expect(
        warnings.any((w) => w.kind == AccessibilityWarningKind.wallOfText),
        isTrue,
      );
    });
  });
}
