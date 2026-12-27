import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/liquid_tokens.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/frosted_snackbar.dart';
import '../../../../core/widgets/tonal_card.dart';
import '../../domain/ai_models.dart';
import '../../viewmodel/ai_engine_providers.dart';
import 'ai_status_pills.dart';

/// Opens the compact frosted modal bottom sheet to add or edit an AI key.
Future<void> showAiKeyEditorSheet(
  BuildContext context, {
  AiProviderKey? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    elevation: 0,
    builder: (_) => _AiKeyEditorSheet(existing: existing),
  );
}

class _AiKeyEditorSheet extends ConsumerStatefulWidget {
  const _AiKeyEditorSheet({this.existing});

  final AiProviderKey? existing;

  @override
  ConsumerState<_AiKeyEditorSheet> createState() => _AiKeyEditorSheetState();
}

class _AiKeyEditorSheetState extends ConsumerState<_AiKeyEditorSheet> {
  late AiProvider _provider;
  late AiRoutingPreference _routingPreference;
  late bool _isEnabled;
  late bool _autoSelectModel;
  late bool _useCustomModelId;
  late bool _useCustomServer;
  late List<AiDiscoveredModel> _discoveredModels;
  late AiKeyTier _detectedTier;
  late bool _supportsAudio;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _labelController;
  late final TextEditingController _modelOverrideController;
  late final TextEditingController _baseUrlController;

  bool _obscureKey = true;
  bool _showAdvanced = false;
  bool _isTesting = false;
  bool _isSaving = false;
  String? _validationError;
  AiHealthCheckResult? _testResult;
  CancelToken? _activeTestCancel;

  bool get _isEditing => widget.existing != null;

  bool get _isLocalTarget =>
      _useCustomServer && isLocalEndpointUrl(_baseUrlController.text);

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _provider = existing?.provider ?? AiProvider.gemini;
    _routingPreference =
        existing?.routingPreference ?? AiRoutingPreference.autoBest;
    _isEnabled = existing?.isEnabled ?? true;
    _discoveredModels = existing?.discoveredModels ?? const [];
    _detectedTier = existing?.detectedTier ?? AiKeyTier.unknown;
    _supportsAudio = existing?.supportsAudioTranscription ?? false;
    _useCustomServer = existing?.hasCustomEndpoint ?? false;
    _apiKeyController = TextEditingController();
    _labelController = TextEditingController(text: existing?.label ?? '');

    final savedOverride = existing?.preferredModelOverride?.trim() ?? '';
    final hasOverride =
        existing != null &&
        !existing.autoSelectModel &&
        savedOverride.isNotEmpty;
    _autoSelectModel = !hasOverride;
    _modelOverrideController = TextEditingController(
      text: hasOverride ? savedOverride : '',
    );
    _useCustomModelId =
        hasOverride &&
        !_discoveredModels.any((m) => m.modelId == savedOverride);

