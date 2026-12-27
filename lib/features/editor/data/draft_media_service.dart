import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';

/// Maximum number of images supported on a single LinkedIn photo post.
const int kMaxDraftPhotos = 9;

/// Result returned after copying a picked PDF into persistent app storage.
class PickedPdfDocument {
  const PickedPdfDocument({required this.path, required this.title});

  final String path;
  final String title;
}

/// Cached cover thumbnail + total page count for a local PDF attachment.
class PdfDocumentSummary {
  const PdfDocumentSummary({required this.coverPng, required this.pageCount});

  final Uint8List? coverPng;
  final int pageCount;
}

/// Cached rasterized pages for the swipeable LinkedIn PDF carousel preview.
class PdfCarouselData {
  const PdfCarouselData({required this.pages, required this.totalPages});

  final List<Uint8List> pages;
  final int totalPages;
}

/// Manages persistent local media files under `<appDocs>/draft_media/` and
/// caches rasterized PDF previews so swiping stays locked at 60/120 fps.
class DraftMediaService {
  DraftMediaService({ImagePicker? imagePicker})
    : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;
  static const Uuid _uuid = Uuid();
  static const String _mediaFolderName = 'draft_media';

  final Map<String, PdfDocumentSummary> _summaryCache = {};
  final Map<String, PdfCarouselData> _carouselCache = {};

  Future<Directory> getMediaDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(docsDir.path, _mediaFolderName));
    if (!mediaDir.existsSync()) {
      await mediaDir.create(recursive: true);
    }
    return mediaDir;
  }

  /// Picks up to [remainingSlots] images and copies them into `<appDocs>/draft_media/`
  /// so OS cache cleanup never breaks draft attachments.
  Future<List<String>> pickAndPersistImages({
    required int remainingSlots,
  }) async {
    if (remainingSlots <= 0) return const <String>[];
    final picked = await _imagePicker.pickMultiImage(
      limit: remainingSlots > 1 ? remainingSlots : null,
      imageQuality: 92,
    );
    if (picked.isEmpty) return const <String>[];

    final mediaDir = await getMediaDirectory();
    final capped = picked.take(remainingSlots);
    final savedPaths = <String>[];

    for (final xFile in capped) {
      final rawExt = p.extension(xFile.path).toLowerCase();
      final ext = _isAllowedImageExtension(rawExt) ? rawExt : '.jpg';
      final targetPath = p.join(mediaDir.path, '${_uuid.v4()}$ext');
      final bytes = await xFile.readAsBytes();
      await File(targetPath).writeAsBytes(bytes, flush: true);
      savedPaths.add(targetPath);
    }

    return savedPaths;
  }

  /// Picks a `.pdf` document, copies it into `<appDocs>/draft_media/`, and
  /// returns its persistent path plus default LinkedIn document title.
  Future<PickedPdfDocument?> pickAndPersistPdf() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (files.isEmpty) return null;
    final file = files.first;
    final sourcePath = file.path;
    final mediaDir = await getMediaDirectory();
    final targetPath = p.join(mediaDir.path, '${_uuid.v4()}.pdf');

    if (sourcePath != null && sourcePath.isNotEmpty) {
      final sourceFile = File(sourcePath);
      if (sourceFile.existsSync()) {
        await sourceFile.copy(targetPath);
      } else {
        final bytes = await file.readAsBytes();
        await File(targetPath).writeAsBytes(bytes, flush: true);
      }
    } else {
      final bytes = await file.readAsBytes();
      await File(targetPath).writeAsBytes(bytes, flush: true);
    }

    final rawName = file.name.trim();
    final title = p.basenameWithoutExtension(
      rawName.isNotEmpty ? rawName : 'Document.pdf',
    );
    return PickedPdfDocument(
      path: targetPath,
      title: title.trim().isNotEmpty ? title.trim() : 'Document',
    );
  }

  /// Safely deletes orphaned local media files stored under `draft_media/`.
  Future<void> deleteMediaFiles(List<String> paths) async {
    if (paths.isEmpty) return;
    for (final rawPath in paths) {
      _summaryCache.remove(rawPath);
      _carouselCache.remove(rawPath);
      if (!rawPath.contains(_mediaFolderName)) continue;
      try {
        final file = File(rawPath);
        if (file.existsSync()) {
          await file.delete();
        }
      } on FileSystemException {
        // Ignore missing/already-removed files during cleanup.
      }
    }
  }

  PdfDocumentSummary? getCachedPdfSummary(String pdfPath) =>
      _summaryCache[pdfPath];

  PdfCarouselData? getCachedPdfCarousel(String pdfPath) =>
      _carouselCache[pdfPath];

  /// Loads and caches the PDF cover PNG plus total page count asynchronously.
  Future<PdfDocumentSummary> loadPdfSummary(String pdfPath) async {
    final cached = _summaryCache[pdfPath];
    if (cached != null) return cached;

    final file = File(pdfPath);
    if (!file.existsSync()) {
      return const PdfDocumentSummary(coverPng: null, pageCount: 0);
    }

    try {
      final bytes = await file.readAsBytes();
      Uint8List? cover;
      var count = 0;

      // Render cover at compact DPI and count all pages efficiently.
      await for (final page in Printing.raster(bytes, dpi: 96)) {
        if (count == 0) {
          cover = await page.toPng();
        }
        count++;
      }

      final summary = PdfDocumentSummary(coverPng: cover, pageCount: count);
      _summaryCache[pdfPath] = summary;
      return summary;
    } on Object {
      return const PdfDocumentSummary(coverPng: null, pageCount: 0);
    }
  }

  /// Rasterizes and caches PDF pages for the swipeable LinkedIn PDF carousel.
  Future<PdfCarouselData> rasterizePdfCarousel(
    String pdfPath, {
    double dpi = 144,
    int maxPages = 30,
  }) async {
    final cached = _carouselCache[pdfPath];
    if (cached != null) return cached;

    final file = File(pdfPath);
    if (!file.existsSync()) {
      return const PdfCarouselData(pages: <Uint8List>[], totalPages: 0);
    }

    try {
      final bytes = await file.readAsBytes();
      final pages = <Uint8List>[];
      var total = 0;

      await for (final page in Printing.raster(bytes, dpi: dpi)) {
        if (pages.length < maxPages) {
          pages.add(await page.toPng());
        }
        total++;
      }

      final data = PdfCarouselData(pages: pages, totalPages: total);
      _carouselCache[pdfPath] = data;
      _summaryCache[pdfPath] = PdfDocumentSummary(
        coverPng: pages.isNotEmpty ? pages.first : null,
        pageCount: total,
      );
      return data;
    } on Object {
      return const PdfCarouselData(pages: <Uint8List>[], totalPages: 0);
    }
  }

  static bool _isAllowedImageExtension(String ext) {
    return ext == '.jpg' ||
        ext == '.jpeg' ||
        ext == '.png' ||
        ext == '.webp' ||
        ext == '.heic';
  }
}

final draftMediaServiceProvider = Provider<DraftMediaService>((ref) {
  return DraftMediaService();
});

final pdfSummaryProvider = FutureProvider.family<PdfDocumentSummary, String>((
  ref,
  pdfPath,
) {
  return ref.watch(draftMediaServiceProvider).loadPdfSummary(pdfPath);
});

final pdfCarouselProvider = FutureProvider.family<PdfCarouselData, String>((
  ref,
  pdfPath,
) {
  return ref.watch(draftMediaServiceProvider).rasterizePdfCarousel(pdfPath);
});
