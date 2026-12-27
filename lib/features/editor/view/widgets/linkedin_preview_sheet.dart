import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/theme/liquid_tokens.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/frosted_sheet.dart';
import '../../../../core/widgets/frosted_snackbar.dart';
import '../../../../core/widgets/tonal_card.dart';
import '../../../humanizer/domain/humanizer_models.dart';
import '../../../humanizer/viewmodel/humanizer_providers.dart';
import '../../../studio/domain/draft_models.dart';
import '../../../studio/view/widgets/quick_create_sheets.dart';
import '../../../studio/viewmodel/studio_providers.dart';
import '../../data/draft_media_service.dart';
import '../../domain/linkedin_text_metrics.dart';

/// Opens the authentic Live LinkedIn Feed Preview sheet rendering real local
/// photo grids (1 / 2 / 3 / 4+) or a swipeable rasterized PDF carousel, with
/// dynamic `"…see more"` fold behavior and clean `Share Media` / `Copy` actions.
Future<void> showLinkedInPreviewSheet(
  BuildContext context, {
  required String body,
  required DraftMediaType mediaType,
  required List<String> mediaPaths,
  String? pdfTitle,
}) {
  return showLiquidGlassSheet<void>(
    context,
    maxHeightFactor: 0.92,
    builder: (_) => _LinkedInPreviewSheetContent(
      body: body,
      mediaType: mediaType,
      mediaPaths: mediaPaths,
      pdfTitle: pdfTitle,
    ),
  );
}

class _LinkedInPreviewSheetContent extends ConsumerStatefulWidget {
  const _LinkedInPreviewSheetContent({
    required this.body,
    required this.mediaType,
    required this.mediaPaths,
    this.pdfTitle,
  });

  final String body;
  final DraftMediaType mediaType;
  final List<String> mediaPaths;
  final String? pdfTitle;

  @override
  ConsumerState<_LinkedInPreviewSheetContent> createState() =>
      _LinkedInPreviewSheetContentState();
}