    _baseUrlController = TextEditingController(
      text: existing?.customBaseUrl ?? '',
    );
  }

  @override
  void dispose() {
    _activeTestCancel?.cancel('sheet_closed');
    _apiKeyController.dispose();
    _labelController.dispose();
    _modelOverrideController.dispose();
    _baseUrlController.dispose();
    super.dispose();
  }

  String get _advancedSummary {
    final override = _modelOverrideController.text.trim();
    if (!_autoSelectModel && override.isNotEmpty) {
      return override;
    }
    if (_useCustomModelId) return 'Custom ID';
    return _routingPreference.label;
  }

  void _selectProvider(AiProvider provider) {
    if (_provider == provider) return;
    AppHaptics.selection();
    setState(() {
      _provider = provider;
      _discoveredModels = const [];
      _detectedTier = AiKeyTier.unknown;
      _modelOverrideController.clear();
      _autoSelectModel = true;
      _useCustomModelId = false;
      _testResult = null;
      _validationError = null;
    });
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final pasted = data?.text?.trim() ?? '';
    if (pasted.isEmpty) {
      setState(() => _validationError = 'Clipboard is empty.');
      return;
    }
    AppHaptics.selection();
    setState(() {
      _apiKeyController.text = pasted;
      _validationError = null;
      _testResult = null;
    });
  }

  Future<void> _runTestPing({bool refreshOnly = false}) async {
    final typedKey = _apiKeyController.text.trim();
    final baseUrl = _useCustomServer ? _baseUrlController.text.trim() : '';
    final isLocal = baseUrl.isNotEmpty && isLocalEndpointUrl(baseUrl);
    final override = _autoSelectModel
        ? null
        : _modelOverrideController.text.trim();

    if (!_isEditing && !isLocal && typedKey.length < 8) {
      setState(
        () => _validationError =
            'Paste a valid API key (or enable a local server under Advanced).',
      );
      return;
    }
    if (_isEditing && typedKey.isNotEmpty && typedKey.length < 8 && !isLocal) {
      setState(
        () =>
            _validationError = 'Replacement key must be at least 8 characters.',
      );
      return;
    }

    _activeTestCancel?.cancel();
    final cancelToken = CancelToken();
    _activeTestCancel = cancelToken;

    setState(() {
      _isTesting = true;
      _validationError = null;
      _testResult = null;
    });

    final controller = ref.read(aiEngineControllerProvider.notifier);
    final AiHealthCheckResult result;
    if (typedKey.isNotEmpty || (baseUrl.isNotEmpty && !_isEditing)) {
      result = await controller.testDraftKey(
        provider: _provider,
        rawApiKey: typedKey,
        modelId: override?.isNotEmpty == true ? override : null,
        customBaseUrl: baseUrl.isNotEmpty ? baseUrl : null,
        cancelToken: cancelToken,
      );
    } else if (_isEditing) {
      result = await controller.testSavedKey(widget.existing!.id);
    } else {
      result = await controller.testDraftKey(
        provider: _provider,
        rawApiKey: typedKey,
        customBaseUrl: baseUrl.isNotEmpty ? baseUrl : null,
        cancelToken: cancelToken,
      );
    }

    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _testResult = result;
      if (result.success) {
        if (result.discoveredModels.isNotEmpty) {
          _discoveredModels = result.discoveredModels;
        }
        if (result.detectedTier != null) {
          _detectedTier = result.detectedTier!;
        }
        _supportsAudio = result.supportsAudioTranscription;
      }
    });
    if (result.success) {
      AppHaptics.light();
      if (refreshOnly) {
        showFrostedSnackBar(
          context,
          message: 'Models refreshed.',
          icon: LucideIcons.circleCheck,
        );
      }
    }
  }

  Future<void> _save() async {
    final rawKey = _apiKeyController.text.trim();
    final baseUrl = _useCustomServer ? _baseUrlController.text.trim() : '';
    final hasCustom = baseUrl.isNotEmpty;
    final isLocal = hasCustom && isLocalEndpointUrl(baseUrl);
    final label = _labelController.text.trim();
    final overrideText = _modelOverrideController.text.trim();
    final pinOverride = !_autoSelectModel && overrideText.isNotEmpty;

    if (!_isEditing && !isLocal && rawKey.length < 8) {
      setState(
        () => _validationError =
            'Paste a valid API key (or enable a local server under Advanced).',
      );
      return;
    }
    if (_isEditing && rawKey.isNotEmpty && rawKey.length < 8 && !isLocal) {
      setState(
        () =>
            _validationError = 'Replacement key must be at least 8 characters.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _validationError = null;
    });

    try {
      var discovered = _discoveredModels;
      var tier = _detectedTier;
      var supportsAudio = _supportsAudio;
      DateTime? syncedAt;
      String? modelId = pinOverride ? overrideText : null;

      // Auto-discover models & detect Paid/Free tier on save if not yet synced.
      if (discovered.isEmpty && (rawKey.isNotEmpty || isLocal)) {
        final discovery = await ref
            .read(aiEngineControllerProvider.notifier)
            .testDraftKey(
              provider: _provider,
              rawApiKey: rawKey,
              modelId: modelId,
              customBaseUrl: hasCustom ? baseUrl : null,
            );
        if (discovery.success) {
          discovered = discovery.discoveredModels;
          tier = discovery.detectedTier ?? tier;
          supportsAudio = discovery.supportsAudioTranscription;
          syncedAt = discovery.checkedAt;
          modelId ??= discovery.modelId;
        } else if (isLocal) {
          tier = AiKeyTier.local;
        }
      }

      if (!mounted) return;
      final controller = ref.read(aiEngineControllerProvider.notifier);
      if (_isEditing) {
        await controller.updateKey(
          id: widget.existing!.id,
          provider: _provider,
          label: label.isEmpty ? widget.existing!.label : label,
          modelId: modelId,
          isEnabled: _isEnabled,
          replacementRawApiKey: rawKey.isEmpty ? null : rawKey,
          routingPreference: _routingPreference,
          autoSelectModel: !pinOverride,
          preferredModelOverride: pinOverride ? overrideText : null,
          clearPreferredModelOverride: !pinOverride,
          customBaseUrl: hasCustom ? baseUrl : null,
          clearCustomBaseUrl: !hasCustom,
          discoveredModels: discovered.isNotEmpty ? discovered : null,
          detectedTier: tier != AiKeyTier.unknown ? tier : null,
          supportsAudioTranscription: supportsAudio,
          lastSyncedAt: syncedAt,
        );
      } else {
        await controller.addKey(
          provider: _provider,
          rawApiKey: rawKey,
          modelId: modelId,
          label: label.isEmpty ? null : label,
          routingPreference: _routingPreference,
          autoSelectModel: !pinOverride,
          preferredModelOverride: pinOverride ? overrideText : null,
          customBaseUrl: hasCustom ? baseUrl : null,
          discoveredModels: discovered,
          detectedTier: tier != AiKeyTier.unknown
              ? tier
              : (isLocal ? AiKeyTier.local : null),
          supportsAudioTranscription: supportsAudio,
          lastSyncedAt: syncedAt,
        );
      }

      if (!mounted) return;
      AppHaptics.light();
      Navigator.of(context).pop();
      showFrostedSnackBar(
        context,
        message: _isEditing ? 'Key updated.' : 'Key saved on this device.',
        icon: LucideIcons.shieldCheck,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _validationError = 'Could not save this key. Please try again.';
      });
    }
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existing;
    if (existing == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = dialogContext.liquid;
        return AlertDialog(
          backgroundColor: tokens.elevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.radiusLarge),
            side: tokens.cardBorder.a > 0
                ? BorderSide(color: tokens.cardBorder, width: 1)
                : BorderSide.none,
          ),
          title: Text(
            'Remove key?',
            style: Theme.of(dialogContext).textTheme.titleLarge,
          ),
          content: Text(
            'Removes "${existing.label}" (${existing.maskedDisplay}) from this device.',
            style: Theme.of(dialogContext).textTheme.bodyMedium
                ?.copyWith(color: tokens.textSecondary, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: tokens.textSecondary),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await ref.read(aiEngineControllerProvider.notifier).deleteKey(existing.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    showFrostedSnackBar(
      context,
      message: 'Key removed from this device.',
      icon: LucideIcons.trash2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final radius = BorderRadius.vertical(
      top: Radius.circular(tokens.radiusLarge),
    );

    // Subtle frosted glass strictly on the fixed modal sheet shell (outside scroll).
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: BoxDecoration(
                color: tokens.elevated.withValues(alpha: isDark ? 0.91 : 0.95),
                borderRadius: radius,
                border: isDark
                    ? Border(
                        top: BorderSide(color: tokens.chromeBorder, width: 1),
                      )
                    : null,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    Container(
                      width: 34,
                      height: 4,
                      decoration: BoxDecoration(
                        color: tokens.textSecondary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(tokens.radiusPill),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        tokens.spaceMd,
                        10,
                        tokens.spaceMd,
                        6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _isEditing ? 'Edit API key' : 'Add API key',
                              style: tokens.displayHeading(fontSize: 20),
                            ),
                          ),
                          if (_isEditing)
                            SizedBox(
                              height: 28,
                              child: Transform.scale(
                                scale: 0.80,
                                child: Switch(
                                  value: _isEnabled,
                                  activeThumbColor: tokens.onAccent,
                                  activeTrackColor: tokens.accent,
                                  inactiveThumbColor: isDark
                                      ? const Color(0xFFD4D0C8)
                                      : const Color(0xFFFFFFFF),
                                  inactiveTrackColor: isDark
                                      ? const Color(0xFF33302C)
                                      : const Color(0xFFD8D3C9),
                                  trackOutlineColor: WidgetStateProperty.all(
                                    Colors.transparent,
                                  ),
                                  onChanged: (value) =>
                                      setState(() => _isEnabled = value),
                                ),
                              ),
                            ),
                          const SizedBox(width: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(
                              tokens.radiusPill,
                            ),
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: tokens.secondary,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                LucideIcons.x,
                                size: 15,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          tokens.spaceMd,
                          4,
                          tokens.spaceMd,
                          14,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PROVIDER',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: tokens.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final provider
                                    in AiProvider.freeFirstOrder)
                                  _ProviderPill(
                                    provider: provider,
                                    selected: _provider == provider,
                                    onTap: () => _selectProvider(provider),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Text(
                              _provider.helperLine,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontSize: 11.5, height: 1.3),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Text(
                                  'API key',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                if (_isEditing)
                                  Text(
                                    'Saved ${widget.existing!.maskedDisplay}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: tokens.textSecondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            TextField(
                              controller: _apiKeyController,
                              obscureText: _obscureKey,
                              enableSuggestions: false,
                              autocorrect: false,
                              onChanged: (_) => setState(() {
                                _validationError = null;
                                _testResult = null;
                              }),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                color: tokens.textPrimary,
                              ),
                              decoration: _compactInputDecoration(
                                tokens,
                                hint: _isEditing
                                    ? 'Paste new key to replace'
                                    : (_isLocalTarget
                                          ? 'Optional for local server'
                                          : 'Paste ${_provider.keyHint}'),
                                suffix: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Paste key',
                                      icon: Icon(
                                        LucideIcons.clipboardPaste,
                                        size: 16,
                                        color: tokens.textSecondary,
                                      ),
                                      onPressed: _pasteFromClipboard,
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: _obscureKey
                                          ? 'Show key'
                                          : 'Hide key',
                                      icon: Icon(
                                        _obscureKey
                                            ? LucideIcons.eye
                                            : LucideIcons.eyeOff,
                                        size: 16,
                                        color: tokens.textSecondary,
                                      ),
                                      onPressed: () => setState(
                                        () => _obscureKey = !_obscureKey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Label (optional)',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            TextField(
                              controller: _labelController,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                color: tokens.textPrimary,
                              ),
                              decoration: _compactInputDecoration(
                                tokens,
                                hint: '${_provider.displayName} Main',
                              ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                AppHaptics.selection();
                                setState(() => _showAdvanced = !_showAdvanced);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Model: $_advancedSummary',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: tokens.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Advanced',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: tokens.accentActiveFg,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      _showAdvanced
                                          ? LucideIcons.chevronUp
                                          : LucideIcons.chevronDown,
                                      size: 14,
                                      color: tokens.accentActiveFg,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_showAdvanced) ...[
                              const SizedBox(height: 6),
                              _buildAdvancedSection(tokens, isDark),
                            ],
                            if (_validationError != null) ...[
                              const SizedBox(height: 8),
                              _InlineFeedbackBanner(
                                success: false,
                                message: _validationError!,
                              ),
                            ],
                            if (_testResult != null) ...[
                              const SizedBox(height: 8),
                              _InlineFeedbackBanner(
                                success: _testResult!.success,
                                message: _testResult!.message,
                                latencyMs: _testResult!.latencyMs,
                              ),
                            ],
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _isTesting || _isSaving
                                        ? null
                                        : _runTestPing,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: tokens.textPrimary,
                                      backgroundColor: tokens.secondary,
                                      side: isDark
                                          ? BorderSide(
                                              color: tokens.cardBorder,
                                              width: 1,
                                            )
                                          : BorderSide.none,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          tokens.radiusPill,
                                        ),
                                      ),
                                    ),
                                    icon: _isTesting
                                        ? SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 1.8,
                                              color: tokens.accent,
                                            ),
                                          )
                                        : Icon(
                                            LucideIcons.zap,
                                            size: 15,
                                            color: tokens.accent,
                                          ),
                                    label: Text(
                                      _isTesting ? 'Checking...' : 'Test key',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13.5),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: _isSaving || _isTesting
                                        ? null
                                        : _save,
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 10,
                                      ),
                                    ),
                                    child: _isSaving
                                        ? SizedBox(
                                            width: 15,
                                            height: 15,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: tokens.onAccent,
                                            ),
                                          )
                                        : Text(
                                            _isEditing
                                                ? 'Save changes'
                                                : 'Save key',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                            if (_isEditing) ...[
                              const SizedBox(height: 6),
                              Center(
                                child: TextButton.icon(
                                  onPressed: _isSaving ? null : _confirmDelete,
                                  icon: Icon(
                                    LucideIcons.trash2,
                                    size: 14,
                                    color: isDark
                                        ? const Color(0xFFF87171)
                                        : const Color(0xFFB91C1C),
                                  ),
                                  label: Text(
                                    'Remove key',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: isDark
                                          ? const Color(0xFFF87171)
                                          : const Color(0xFFB91C1C),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdvancedSection(LiquidTokens tokens, bool isDark) {
    final modeCaption = _routingPreference == AiRoutingPreference.autoBest
        ? 'Automatically picks the best model for each task.'
        : 'Strictly uses \$0 free models — never spends paid credits.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: tokens.secondary.withValues(alpha: isDark ? 0.55 : 0.72),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ModeSegment(
                label: 'Smart Auto',
                selected: _routingPreference == AiRoutingPreference.autoBest,
                onTap: () => setState(
                  () => _routingPreference = AiRoutingPreference.autoBest,
                ),
              ),
              const SizedBox(width: 6),
              _ModeSegment(
                label: 'Free models only',
                selected: _routingPreference == AiRoutingPreference.freeOnly,
                onTap: () => setState(
                  () => _routingPreference = AiRoutingPreference.freeOnly,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            modeCaption,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 11.5,
              height: 1.3,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 11),
          Text(
            'Preferred model',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _ModelChoiceChip(
                label: 'Automatic (Recommended)',
                selected: _autoSelectModel && !_useCustomModelId,
                onSelected: () {
                  AppHaptics.selection();
                  setState(() {
                    _autoSelectModel = true;
                    _useCustomModelId = false;
                    _modelOverrideController.clear();
                  });
                },
              ),
              for (final model in _discoveredModels.take(10))
                _ModelChoiceChip(
                  label: model.modelId,
                  selected:
                      !_autoSelectModel &&
                      !_useCustomModelId &&
                      _modelOverrideController.text.trim() == model.modelId,
                  onSelected: () {
                    AppHaptics.selection();
                    setState(() {
                      _autoSelectModel = false;
                      _useCustomModelId = false;
                      _modelOverrideController.text = model.modelId;
                    });
                  },
                ),
              _ModelChoiceChip(
                label: 'Custom ID',
                selected: _useCustomModelId,
                onSelected: () {
                  AppHaptics.selection();
                  setState(() {
                    _autoSelectModel = false;
                    _useCustomModelId = true;
                  });
                },
              ),
            ],
          ),
          if (_discoveredModels.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Test key to discover available models.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                height: 1.3,
                color: tokens.textSecondary,
              ),
            ),
          ],
          if (_useCustomModelId) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _modelOverrideController,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: tokens.textPrimary,
              ),
              decoration: _compactInputDecoration(
                tokens,
                hint: 'Enter model ID',
                fillOverride: tokens.elevated,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Use custom or local server',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              SizedBox(
                height: 28,
                child: Transform.scale(
                  scale: 0.78,
                  alignment: Alignment.centerRight,
                  child: Switch(
                    value: _useCustomServer,
                    activeThumbColor: tokens.onAccent,
                    activeTrackColor: tokens.accent,
                    inactiveThumbColor: isDark
                        ? const Color(0xFFD4D0C8)
                        : const Color(0xFFFFFFFF),
                    inactiveTrackColor: isDark
                        ? const Color(0xFF33302C)
                        : const Color(0xFFD8D3C9),
                    trackOutlineColor: WidgetStateProperty.all(
                      Colors.transparent,
                    ),
                    onChanged: (value) {
                      AppHaptics.selection();
                      setState(() {
                        _useCustomServer = value;
                        _validationError = null;
                        _testResult = null;
                      });
                    },
                  ),
                ),
              ),
            ],
          ),
          if (_useCustomServer) ...[
            const SizedBox(height: 6),
            TextField(
              controller: _baseUrlController,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: tokens.textPrimary,
              ),
              decoration: _compactInputDecoration(
                tokens,
                hint: 'http://192.168.1.5:11434/v1',
                fillOverride: tokens.elevated,
              ),
            ),
          ],
          if (_isEditing) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
              ),
              onPressed: _isTesting
                  ? null
                  : () => _runTestPing(refreshOnly: true),
              icon: Icon(
                LucideIcons.refreshCw,
                size: 13,
                color: tokens.accentActiveFg,
              ),
              label: Text(
                'Refresh models',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.accentActiveFg,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _compactInputDecoration(
    LiquidTokens tokens, {
    required String hint,
    Widget? suffix,
    Color? fillOverride,
  }) {
    final isDark = tokens.brightness == Brightness.dark;
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: TextStyle(color: tokens.textSecondary, fontSize: 13),
      filled: true,
      fillColor: fillOverride ?? tokens.secondary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      suffixIcon: suffix,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: isDark
            ? BorderSide(color: tokens.cardBorder, width: 1)
            : BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: isDark
            ? BorderSide(color: tokens.cardBorder, width: 1)
            : BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: tokens.accent, width: 1.3),
      ),
    );
  }
}

