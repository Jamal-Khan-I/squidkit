import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/frosted_pill.dart';
import '../../../core/widgets/frosted_sheet.dart';
import '../../../core/widgets/frosted_snackbar.dart';
import '../../../core/widgets/tonal_card.dart';
import '../../humanizer/domain/humanizer_models.dart';
import '../../humanizer/view/humanizer_sheet.dart';
import '../../humanizer/viewmodel/humanizer_providers.dart';
import '../../studio/data/draft_repository.dart';
import '../../studio/domain/draft_models.dart';
import '../../studio/viewmodel/studio_providers.dart';
import '../data/draft_media_service.dart';
import '../domain/linkedin_text_metrics.dart';
import '../domain/unicode_formatter.dart';
import 'widgets/linkedin_preview_sheet.dart';
import 'widgets/version_history_sheet.dart';

/// Distraction-free LinkedIn Post Editor with lazy draft creation (zero empty
/// Drift rows), real persistent Photo & PDF attachments, debounced auto-save,
/// Undo/Redo, version history, Unicode formatting toolbar, accessibility
/// linter, live LinkedIn preview, and offline Human Score check.
class DraftEditorScreen extends ConsumerStatefulWidget {
  const DraftEditorScreen({this.draftId, super.key});

  /// Null for a new unsaved draft (lazy persistence until text/media added).
  final String? draftId;

  @override
  ConsumerState<DraftEditorScreen> createState() => _DraftEditorScreenState();
}

class _DraftEditorScreenState extends ConsumerState<DraftEditorScreen> {
  static const Duration _autoSaveDelay = Duration(milliseconds: 400);
  static const int _maxUndoEntries = 60;
  static const Uuid _uuid = Uuid();

  late final TextEditingController _bodyController;
  late final TextEditingController _pdfTitleController;
  late final DraftRepository _repo;
  late final DraftMediaService _mediaService;

  Timer? _autoSaveTimer;
  Future<void> _saveQueue = Future<void>.value();

  String? _draftId;
  bool _persisted = false;
  bool _hydrated = false;
  bool _missing = false;
  bool _isSaving = false;
  bool _isDirty = false;
  bool _ignoreTextChanges = false;
  bool _isExiting = false;

  DraftStatus _status = DraftStatus.draft;
  bool _isPinned = false;
  DraftMediaType _mediaType = DraftMediaType.none;
  List<String> _mediaPaths = const <String>[];
  String? _pdfTitle;

  String _lastSnapshotText = '';
  DateTime _lastSnapshotTime = DateTime.now();

  final List<String> _undoStack = <String>[];
  final List<String> _redoStack = <String>[];
  String _lastRecordedText = '';
  DateTime _lastUndoPush = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _hasMedia =>
      _mediaType != DraftMediaType.none && _mediaPaths.isNotEmpty;