class _LinkedInPreviewSheetContentState
    extends ConsumerState<_LinkedInPreviewSheetContent> {
  bool _isDesktop = false;
  bool _expanded = false;

  bool get _hasMedia =>
      widget.mediaType != DraftMediaType.none && widget.mediaPaths.isNotEmpty;

  Future<String> _invisibleStrippedText() async {
    try {
      final service = await ref.read(offlineHumanizerServiceProvider.future);
      return service
          .humanize(
            widget.body,
            options: const HumanizeOptions(
              stripInvisible: true,
              cleanSlop: false,
              replaceEmDashes: false,
              replaceCurlyQuotes: false,
              normalizeOtherTypography: false,
            ),
          )
          .cleanedText;
    } on Object {
      return widget.body;
    }
  }

  Future<void> _copyText() async {
    final clean = await _invisibleStrippedText();
    await Clipboard.setData(ClipboardData(text: clean));
    if (!mounted) return;
    AppHaptics.light();
    showFrostedSnackBar(
      context,
      message: 'Copied clean text for LinkedIn.',
      icon: LucideIcons.copyCheck,
    );
  }

  Future<void> _shareMedia() async {
    if (!_hasMedia) return;
    final clean = await _invisibleStrippedText();
    final xFiles = widget.mediaPaths
        .where((p) => File(p).existsSync())
        .map((p) => XFile(p))
        .toList(growable: false);
    if (xFiles.isEmpty) {
      if (!mounted) return;
      showFrostedSnackBar(
        context,
        message: 'Attached media file could not be found on this device.',
        icon: LucideIcons.circleAlert,
      );
      return;
    }
    await SharePlus.instance.share(
      ShareParams(files: xFiles, text: clean.trim().isNotEmpty ? clean : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final profile =
        ref.watch(previewProfileProvider).value ?? const PreviewProfileModel();

    final cardWidth = _isDesktop
        ? kLinkedInDesktopCardWidth
        : kLinkedInMobileCardWidth;
    final feedTextWidth = _isDesktop
        ? kLinkedInDesktopTextWidth
        : kLinkedInMobileTextWidth;

    // Dynamic fold: shorter when media is attached so media stays visible above the fold.
    final int maxChars;
    final int maxLines;
    if (_hasMedia) {
      maxChars = _isDesktop ? 160 : 120;
      maxLines = _isDesktop ? 3 : 2;
    } else {
      maxChars = _isDesktop ? 240 : 160;
      maxLines = _isDesktop ? 5 : 3;
    }

    final isDark = tokens.brightness == Brightness.dark;
    final liCardBg = isDark ? const Color(0xFF1B1F23) : const Color(0xFFFFFFFF);
    final liPrimary = isDark
        ? const Color(0xFFEBEFF2)
        : const Color(0xFF191919);
    final liSecondary = isDark
        ? const Color(0xFF9EA6AE)
        : const Color(0xFF666666);
    final liDivider = isDark
        ? const Color(0xFF2E3338)
        : const Color(0xFFE8E6DF);
    final liLink = isDark ? const Color(0xFF70B5F9) : const Color(0xFF0A66C2);

    final feedTextStyle = TextStyle(
      fontFamily: 'sans-serif',
      fontSize: 14,
      height: 1.42,
      color: liPrimary,
    );

    final fold = LinkedInFoldCalculator.compute(
      rawText: widget.body,
      feedStyle: feedTextStyle,
      feedTextWidth: feedTextWidth,
      maxChars: maxChars,
      maxLines: maxLines,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Clean header with ONLY Mobile|Desktop and Folded|Expanded toggles
        Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceMd,
            tokens.spaceXs + 2,
            tokens.spaceMd,
            tokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'LinkedIn preview',
                      style: tokens.displayHeading(fontSize: 22),
                    ),
                  ),
                  Text(
                    _isDesktop ? '555px' : '360px',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SegmentedToggle(
                      leftLabel: 'Mobile',
                      leftIcon: LucideIcons.smartphone,
                      rightLabel: 'Desktop',
                      rightIcon: LucideIcons.monitor,
                      isRightSelected: _isDesktop,
                      onChanged: (desktop) {
                        AppHaptics.selection();
                        setState(() => _isDesktop = desktop);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SegmentedToggle(
                      leftLabel: 'Folded',
                      rightLabel: 'Expanded',
                      isRightSelected: _expanded,
                      onChanged: (exp) {
                        AppHaptics.selection();
                        setState(() => _expanded = exp);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Scrollable authentic feed card mockup
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              tokens.spaceMd,
              tokens.spaceXs,
              tokens.spaceMd,
              tokens.spaceMd,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final card = SizedBox(
                  width: cardWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: liCardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: liDivider, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Author row
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ProfileAvatar(
                                profile: profile,
                                bgColor: tokens.accentSoft,
                                fgColor: tokens.accentActiveFg,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            profile.resolvedName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: liPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '· You',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: liSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      profile.resolvedHeadline,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: liSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Row(
                                      children: [
                                        Text(
                                          'Just now · ',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: liSecondary,
                                          ),
                                        ),
                                        Icon(
                                          LucideIcons.globe,
                                          size: 12,
                                          color: liSecondary,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              GestureDetector(
                                onTap: () => showPreviewProfileEditorSheet(
                                  context,
                                  initialName: profile.displayName,
                                  initialHeadline: profile.headline,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    'Edit',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: liLink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Post body with tappable dynamic "…see more" fold
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            _hasMedia ? 10 : 12,
                          ),
                          child: _PreviewBodyText(
                            rawText: widget.body,
                            cutoffOffset: fold.cutoffOffset,
                            isTruncated: fold.isTruncated,
                            expanded: _expanded,
                            style: feedTextStyle,
                            mutedColor: liSecondary,
                            onSeeMoreTap: () =>
                                setState(() => _expanded = !_expanded),
                          ),
                        ),

                        // Real Photo Grid (1/2/3/4+) or real swipeable PDF carousel
                        if (widget.mediaType == DraftMediaType.images &&
                            widget.mediaPaths.isNotEmpty)
                          _LinkedInPhotoGrid(
                            paths: widget.mediaPaths,
                            cardWidth: cardWidth,
                            gapColor: liCardBg,
                            isDark: isDark,
                          )
                        else if (widget.mediaType == DraftMediaType.pdf &&
                            widget.mediaPaths.isNotEmpty)
                          _LinkedInPdfCarousel(
                            pdfPath: widget.mediaPaths.first,
                            title: (widget.pdfTitle?.trim().isNotEmpty ?? false)
                                ? widget.pdfTitle!.trim()
                                : 'Document',
                            cardWidth: cardWidth,
                            isDark: isDark,
                          ),

                        // Static reaction/action footer (zero fake engagement numbers)
                        Container(
                          height: 1,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          color: liDivider,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _StaticActionItem(
                                icon: LucideIcons.thumbsUp,
                                label: 'Like',
                                color: liSecondary,
                              ),
                              _StaticActionItem(
                                icon: LucideIcons.messageCircle,
                                label: 'Comment',
                                color: liSecondary,
                              ),
                              _StaticActionItem(
                                icon: LucideIcons.repeat2,
                                label: 'Repost',
                                color: liSecondary,
                              ),
                              _StaticActionItem(
                                icon: LucideIcons.send,
                                label: 'Send',
                                color: liSecondary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                return Column(
                  children: [
                    if (cardWidth > constraints.maxWidth)
                      FittedBox(fit: BoxFit.scaleDown, child: card)
                    else
                      Center(child: card),
                    const SizedBox(height: 12),
                    TonalCard(
                      level: TonalSurfaceLevel.secondary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            fold.isTruncated
                                ? LucideIcons.scissors
                                : LucideIcons.circleCheck,
                            size: 15,
                            color: fold.isTruncated
                                ? tokens.accent
                                : StudioColors.scoreTone(85, tokens),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              fold.isTruncated
                                  ? 'Fold active at ${fold.cutoffOffset} chars '
                                        '(${_isDesktop ? 'desktop' : 'mobile'}, '
                                        '${_hasMedia ? 'with media' : 'text-only'}).'
                                  : 'Entire post fits above the '
                                        '${_isDesktop ? 'desktop' : 'mobile'} fold.',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: tokens.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),

        // Bottom handoff bar: Share Media (when attached) + Copy for LinkedIn
        Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceMd,
            tokens.spaceXs,
            tokens.spaceMd,
            tokens.spaceMd,
          ),
          child: Row(
            children: [
              if (_hasMedia) ...[
                Expanded(
                  child: TonalCard(
                    level: TonalSurfaceLevel.secondary,
                    borderRadius: tokens.radiusPill,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    onTap: _shareMedia,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.share2,
                          size: 16,
                          color: tokens.textPrimary,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Share media',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  fontSize: 13.5,
                                  color: tokens.textPrimary,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: _hasMedia ? 1 : 1,
                child: FilledButton.icon(
                  onPressed: widget.body.trim().isEmpty ? null : _copyText,
                  icon: const Icon(LucideIcons.copy, size: 16),
                  label: const Text(
                    'Copy for LinkedIn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Real LinkedIn-style multi-photo grid rendering actual local image files.
class _LinkedInPhotoGrid extends StatelessWidget {
  const _LinkedInPhotoGrid({
    required this.paths,
    required this.cardWidth,
    required this.gapColor,
    required this.isDark,
  });

  final List<String> paths;
  final double cardWidth;
  final Color gapColor;
  final bool isDark;

  Widget _tile(String path, {int? cacheWidth, int extraOverlay = 0}) {
    final file = File(path);
    final placeholderBg = isDark
        ? const Color(0xFF252A30)
        : const Color(0xFFEFECE6);

    Widget img = file.existsSync()
        ? Image.file(
            file,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            cacheWidth: cacheWidth ?? 720,
            errorBuilder: (_, _, _) => ColoredBox(
              color: placeholderBg,
              child: const Center(child: Icon(LucideIcons.imageOff, size: 22)),
            ),
          )
        : ColoredBox(
            color: placeholderBg,
            child: const Center(child: Icon(LucideIcons.imageOff, size: 22)),
          );

    if (extraOverlay > 0) {
      img = Stack(
        fit: StackFit.expand,
        children: [
          img,
          ColoredBox(
            color: Colors.black.withValues(alpha: 0.56),
            child: Center(
              child: Text(
                '+$extraOverlay',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return img;
  }

  @override
  Widget build(BuildContext context) {
    final count = paths.length;
    const gap = 2.0;

    // 1 photo: crisp full-width natural aspect ratio capped like LinkedIn feed.
    if (count == 1) {
      final file = File(paths.first);
      final placeholderBg = isDark
          ? const Color(0xFF252A30)
          : const Color(0xFFEFECE6);

      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: cardWidth * 1.25,
          minHeight: 160,
        ),
        child: SizedBox(
          width: double.infinity,
          child: file.existsSync()
              ? Image.file(
                  file,
                  fit: BoxFit.cover,
                  width: cardWidth,
                  cacheWidth: 1080,
                  errorBuilder: (_, _, _) => ColoredBox(
                    color: placeholderBg,
                    child: const SizedBox(
                      height: 200,
                      child: Center(
                        child: Icon(LucideIcons.imageOff, size: 24),
                      ),
                    ),
                  ),
                )
              : ColoredBox(
                  color: placeholderBg,
                  child: const SizedBox(
                    height: 200,
                    child: Center(child: Icon(LucideIcons.imageOff, size: 24)),
                  ),
                ),
        ),
      );
    }

    // 2 photos: 2-column side-by-side grid with 2px gap.
    if (count == 2) {
      return ColoredBox(
        color: gapColor,
        child: SizedBox(
          height: cardWidth * 0.62,
          child: Row(
            children: [
              Expanded(child: _tile(paths[0], cacheWidth: 540)),
              const SizedBox(width: gap),
              Expanded(child: _tile(paths[1], cacheWidth: 540)),
            ],
          ),
        ),
      );
    }

    // 3 photos: 1 wide hero on top + 2 equal below.
    if (count == 3) {
      return ColoredBox(
        color: gapColor,
        child: Column(
          children: [
            SizedBox(
              height: cardWidth * 0.56,
              width: double.infinity,
              child: _tile(paths[0], cacheWidth: 1080),
            ),
            const SizedBox(height: gap),
            SizedBox(
              height: cardWidth * 0.42,
              child: Row(
                children: [
                  Expanded(child: _tile(paths[1], cacheWidth: 540)),
                  const SizedBox(width: gap),
                  Expanded(child: _tile(paths[2], cacheWidth: 540)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // 4+ photos: clean 2x2 grid with translucent +N counter overlay on tile 4.
    final extra = count > 4 ? count - 4 : 0;
    final tileHeight = cardWidth * 0.44;
    return ColoredBox(
      color: gapColor,
      child: Column(
        children: [
          SizedBox(
            height: tileHeight,
            child: Row(
              children: [
                Expanded(child: _tile(paths[0], cacheWidth: 540)),
                const SizedBox(width: gap),
                Expanded(child: _tile(paths[1], cacheWidth: 540)),
              ],
            ),
          ),
          const SizedBox(height: gap),
          SizedBox(
            height: tileHeight,
            child: Row(
              children: [
                Expanded(child: _tile(paths[2], cacheWidth: 540)),
                const SizedBox(width: gap),
                Expanded(
                  child: _tile(paths[3], cacheWidth: 540, extraOverlay: extra),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Real swipeable LinkedIn PDF document carousel backed by cached `Printing.raster` pages.
/// Zero `BackdropFilter` inside `PageView`.
class _LinkedInPdfCarousel extends ConsumerStatefulWidget {
  const _LinkedInPdfCarousel({
    required this.pdfPath,
    required this.title,
    required this.cardWidth,
    required this.isDark,
  });

  final String pdfPath;
  final String title;
  final double cardWidth;
  final bool isDark;

  @override
  ConsumerState<_LinkedInPdfCarousel> createState() =>
      _LinkedInPdfCarouselState();
}

class _LinkedInPdfCarouselState extends ConsumerState<_LinkedInPdfCarousel> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index, int maxCount) {
    final target = index.clamp(0, maxCount - 1);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final carouselAsync = ref.watch(pdfCarouselProvider(widget.pdfPath));
    final headerBg = widget.isDark
        ? const Color(0xFF283138)
        : const Color(0xFF2C363F);
    final frameBg = widget.isDark
        ? const Color(0xFF121518)
        : const Color(0xFFE9E7E2);

    return carouselAsync.when(
      loading: () => Column(
        children: [
          _buildHeader(headerBg, 0),
          Container(
            height: widget.cardWidth * 0.9,
            width: double.infinity,
            color: frameBg,
            child: const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ],
      ),
      error: (_, _) => Column(
        children: [
          _buildHeader(headerBg, 0),
          Container(
            height: 180,
            width: double.infinity,
            color: frameBg,
            child: const Center(
              child: Text(
                'Could not preview PDF pages',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ),
        ],
      ),
      data: (data) {
        final pages = data.pages;
        final total = data.totalPages > 0 ? data.totalPages : pages.length;

        if (pages.isEmpty) {
          return Column(
            children: [
              _buildHeader(headerBg, total),
              Container(
                height: 180,
                width: double.infinity,
                color: frameBg,
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.fileText, size: 28),
                      SizedBox(height: 6),
                      Text('PDF attached', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        final safePage = _currentPage.clamp(0, pages.length - 1);
        final progress = pages.length <= 1
            ? 1.0
            : (safePage + 1) / pages.length;

        return Column(
          children: [
            _buildHeader(headerBg, total),
            SizedBox(
              height: widget.cardWidth * 1.02,
              width: double.infinity,
              child: Stack(
                children: [
                  ColoredBox(
                    color: frameBg,
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: pages.length,
                      onPageChanged: (idx) =>
                          setState(() => _currentPage = idx),
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.all(6),
                          child: Image.memory(
                            pages[index],
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          ),
                        );
                      },
                    ),
                  ),
                  if (pages.length > 1 && safePage > 0)
                    Positioned(
                      left: 8,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _CarouselArrowButton(
                          icon: LucideIcons.chevronLeft,
                          onTap: () => _goToPage(safePage - 1, pages.length),
                        ),
                      ),
                    ),
                  if (pages.length > 1 && safePage < pages.length - 1)
                    Positioned(
                      right: 8,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _CarouselArrowButton(
                          icon: LucideIcons.chevronRight,
                          onTap: () => _goToPage(safePage + 1, pages.length),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${safePage + 1} / $total',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Bottom page progress bar
            SizedBox(
              height: 3,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: widget.isDark
                        ? const Color(0xFF2E3338)
                        : const Color(0xFFDAD6CE),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress,
                    child: const ColoredBox(color: Color(0xFF0A66C2)),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(Color bg, int totalPages) {
    final pagesLabel = totalPages > 0
        ? ' · $totalPages page${totalPages == 1 ? '' : 's'}'
        : '';
    return Container(
      width: double.infinity,
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          const Icon(LucideIcons.fileText, size: 14, color: Colors.white70),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${widget.title}$pagesLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarouselArrowButton extends StatelessWidget {
  const _CarouselArrowButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.56),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }
}

class _PreviewBodyText extends StatelessWidget {
  const _PreviewBodyText({
    required this.rawText,
    required this.cutoffOffset,
    required this.isTruncated,
    required this.expanded,
    required this.style,
    required this.mutedColor,
    required this.onSeeMoreTap,
  });

  final String rawText;
  final int cutoffOffset;
  final bool isTruncated;
  final bool expanded;
  final TextStyle style;
  final Color mutedColor;
  final VoidCallback onSeeMoreTap;

  @override
  Widget build(BuildContext context) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (normalized.trim().isEmpty) {
      return Text(
        'Write your post to preview how it breaks above the fold.',
        style: style.copyWith(color: mutedColor),
      );
    }

    if (!isTruncated) {
      return Text(normalized, style: style);
    }

    if (expanded) {
      return GestureDetector(
        onTap: onSeeMoreTap,
        child: Text(normalized, style: style),
      );
    }

    final safeEnd = cutoffOffset.clamp(0, normalized.length);
    final visible = normalized.substring(0, safeEnd).trimRight();

    return GestureDetector(
      onTap: onSeeMoreTap,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: visible),
            TextSpan(
              text: ' \u2026see more',
              style: style.copyWith(
                color: mutedColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({
    required this.profile,
    required this.bgColor,
    required this.fgColor,
  });

  final PreviewProfileModel profile;
  final Color bgColor;
  final Color fgColor;

  @override
  Widget build(BuildContext context) {
    if (profile.photoUrl != null && profile.photoUrl!.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          profile.photoUrl!,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
      child: Center(
        child: Text(
          profile.initials,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: fgColor,
          ),
        ),
      ),
    );
  }
}

class _StaticActionItem extends StatelessWidget {
  const _StaticActionItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _SegmentedToggle extends StatelessWidget {
  const _SegmentedToggle({
    required this.leftLabel,
    required this.rightLabel,
    required this.isRightSelected,
    required this.onChanged,
    this.leftIcon,
    this.rightIcon,
  });

  final String leftLabel;
  final String rightLabel;
  final IconData? leftIcon;
  final IconData? rightIcon;
  final bool isRightSelected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    Widget segment(String label, IconData? icon, bool selected, bool isRight) {
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(isRight),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? tokens.elevated : Colors.transparent,
              borderRadius: BorderRadius.circular(tokens.radiusPill),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 13,
                    color: selected ? tokens.accent : tokens.textSecondary,
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? tokens.textPrimary
                          : tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.secondary,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      child: Row(
        children: [
          segment(leftLabel, leftIcon, !isRightSelected, false),
          segment(rightLabel, rightIcon, isRightSelected, true),
        ],
      ),
    );
  }
}