class _ProviderPill extends StatelessWidget {
  const _ProviderPill({
    required this.provider,
    required this.selected,
    required this.onTap,
  });

  final AiProvider provider;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;

    return InkWell(
      borderRadius: BorderRadius.circular(tokens.radiusPill),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? tokens.accentSoft : tokens.secondary,
          borderRadius: BorderRadius.circular(tokens.radiusPill),
          border: Border.all(
            color: selected
                ? tokens.accent
                : (isDark ? tokens.cardBorder : Colors.transparent),
            width: 1,
          ),
        ),
        child: Text(
          provider.pillLabel,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? tokens.textPrimary : tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _ModelChoiceChip extends StatelessWidget {
  const _ModelChoiceChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;

    return ChoiceChip(
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: selected ? tokens.textPrimary : tokens.textSecondary,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      backgroundColor: tokens.elevated,
      selectedColor: tokens.accentSoft,
      side: BorderSide(
        color: selected
            ? tokens.accent
            : (isDark ? tokens.cardBorder : Colors.transparent),
        width: 1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      onSelected: (_) => onSelected(),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? tokens.elevated : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: selected && isDark
                ? Border.all(color: tokens.cardBorder, width: 1)
                : null,
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: selected ? tokens.textPrimary : tokens.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineFeedbackBanner extends StatelessWidget {
  const _InlineFeedbackBanner({
    required this.success,
    required this.message,
    this.latencyMs,
  });

  final bool success;
  final String message;
  final int? latencyMs;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final palette = AiHealthPalette.forHealth(
      success ? AiKeyHealth.ready : AiKeyHealth.authError,
      tokens,
    );

    return TonalCard(
      level: TonalSurfaceLevel.secondary,
      borderRadius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            success ? LucideIcons.circleCheck : LucideIcons.circleAlert,
            size: 15,
            color: palette.foreground,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              latencyMs != null && success
                  ? '$message · $latencyMs ms'
                  : message,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: tokens.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
                height: 1.32,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