  bool get _hasContent => _bodyController.text.trim().isNotEmpty || _hasMedia;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(draftRepositoryProvider);
    _mediaService = ref.read(draftMediaServiceProvider);
    _bodyController = TextEditingController();
    _pdfTitleController = TextEditingController();
    _bodyController.addListener(_onTextChanged);
    _pdfTitleController.addListener(_onPdfTitleChanged);
    _draftId = widget.draftId;
    _hydrateDraft();
  }

  String _deriveTitle(String body) {
    for (final line in body.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    if (_mediaType == DraftMediaType.pdf && (_pdfTitle?.isNotEmpty ?? false)) {
      return _pdfTitle!;
    }
    return '';
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    if (!_isExiting && _hydrated && !_missing && _isDirty && _hasContent) {
      unawaited(_enqueueSave());
    }
    _bodyController.removeListener(_onTextChanged);
    _pdfTitleController.removeListener(_onPdfTitleChanged);
    _bodyController.dispose();
    _pdfTitleController.dispose();
    super.dispose();
  }

  Future<void> _hydrateDraft() async {
    final incomingId = _draftId;
    if (incomingId == null || incomingId.isEmpty) {
      setState(() {
        _hydrated = true;
        _persisted = false;
      });
      return;
    }

    final draft = await _repo.getDraftById(incomingId);
    if (!mounted) return;
    if (draft == null) {
      setState(() {
        _hydrated = true;
        _missing = true;
      });
      return;
    }

    _ignoreTextChanges = true;
    _bodyController.text = draft.body;
    _pdfTitleController.text = draft.pdfTitle ?? '';
    _ignoreTextChanges = false;

    setState(() {
      _hydrated = true;
      _persisted = true;
      _status = draft.status;
      _isPinned = draft.isPinned;
      _mediaType = draft.mediaType;
      _mediaPaths = List<String>.from(draft.mediaPaths);
      _pdfTitle = draft.pdfTitle;
      _lastSnapshotText = draft.body;
      _lastRecordedText = draft.body;
      _lastSnapshotTime = DateTime.now();
    });
  }

  double? _computeScoreSync(String text) {
    if (text.trim().isEmpty) return null;
    final detector = ref.read(humanScoreDetectorProvider).value;
    if (detector == null) return null;
    return detector.score(text).overallScore;
  }

  void _onTextChanged() {
    if (!_hydrated || _missing || _ignoreTextChanges) return;

    final currentBody = _bodyController.text;
    final now = DateTime.now();
    if (currentBody != _lastRecordedText) {
      final elapsed = now.difference(_lastUndoPush);
      final delta = (currentBody.length - _lastRecordedText.length).abs();
      if (elapsed > const Duration(milliseconds: 900) || delta >= 12) {
        _pushUndoState(_lastRecordedText);
        _lastUndoPush = now;
      }
      _lastRecordedText = currentBody;
      _redoStack.clear();
    }

    if (!_persisted && !_hasContent) {
      setState(() {
        _isDirty = false;
        _isSaving = false;
      });
      return;
    }

    setState(() {
      _isDirty = true;
      _isSaving = true;
    });
    _scheduleAutoSave();
  }

  void _onPdfTitleChanged() {
    if (!_hydrated || _missing || _ignoreTextChanges) return;
    final trimmed = _pdfTitleController.text.trim();
    _pdfTitle = trimmed.isEmpty ? null : trimmed;
    if (!_persisted) return;
    setState(() {
      _isDirty = true;
      _isSaving = true;
    });
    _scheduleAutoSave();
  }

  void _pushUndoState(String snapshot) {
    if (_undoStack.isNotEmpty && _undoStack.last == snapshot) return;
    _undoStack.add(snapshot);
    if (_undoStack.length > _maxUndoEntries) {
      _undoStack.removeAt(0);
    }
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(_autoSaveDelay, _flushSave);
  }

  Future<void> _enqueueSave({bool forceSnapshot = false, String? note}) {
    _saveQueue = _saveQueue.then(
      (_) => _performSave(forceSnapshot: forceSnapshot, note: note),
    );
    return _saveQueue;
  }

  Future<void> _flushSave({bool forceSnapshot = false, String? note}) {
    _autoSaveTimer?.cancel();
    if (!_hydrated || _missing) return Future<void>.value();
    return _enqueueSave(forceSnapshot: forceSnapshot, note: note);
  }

  Future<void> _performSave({bool forceSnapshot = false, String? note}) async {
    final body = _bodyController.text;
    final hasAnyContent = body.trim().isNotEmpty || _hasMedia;

    // Never insert an empty draft row into Drift!
    if (!_persisted && !hasAnyContent) {
      if (mounted) {
        setState(() {
          _isDirty = false;
          _isSaving = false;
        });
      }
      return;
    }

    final title = _deriveTitle(body);
    final score = _computeScoreSync(body);

    if (!_persisted) {
      final newId = _draftId ?? _uuid.v4();
      _draftId = newId;
      await _repo.createDraft(
        id: newId,
        title: title,
        body: body,
        status: _status,
        humanScore: score,
        mediaType: _mediaType,
        mediaPaths: _mediaPaths,
        pdfTitle: _pdfTitle,
      );
      _persisted = true;
      _lastSnapshotText = body;
      _lastSnapshotTime = DateTime.now();
    } else {
      await _repo.saveDraft(
        id: _draftId!,
        title: title,
        body: body,
        status: _status,
        humanScore: score,
        clearHumanScore: score == null,
        isPinned: _isPinned,
        mediaType: _mediaType,
        mediaPaths: _mediaPaths,
        pdfTitle: _pdfTitle,
        clearPdfTitle: _pdfTitle == null,
      );

      final now = DateTime.now();
      final charDelta = (body.length - _lastSnapshotText.length).abs();
      final timeElapsed = now.difference(_lastSnapshotTime);
      final shouldSnapshot =
          forceSnapshot ||
          (body.trim().isNotEmpty &&
              body != _lastSnapshotText &&
              (charDelta >= 80 || timeElapsed >= const Duration(minutes: 2)));

      if (shouldSnapshot) {
        await _repo.saveVersionSnapshot(
          draftId: _draftId!,
          title: title,
          body: body,
          humanScore: score,
          note: note ?? 'Auto-snapshot',
        );
        _lastSnapshotText = body;
        _lastSnapshotTime = now;
      }
    }

    if (!mounted) return;
    setState(() {
      _isDirty = false;
      _isSaving = false;
    });
  }

  Future<void> _handleExit() async {
    if (_isExiting) return;
    _isExiting = true;
    _autoSaveTimer?.cancel();

    if (_hydrated && !_missing) {
      if (!_persisted && !_hasContent) {
        // Lazy blank draft: discard silently without creating any Drift row.
      } else if (_persisted && !_hasContent) {
        await _repo.deleteDraft(_draftId!);
      } else {
        await _enqueueSave();
      }
    }

    if (!mounted) return;
    context.pop();
  }

  void _replaceBodyWithUndo(TextEditingValue nextValue) {
    _pushUndoState(_bodyController.text);
    _redoStack.clear();
    _ignoreTextChanges = true;
    _bodyController.value = nextValue;
    _lastRecordedText = nextValue.text;
    _ignoreTextChanges = false;
    setState(() {
      _isDirty = true;
      _isSaving = _persisted || _hasContent;
    });
    _scheduleAutoSave();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    AppHaptics.selection();
    final previous = _undoStack.removeLast();
    _redoStack.add(_bodyController.text);
    _ignoreTextChanges = true;
    _bodyController.value = TextEditingValue(
      text: previous,
      selection: TextSelection.collapsed(offset: previous.length),
    );
    _lastRecordedText = previous;
    _ignoreTextChanges = false;
    setState(() {
      _isDirty = true;
      _isSaving = _persisted || previous.trim().isNotEmpty || _hasMedia;
    });
    _scheduleAutoSave();
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    AppHaptics.selection();
    final next = _redoStack.removeLast();
    _undoStack.add(_bodyController.text);
    _ignoreTextChanges = true;
    _bodyController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _lastRecordedText = next;
    _ignoreTextChanges = false;
    setState(() {
      _isDirty = true;
      _isSaving = _persisted || next.trim().isNotEmpty || _hasMedia;
    });
    _scheduleAutoSave();
  }

  void _applyBold() {
    AppHaptics.selection();
    final next = UnicodeFormatter.applyToSelection(
      _bodyController.value,
      UnicodeFormatter.toggleBold,
    );
    if (next.text != _bodyController.text) {
      _replaceBodyWithUndo(next);
    }
  }

  void _applyItalic() {
    AppHaptics.selection();
    final next = UnicodeFormatter.applyToSelection(
      _bodyController.value,
      UnicodeFormatter.toggleItalic,
    );
    if (next.text != _bodyController.text) {
      _replaceBodyWithUndo(next);
    }
  }

  void _applyBullets() {
    AppHaptics.selection();
    final next = UnicodeFormatter.toggleBulletList(_bodyController.value);
    _replaceBodyWithUndo(next);
  }

  void _cleanSpacing() {
    AppHaptics.selection();
    final cleaned = UnicodeFormatter.cleanSpacing(_bodyController.text);
    if (cleaned == _bodyController.text) {
      showFrostedSnackBar(
        context,
        message: 'Spacing is already clean.',
        icon: LucideIcons.circleCheck,
      );
      return;
    }
    _replaceBodyWithUndo(
      TextEditingValue(
        text: cleaned,
        selection: TextSelection.collapsed(offset: cleaned.length),
      ),
    );
    showFrostedSnackBar(
      context,
      message: 'Removed extra blank lines.',
      icon: LucideIcons.alignLeft,
    );
  }

  void _clearFormatting() {
    AppHaptics.selection();
    final stripped = UnicodeFormatter.stripFormatting(_bodyController.text);
    if (stripped == _bodyController.text) {
      showFrostedSnackBar(
        context,
        message: 'No Unicode styling found.',
        icon: LucideIcons.circleCheck,
      );
      return;
    }
    _replaceBodyWithUndo(
      TextEditingValue(
        text: stripped,
        selection: TextSelection.collapsed(offset: stripped.length),
      ),
    );
    showFrostedSnackBar(
      context,
      message: 'Restored plain accessible text.',
      icon: LucideIcons.removeFormatting,
    );
  }

  // --- Media Attachment Workflows (Photos OR PDF) ---

  void _showMediaSheet() {
    AppHaptics.selection();
    showLiquidGlassSheet<void>(
      context,
      maxHeightFactor: 0.45,
      builder: (sheetContext) {
        final tokens = sheetContext.liquid;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceMd,
            tokens.spaceSm,
            tokens.spaceMd,
            tokens.spaceMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Attach media', style: tokens.displayHeading(fontSize: 21)),
              const SizedBox(height: 4),
              Text(
                'LinkedIn supports up to 9 photos or 1 PDF document.',
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              SizedBox(height: tokens.spaceMd),
              _MenuRow(
                icon: LucideIcons.images,
                label: 'Add photos',
                subtitle: _mediaType == DraftMediaType.images
                    ? '${_mediaPaths.length} of $kMaxDraftPhotos attached'
                    : 'Choose up to 9 images',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _addPhotosFlow();
                },
              ),
              const SizedBox(height: 10),
              _MenuRow(
                icon: LucideIcons.fileText,
                label: 'Add PDF document',
                subtitle: _mediaType == DraftMediaType.pdf
                    ? 'Replace current document'
                    : 'Carousel preview rendered locally',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _addPdfFlow();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _confirmReplaceMedia({required String targetLabel}) async {
    final currentLabel = _mediaType == DraftMediaType.pdf
        ? 'the attached PDF document'
        : 'the attached photo${_mediaPaths.length == 1 ? '' : 's'}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = dialogContext.liquid;
        return AlertDialog(
          backgroundColor: tokens.elevated,
          title: Text('Replace with $targetLabel?'),
          content: Text(
            'LinkedIn posts hold either photos or a PDF. Continuing replaces $currentLabel.',
            style: Theme.of(dialogContext).textTheme.bodyMedium
                ?.copyWith(color: tokens.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Replace'),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _addPhotosFlow() async {
    if (_mediaType == DraftMediaType.pdf) {
      final replace = await _confirmReplaceMedia(targetLabel: 'photos');
      if (!replace || !mounted) return;
    }

    final remaining = _mediaType == DraftMediaType.images
        ? kMaxDraftPhotos - _mediaPaths.length
        : kMaxDraftPhotos;
    if (remaining <= 0) {
      showFrostedSnackBar(
        context,
        message: 'Maximum of $kMaxDraftPhotos photos reached.',
        icon: LucideIcons.info,
      );
      return;
    }

    final picked = await _mediaService.pickAndPersistImages(
      remainingSlots: remaining,
    );
    if (picked.isEmpty || !mounted) return;

    final oldPathsToDelete = _mediaType == DraftMediaType.pdf
        ? List<String>.from(_mediaPaths)
        : const <String>[];

    final nextPaths = _mediaType == DraftMediaType.images
        ? <String>[..._mediaPaths, ...picked]
        : picked;

    setState(() {
      _mediaType = DraftMediaType.images;
      _mediaPaths = nextPaths;
      _pdfTitle = null;
      _ignoreTextChanges = true;
      _pdfTitleController.clear();
      _ignoreTextChanges = false;
      _isDirty = true;
      _isSaving = true;
    });

    await _mediaService.deleteMediaFiles(oldPathsToDelete);
    await _flushSave();
    if (!mounted) return;
    AppHaptics.light();
  }

  Future<void> _removePhotoAt(int index) async {
    if (index < 0 || index >= _mediaPaths.length) return;
    final removedPath = _mediaPaths[index];
    final nextPaths = List<String>.from(_mediaPaths)..removeAt(index);

    setState(() {
      _mediaPaths = nextPaths;
      if (nextPaths.isEmpty) {
        _mediaType = DraftMediaType.none;
      }
      _isDirty = true;
      _isSaving = _persisted;
    });

    await _mediaService.deleteMediaFiles([removedPath]);
    await _flushSave();
  }

  Future<void> _addPdfFlow() async {
    if (_mediaType == DraftMediaType.images && _mediaPaths.isNotEmpty) {
      final replace = await _confirmReplaceMedia(targetLabel: 'PDF');
      if (!replace || !mounted) return;
    }

    final doc = await _mediaService.pickAndPersistPdf();
    if (doc == null || !mounted) return;

    final oldPathsToDelete = List<String>.from(_mediaPaths);

    setState(() {
      _mediaType = DraftMediaType.pdf;
      _mediaPaths = [doc.path];
      _pdfTitle = doc.title;
      _ignoreTextChanges = true;
      _pdfTitleController.text = doc.title;
      _ignoreTextChanges = false;
      _isDirty = true;
      _isSaving = true;
    });

    await _mediaService.deleteMediaFiles(oldPathsToDelete);
    await _flushSave();
    if (!mounted) return;
    AppHaptics.light();
  }

  Future<void> _removePdf() async {
    final oldPaths = List<String>.from(_mediaPaths);
    setState(() {
      _mediaType = DraftMediaType.none;
      _mediaPaths = const <String>[];
      _pdfTitle = null;
      _ignoreTextChanges = true;
      _pdfTitleController.clear();
      _ignoreTextChanges = false;
      _isDirty = true;
      _isSaving = _persisted;
    });

    await _mediaService.deleteMediaFiles(oldPaths);
    await _flushSave();
  }

  Future<void> _openHumanizer() async {
    await showHumanizerSheet(
      context,
      getCurrentText: () => _bodyController.text,
      onApplyCleaned: (HumanizeResult result) async {
        await _flushSave();
        if (_persisted && _draftId != null) {
          await _repo.saveVersionSnapshot(
            draftId: _draftId!,
            title: _deriveTitle(_bodyController.text),
            body: _bodyController.text,
            humanScore: result.beforeReport.overallScore,
            note: 'Before humanize',
          );
        }
        _replaceBodyWithUndo(
          TextEditingValue(
            text: result.cleanedText,
            selection: TextSelection.collapsed(
              offset: result.cleanedText.length,
            ),
          ),
        );
        await _flushSave(
          forceSnapshot: true,
          note: 'Humanized (${result.beforeRounded} -> ${result.afterRounded})',
        );
      },
      onUndoLastClean: (previousText) async {
        _replaceBodyWithUndo(
          TextEditingValue(
            text: previousText,
            selection: TextSelection.collapsed(offset: previousText.length),
          ),
        );
        await _flushSave();
      },
    );
  }

  Future<void> _openPreview() async {
    if (_persisted || _hasContent) {
      await _flushSave();
    }
    if (!mounted) return;
    await showLinkedInPreviewSheet(
      context,
      body: _bodyController.text,
      mediaType: _mediaType,
      mediaPaths: _mediaPaths,
      pdfTitle: _pdfTitle,
    );
  }

  Future<void> _openVersionHistory() async {
    if (!_persisted || _draftId == null) {
      showFrostedSnackBar(
        context,
        message: 'Start writing to save version snapshots.',
        icon: LucideIcons.history,
      );
      return;
    }
    await _flushSave();
    if (!mounted) return;
    await showVersionHistorySheet(
      context,
      draftId: _draftId!,
      onRestore: (version) async {
        final current = await _repo.getDraftById(_draftId!);
        if (current != null) {
          await _repo.restoreVersion(currentDraft: current, version: version);
        }
        _ignoreTextChanges = true;
        _bodyController.text = version.body;
        _lastRecordedText = version.body;
        _lastSnapshotText = version.body;
        _ignoreTextChanges = false;
        if (!mounted) return;
        setState(() {
          _isDirty = false;
          _isSaving = false;
        });
        showFrostedSnackBar(
          context,
          message: 'Restored "${version.note}".',
          icon: LucideIcons.rotateCcw,
        );
      },
    );
  }

  void _showStatusPicker() {
    showLiquidGlassSheet<void>(
      context,
      maxHeightFactor: 0.55,
      builder: (sheetContext) {
        final tokens = sheetContext.liquid;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceMd,
            tokens.spaceSm,
            tokens.spaceMd,
            tokens.spaceMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Post status', style: tokens.displayHeading(fontSize: 21)),
              SizedBox(height: tokens.spaceMd),
              for (final status in DraftStatus.values) ...[
                TonalCard(
                  level: _status == status
                      ? TonalSurfaceLevel.elevated
                      : TonalSurfaceLevel.secondary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    setState(() => _status = status);
                    if (_persisted) {
                      _flushSave();
                    }
                  },
                  child: Row(
                    children: [
                      Icon(
                        status.icon,
                        size: 17,
                        color: StudioColors.statusTone(status, tokens),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          status.label,
                          style: Theme.of(sheetContext).textTheme.titleSmall
                              ?.copyWith(color: tokens.textPrimary),
                        ),
                      ),
                      if (_status == status)
                        Icon(LucideIcons.check, size: 17, color: tokens.accent),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showMoreMenu() {
    showLiquidGlassSheet<void>(
      context,
      maxHeightFactor: 0.68,
      builder: (sheetContext) {
        final tokens = sheetContext.liquid;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceMd,
            tokens.spaceSm,
            tokens.spaceMd,
            tokens.spaceMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Draft options', style: tokens.displayHeading(fontSize: 21)),
              SizedBox(height: tokens.spaceMd),
              _MenuRow(
                icon: LucideIcons.history,
                label: 'Version history',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openVersionHistory();
                },
              ),
              const SizedBox(height: 8),
              _MenuRow(
                icon: _isPinned ? LucideIcons.pinOff : LucideIcons.pin,
                label: _isPinned ? 'Unpin draft' : 'Pin to Studio top',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  setState(() => _isPinned = !_isPinned);
                  if (_persisted) _flushSave();
                },
              ),
              const SizedBox(height: 8),
              _MenuRow(
                icon: LucideIcons.copy,
                label: 'Copy for LinkedIn',
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await Clipboard.setData(
                    ClipboardData(text: _bodyController.text),
                  );
                  if (!mounted) return;
                  showFrostedSnackBar(
                    context,
                    message: 'Copied post text to clipboard.',
                    icon: LucideIcons.copyCheck,
                  );
                },
              ),
              const SizedBox(height: 8),
              _MenuRow(
                icon: LucideIcons.share2,
                label: _hasMedia ? 'Share media & text' : 'Share via OS sheet',
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final text = _bodyController.text;
                  if (_hasMedia) {
                    final xFiles = _mediaPaths
                        .where((p) => File(p).existsSync())
                        .map((p) => XFile(p))
                        .toList(growable: false);
                    await SharePlus.instance.share(
                      ShareParams(
                        files: xFiles.isNotEmpty ? xFiles : null,
                        text: text.trim().isNotEmpty ? text : null,
                      ),
                    );
                  } else if (text.trim().isNotEmpty) {
                    await SharePlus.instance.share(ShareParams(text: text));
                  }
                },
              ),
              if (_persisted) ...[
                const SizedBox(height: 8),
                _MenuRow(
                  icon: LucideIcons.trash2,
                  label: 'Delete draft',
                  destructive: true,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _confirmDelete();
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = dialogContext.liquid;
        return AlertDialog(
          backgroundColor: tokens.elevated,
          title: const Text('Delete draft?'),
          content: Text(
            'This removes the draft, media attachments, and snapshot history from this device.',
            style: Theme.of(dialogContext).textTheme.bodyMedium
                ?.copyWith(color: tokens.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted || _draftId == null) return;
    _isExiting = true;
    _autoSaveTimer?.cancel();
    _isDirty = false;
    await ref.read(studioControllerProvider.notifier).deleteDraft(_draftId!);
    if (!mounted) return;
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    if (!_hydrated) {
      return Scaffold(
        backgroundColor: tokens.canvas,
        body: Center(child: CircularProgressIndicator(color: tokens.accent)),
      );
    }

    if (_missing) {
      return Scaffold(
        backgroundColor: tokens.canvas,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(tokens.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FrostedPill(
                  padding: const EdgeInsets.all(10),
                  onTap: () => context.pop(),
                  child: Icon(
                    LucideIcons.arrowLeft,
                    size: 18,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Draft not found',
                  style: tokens.displayHeading(fontSize: 26),
                ),
                const SizedBox(height: 8),
                Text(
                  'This draft may have been deleted from local storage.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bodyText = _bodyController.text;
    final metrics = measureLinkedInText(bodyText);
    final detector = ref.watch(humanScoreDetectorProvider).value;
    final report = detector?.score(bodyText);

    final editorBodyStyle = Theme.of(context).textTheme.bodyLarge!
        .copyWith(fontSize: 16, height: 1.52, color: tokens.textPrimary);
    final feedMeasureStyle = TextStyle(
      fontFamily: 'sans-serif',
      fontSize: 14,
      height: 1.42,
      color: tokens.textPrimary,
    );
    final accessibilityWarnings = AccessibilityLinter.inspect(
      bodyText,
      feedStyle: feedMeasureStyle,
      textScaler: MediaQuery.textScalerOf(context),
    );

    final writingSurface = tokens.brightness == Brightness.dark
        ? tokens.canvas
        : tokens.elevated;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleExit();
        }
      },
      child: Scaffold(
        backgroundColor: writingSurface,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(
            children: [
              // Spacious top bar — guaranteed room so "Saved" never clips at 360px.
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    _SolidCircleIconButton(
                      icon: LucideIcons.arrowLeft,
                      tooltip: 'Back',
                      onTap: _handleExit,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _TopMetaPill(
                                icon: _status.icon,
                                label: _status.label,
                                tint: StudioColors.statusTone(_status, tokens),
                                onTap: _showStatusPicker,
                              ),
                              if (_persisted) ...[
                                const SizedBox(width: 6),
                                Text(
                                  _isSaving ? 'Saving...' : 'Saved',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        fontSize: 11.5,
                                        color: tokens.textSecondary.withValues(
                                          alpha: 0.78,
                                        ),
                                      ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () {
                        AppHaptics.selection();
                        _openPreview();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.secondary,
                          borderRadius: BorderRadius.circular(
                            tokens.radiusPill,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.smartphone,
                              size: 13,
                              color: tokens.textPrimary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Preview',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    fontSize: 12,
                                    color: tokens.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _SolidCircleIconButton(
                      icon: LucideIcons.ellipsisVertical,
                      tooltip: 'More',
                      onTap: _showMoreMenu,
                    ),
                  ],
                ),
              ),

              // Solid distraction-free writing canvas + attached media
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    tokens.spaceMd + 2,
                    tokens.spaceSm,
                    tokens.spaceMd + 2,
                    tokens.spaceLg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _bodyController,
                        maxLines: null,
                        minLines: _hasMedia ? 6 : 12,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: editorBodyStyle,
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          hintText: 'Start writing your post...',
                          hintStyle: editorBodyStyle.copyWith(
                            color: tokens.textSecondary.withValues(alpha: 0.52),
                          ),
                          border: InputBorder.none,
                        ),
                      ),

                      // Real Photo thumbnail strip (up to 9 images)
                      if (_mediaType == DraftMediaType.images &&
                          _mediaPaths.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        _PhotoAttachmentStrip(
                          paths: _mediaPaths,
                          onRemoveAt: _removePhotoAt,
                          onAddMore: _addPhotosFlow,
                        ),
                      ],

                      // Real PDF document attachment card
                      if (_mediaType == DraftMediaType.pdf &&
                          _mediaPaths.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        _PdfAttachmentCard(
                          pdfPath: _mediaPaths.first,
                          titleController: _pdfTitleController,
                          onReplace: _addPdfFlow,
                          onRemove: _removePdf,
                        ),
                      ],

                      if (report != null &&
                          report.unresolvedPlaceholders.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        TonalCard(
                          level: TonalSurfaceLevel.secondary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          borderRadius: tokens.radiusSmall + 2,
                          onTap: _openHumanizer,
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.braces,
                                size: 15,
                                color: StudioColors.scoreTone(65, tokens),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${report.unresolvedPlaceholders.length} placeholder${report.unresolvedPlaceholders.length == 1 ? '' : 's'} left to fill in',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: tokens.textPrimary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                              Text(
                                'Review',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: tokens.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (accessibilityWarnings.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        for (final warning in accessibilityWarnings) ...[
                          _AccessibilityHintCard(
                            warning: warning,
                            onFix: () {
                              if (warning.kind ==
                                  AccessibilityWarningKind.unicodeStyling) {
                                _clearFormatting();
                              } else {
                                _cleanSpacing();
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ],
                  ),
                ),
              ),

              // Fixed floating Liquid Glass utility bar above keyboard
              Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceMd - 4,
                  4,
                  tokens.spaceMd - 4,
                  tokens.spaceSm,
                ),
                child: FrostedPill(
                  borderRadius: tokens.radiusLarge,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _CharCounterBadge(metrics: metrics),
                                  const SizedBox(width: 8),
                                  _MediaPillButton(
                                    count: _hasMedia ? _mediaPaths.length : 0,
                                    isPdf: _mediaType == DraftMediaType.pdf,
                                    onTap: _showMediaSheet,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (report != null && metrics.wordCount >= 20)
                            _HumanScorePill(
                              report: report,
                              onTap: _openHumanizer,
                            )
                          else
                            _HumanScorePlaceholderPill(onTap: _openHumanizer),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 36,
                        width: double.infinity,
                        child: Center(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _ToolbarIconButton(
                                  icon: LucideIcons.undo2,
                                  tooltip: 'Undo',
                                  enabled: _undoStack.isNotEmpty,
                                  onTap: _undo,
                                ),
                                _ToolbarIconButton(
                                  icon: LucideIcons.redo2,
                                  tooltip: 'Redo',
                                  enabled: _redoStack.isNotEmpty,
                                  onTap: _redo,
                                ),
                                _ToolbarDivider(color: tokens.textSecondary),
                                _ToolbarIconButton(
                                  icon: LucideIcons.bold,
                                  tooltip: 'Unicode bold',
                                  onTap: _applyBold,
                                ),
                                _ToolbarIconButton(
                                  icon: LucideIcons.italic,
                                  tooltip: 'Unicode italic',
                                  onTap: _applyItalic,
                                ),
                                _ToolbarIconButton(
                                  icon: LucideIcons.list,
                                  tooltip: 'Bullet list',
                                  onTap: _applyBullets,
                                ),
                                _ToolbarIconButton(
                                  icon: LucideIcons.alignLeft,
                                  tooltip: 'Clean spacing',
                                  onTap: _cleanSpacing,
                                ),
                                _ToolbarIconButton(
                                  icon: LucideIcons.removeFormatting,
                                  tooltip: 'Clear formatting',
                                  onTap: _clearFormatting,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoAttachmentStrip extends StatelessWidget {
  const _PhotoAttachmentStrip({
    required this.paths,
    required this.onRemoveAt,
    required this.onAddMore,
  });

  final List<String> paths;
  final ValueChanged<int> onRemoveAt;
  final VoidCallback onAddMore;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final canAddMore = paths.length < kMaxDraftPhotos;

    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: paths.length + (canAddMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == paths.length) {
            return GestureDetector(
              onTap: onAddMore,
              child: SizedBox(
                width: 84,
                height: 84,
                child: CustomPaint(
                  painter: _DashedBorderPainter(
                    color: tokens.textSecondary.withValues(alpha: 0.45),
                    radius: tokens.radiusSmall + 2,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.plus,
                          size: 18,
                          color: tokens.textSecondary,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Add',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 11,
                                color: tokens.textSecondary,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          final file = File(paths[index]);
          return SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(tokens.radiusSmall + 2),
                  child: file.existsSync()
                      ? Image.file(
                          file,
                          fit: BoxFit.cover,
                          cacheWidth: 256,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: tokens.secondary,
                            child: Icon(
                              LucideIcons.imageOff,
                              size: 20,
                              color: tokens.textSecondary,
                            ),
                          ),
                        )
                      : ColoredBox(
                          color: tokens.secondary,
                          child: Icon(
                            LucideIcons.imageOff,
                            size: 20,
                            color: tokens.textSecondary,
                          ),
                        ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: () => onRemoveAt(index),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.x,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 5.0;
      const gap = 4.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

class _PdfAttachmentCard extends ConsumerWidget {
  const _PdfAttachmentCard({
    required this.pdfPath,
    required this.titleController,
    required this.onReplace,
    required this.onRemove,
  });

  final String pdfPath;
  final TextEditingController titleController;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final summaryAsync = ref.watch(pdfSummaryProvider(pdfPath));
    final summary = summaryAsync.value;
    final pageCount = summary?.pageCount ?? 0;

    return TonalCard(
      level: TonalSurfaceLevel.secondary,
      padding: const EdgeInsets.all(12),
      borderRadius: tokens.radiusMedium - 2,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(tokens.radiusSmall - 2),
            child: Container(
              width: 60,
              height: 76,
              color: tokens.elevated,
              child: summary?.coverPng != null
                  ? Image.memory(
                      summary!.coverPng!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : summaryAsync.isLoading
                  ? const Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 1.8),
                      ),
                    )
                  : Center(
                      child: Icon(
                        LucideIcons.fileText,
                        size: 22,
                        color: tokens.accent,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleController,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 2),
                    hintText: 'Document title',
                    hintStyle: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: tokens.textSecondary),
                    border: InputBorder.none,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  pageCount > 0
                      ? '$pageCount page${pageCount == 1 ? '' : 's'} · PDF carousel'
                      : 'PDF document',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: tokens.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    GestureDetector(
                      onTap: onReplace,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.elevated,
                          borderRadius: BorderRadius.circular(
                            tokens.radiusPill,
                          ),
                        ),
                        child: Text(
                          'Replace',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 11,
                                color: tokens.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: onRemove,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.elevated,
                          borderRadius: BorderRadius.circular(
                            tokens.radiusPill,
                          ),
                        ),
                        child: Text(
                          'Remove',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 11,
                                color: const Color(0xFFE5484D),
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaPillButton extends StatelessWidget {
  const _MediaPillButton({
    required this.count,
    required this.isPdf,
    required this.onTap,
  });

  final int count;
  final bool isPdf;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final active = count > 0;
    final label = !active
        ? 'Media'
        : (isPdf ? 'PDF' : '$count photo${count == 1 ? '' : 's'}');

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active ? tokens.accentSoft : tokens.secondary,
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isPdf && active ? LucideIcons.fileText : LucideIcons.imagePlus,
              size: 13,
              color: active ? tokens.accentActiveFg : tokens.textPrimary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: active ? tokens.accentActiveFg : tokens.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CharCounterBadge extends StatelessWidget {
  const _CharCounterBadge({required this.metrics});

  final LinkedInCharCount metrics;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final toneColor = switch (metrics.tone) {
      CharLimitTone.normal => tokens.textPrimary,
      CharLimitTone.warning => StudioColors.scoreTone(65, tokens),
      CharLimitTone.critical => StudioColors.scoreTone(30, tokens),
    };

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '${metrics.totalUnits}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: toneColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(
            text: '/3,000',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 11,
              color: tokens.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _HumanScorePill extends StatelessWidget {
  const _HumanScorePill({required this.report, required this.onTap});

  final HumanScoreReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final tone = StudioColors.scoreTone(report.overallScore, tokens);

    return GestureDetector(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              '${report.verdict.label} ${report.roundedScore}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: tone,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HumanScorePlaceholderPill extends StatelessWidget {
  const _HumanScorePlaceholderPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    return GestureDetector(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: tokens.secondary,
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        child: Text(
          'Check',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _AccessibilityHintCard extends StatelessWidget {
  const _AccessibilityHintCard({required this.warning, required this.onFix});

  final AccessibilityWarning warning;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final tone = StudioColors.scoreTone(65, tokens);

    return TonalCard(
      level: TonalSurfaceLevel.secondary,
      borderRadius: tokens.radiusSmall + 2,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(LucideIcons.info, size: 15, color: tone),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  warning.title,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontSize: 12.5, color: tokens.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  warning.message,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: onFix,
            child: Text(
              warning.kind == AccessibilityWarningKind.unicodeStyling
                  ? 'Clear'
                  : 'Tidy',
            ),
          ),
        ],
      ),
    );
  }
}

class _SolidCircleIconButton extends StatelessWidget {
  const _SolidCircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: tokens.secondary,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            AppHaptics.selection();
            onTap();
          },
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 17, color: tokens.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _TopMetaPill extends StatelessWidget {
  const _TopMetaPill({
    required this.label,
    required this.tint,
    required this.onTap,
    this.icon,
  });

  final IconData? icon;
  final String label;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return GestureDetector(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: tokens.secondary,
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: tint),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              LucideIcons.chevronDown,
              size: 12,
              color: tokens.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final color = !enabled
        ? tokens.textSecondary.withValues(alpha: 0.35)
        : tokens.textPrimary;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(tokens.radiusSmall),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 36,
          height: 34,
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 16,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: color.withValues(alpha: 0.2),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final fg = destructive ? const Color(0xFFE5484D) : tokens.textPrimary;

    return TonalCard(
      level: TonalSurfaceLevel.secondary,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: fg),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
