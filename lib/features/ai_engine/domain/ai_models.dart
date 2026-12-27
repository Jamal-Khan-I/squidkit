import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Returns true when [rawUrl] points at localhost or a private LAN server.
bool isLocalEndpointUrl(String? rawUrl) {
  if (rawUrl == null) return false;
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  final host = (uri?.host.isNotEmpty == true ? uri!.host : trimmed)
      .toLowerCase();
  if (host == 'localhost' ||
      host == '127.0.0.1' ||
      host == '::1' ||
      host == '10.0.2.2' ||
      host.endsWith('.local')) {
    return true;
  }
  final parts = host.split('.');
  if (parts.length == 4) {
    final a = int.tryParse(parts[0]);
    final b = int.tryParse(parts[1]);
    if (a != null && b != null) {
      if (a == 10) return true;
      if (a == 192 && b == 168) return true;
      if (a == 172 && b >= 16 && b <= 31) return true;
    }
  }
  return false;
}

/// Supported AI providers ordered free-first for Squidkit's smart router.
enum AiProvider {
  gemini(
    storageKey: 'gemini',
    displayName: 'Gemini',
    shortBadge: 'GEM',
    pillLabel: 'Gemini · Free',
    isFreeFirst: true,
    isRecommended: true,
    defaultBaseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    keyHint: 'AIza...',
    helperLine:
        'Recommended free key — handles long notes, full posts & voice.',
    internalDefaultTpmHint: 250000,
  ),
  groq(
    storageKey: 'groq',
    displayName: 'Groq',
    shortBadge: 'GRQ',
    pillLabel: 'Groq · Free',
    isFreeFirst: true,
    isRecommended: false,
    defaultBaseUrl: 'https://api.groq.com/openai/v1',
    keyHint: 'gsk_...',
    helperLine:
        'Fast free key — ideal for instant hooks, comments & quick edits.',
    internalDefaultTpmHint: 8000,
  ),
  openrouter(
    storageKey: 'openrouter',
    displayName: 'OpenRouter',
    shortBadge: 'OPR',
    pillLabel: 'OpenRouter · Free',
    isFreeFirst: true,
    isRecommended: false,
    defaultBaseUrl: 'https://openrouter.ai/api/v1',
    keyHint: 'sk-or-...',
    helperLine:
        'Free backup options — steps in automatically when others pause.',
    internalDefaultTpmHint: 40000,
  ),
  openai(
    storageKey: 'openai',
    displayName: 'OpenAI',
    shortBadge: 'OAI',
    pillLabel: 'OpenAI · Paid',
    isFreeFirst: false,
    isRecommended: false,
    defaultBaseUrl: 'https://api.openai.com/v1',
    keyHint: 'sk-...',
    helperLine: 'Optional paid key — reliable everyday writing and editing.',
    internalDefaultTpmHint: 200000,
  ),
  anthropic(
    storageKey: 'anthropic',
    displayName: 'Anthropic',
    shortBadge: 'ANT',
    pillLabel: 'Anthropic · Paid',
    isFreeFirst: false,
    isRecommended: false,
    defaultBaseUrl: 'https://api.anthropic.com/v1',
    keyHint: 'sk-ant-...',
    helperLine: 'Optional paid key — natural tone and long-form nuance.',
    internalDefaultTpmHint: 120000,
  );

  const AiProvider({
    required this.storageKey,
    required this.displayName,
    required this.shortBadge,
    required this.pillLabel,
    required this.isFreeFirst,
    required this.isRecommended,
    required this.defaultBaseUrl,
    required this.keyHint,
    required this.helperLine,
    required this.internalDefaultTpmHint,
  });

  final String storageKey;
  final String displayName;
  final String shortBadge;
  final String pillLabel;
  final bool isFreeFirst;
  final bool isRecommended;
  final String defaultBaseUrl;
  final String keyHint;
  final String helperLine;

  /// Silent internal throughput hint used only for payload-size-aware routing.
  /// Never displayed in user-facing UI copy.
  final int internalDefaultTpmHint;

  static const List<AiProvider> freeFirstOrder = [
    AiProvider.gemini,
    AiProvider.groq,
    AiProvider.openrouter,
    AiProvider.openai,
    AiProvider.anthropic,
  ];

  static AiProvider fromStorageKey(String raw) {
    for (final provider in values) {
      if (provider.storageKey == raw) return provider;
    }
    return AiProvider.gemini;
  }

  /// Fallback model catalog used strictly when live `/models` discovery has not
  /// yet succeeded (never displayed as hardcoded preset chips in the UI).
  List<AiDiscoveredModel> get fallbackModels => switch (this) {
    AiProvider.gemini => const [
      AiDiscoveredModel(
        modelId: 'gemini-4-neon',
        displayName: 'Gemini 4 Neon',
        isFree: false,
        supportsAudio: true,
        rankHint: 100,
      ),
      AiDiscoveredModel(
        modelId: 'gemini-3.1-pro',
        displayName: 'Gemini 3.1 Pro',
        isFree: false,
        supportsAudio: true,
        rankHint: 92,
      ),
      AiDiscoveredModel(
        modelId: 'gemini-4-hydrogen',
        displayName: 'Gemini 4 Hydrogen',
        isFree: true,
        supportsAudio: true,
        rankHint: 82,
      ),
      AiDiscoveredModel(
        modelId: 'gemini-3.8-flash',
        displayName: 'Gemini 3.8 Flash',
        isFree: true,
        supportsAudio: true,
        rankHint: 76,
      ),
      AiDiscoveredModel(
        modelId: 'gemini-3.5-flash-lite',
        displayName: 'Gemini 3.5 Flash-Lite',
        isFree: true,
        supportsAudio: true,
        rankHint: 55,
      ),
    ],
    AiProvider.groq => const [
      AiDiscoveredModel(
        modelId: 'llama-3.1-8b-instant',
        displayName: 'Llama 3.1 8B Instant',
        isFree: true,
        rankHint: 58,
      ),
      AiDiscoveredModel(
        modelId: 'llama-3.3-70b-versatile',
        displayName: 'Llama 3.3 70B Versatile',
        isFree: true,
        rankHint: 78,
      ),
    ],
    AiProvider.openrouter => const [
      AiDiscoveredModel(
        modelId: 'openrouter/free',
        displayName: 'OpenRouter Free',
        isFree: true,
        rankHint: 70,
      ),
      AiDiscoveredModel(
        modelId: 'nvidia/nemotron-3.5-lightning:free',
        displayName: 'Nemotron 3.5 Lightning',
        isFree: true,
        rankHint: 60,
      ),
      AiDiscoveredModel(
        modelId: 'nvidia/nemotron-3-ultra-550b-a55b:free',
        displayName: 'Nemotron 3 Ultra 550B',
        isFree: true,
        rankHint: 80,
      ),
    ],
    AiProvider.openai => const [
      AiDiscoveredModel(
        modelId: 'gpt-5-mini',
        displayName: 'GPT-5 Mini',
        isFree: false,
        rankHint: 65,
      ),
      AiDiscoveredModel(
        modelId: 'gpt-6.2-sol',
        displayName: 'GPT-6.2 Sol',
        isFree: false,
        rankHint: 84,
      ),
      AiDiscoveredModel(
        modelId: 'gpt-6.3-astra',
        displayName: 'GPT-6.3 Astra',
        isFree: false,
        rankHint: 96,
      ),
    ],
    AiProvider.anthropic => const [
      AiDiscoveredModel(
        modelId: 'claude-haiku-5-5',
        displayName: 'Claude Haiku 5.5',
        isFree: false,
        rankHint: 64,
      ),
      AiDiscoveredModel(
        modelId: 'claude-sonnet-5-6',
        displayName: 'Claude Sonnet 5.6',
        isFree: false,
        rankHint: 86,
      ),
      AiDiscoveredModel(
        modelId: 'claude-opus-5-6',
        displayName: 'Claude Opus 5.6',
        isFree: false,
        rankHint: 97,
      ),
    ],
  };

  String get defaultModelId => switch (this) {
    AiProvider.gemini => 'gemini-3.8-flash',
    AiProvider.groq => 'llama-3.1-8b-instant',
    AiProvider.openrouter => 'openrouter/free',
    AiProvider.openai => 'gpt-5-mini',
    AiProvider.anthropic => 'claude-haiku-5-5',
  };
}

/// Detected billing/endpoint tier for an API key.
enum AiKeyTier {
  free('free', 'Free'),
  paid('paid', 'Paid'),
  local('local', 'Local'),
  unknown('unknown', 'Auto');

  const AiKeyTier(this.storageKey, this.badgeLabel);

  final String storageKey;
  final String badgeLabel;

  static AiKeyTier fromStorageKey(String? raw) {
    for (final tier in values) {
      if (tier.storageKey == raw) return tier;
    }
    return AiKeyTier.unknown;
  }
}

/// User-selectable routing preference per key.
enum AiRoutingPreference {
  autoBest('autoBest', 'Smart Auto'),
  freeOnly('freeOnly', 'Free models only');

  const AiRoutingPreference(this.storageKey, this.label);

  final String storageKey;
  final String label;

  static AiRoutingPreference fromStorageKey(String? raw) {
    for (final pref in values) {
      if (pref.storageKey == raw) return pref;
    }
    return AiRoutingPreference.autoBest;
  }
}

/// Persisted cooldown reason driving creator-friendly status pills.
enum AiCooldownReason {
  none('none'),
  rateLimit('rateLimit'),
  dailyQuota('dailyQuota'),
  noCredits('noCredits'),
  authError('authError'),
  serverError('serverError');

  const AiCooldownReason(this.storageKey);

  final String storageKey;

  static AiCooldownReason fromStorageKey(String? raw) {
    for (final reason in values) {
      if (reason.storageKey == raw) return reason;
    }
    return AiCooldownReason.none;
  }
}

/// Task complexity tier guiding automatic model & provider selection.
enum AiTaskTier { fast, balanced, deep }

/// Live discovered model entry persisted non-sensitively as JSON in Drift.
@immutable
class AiDiscoveredModel {
  const AiDiscoveredModel({
    required this.modelId,
    required this.displayName,
    this.isFree = false,
    this.supportsAudio = false,
    this.contextWindow,
    this.rankHint = 50,
  });

  final String modelId;
  final String displayName;
  final bool isFree;
  final bool supportsAudio;
  final int? contextWindow;

  /// Relative capability ranking (higher = stronger reasoning/writing).
  final int rankHint;

  Map<String, Object?> toJson() => {
    'id': modelId,
    'name': displayName,
    'free': isFree,
    'audio': supportsAudio,
    if (contextWindow != null) 'ctx': contextWindow,
    'rank': rankHint,
  };

  factory AiDiscoveredModel.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    return AiDiscoveredModel(
      modelId: id,
      displayName: (json['name'] as String? ?? id).trim(),
      isFree: json['free'] == true,
      supportsAudio: json['audio'] == true,
      contextWindow: (json['ctx'] as num?)?.toInt(),
      rankHint: (json['rank'] as num?)?.toInt() ?? 50,
    );
  }

  static String encodeList(List<AiDiscoveredModel> models) {
    return jsonEncode([for (final m in models) m.toJson()]);
  }

  static List<AiDiscoveredModel> decodeList(String rawJson) {
    if (rawJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      final result = <AiDiscoveredModel>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final model = AiDiscoveredModel.fromJson(item);
          if (model.modelId.isNotEmpty) result.add(model);
        }
      }
      return result;
    } on FormatException {
      return const [];
    }
  }
}

/// Live runtime health derived strictly from non-sensitive metadata and clock time.
enum AiKeyHealth { ready, cooldown, authError, missingSecret, disabled }

/// Non-sensitive representation of a configured API key.
/// Never carries the raw secret value.
@immutable
class AiProviderKey {
  const AiProviderKey({
    required this.id,
    required this.provider,
    required this.label,
    required this.modelId,
    required this.maskedSuffix,
    required this.priorityOrder,
    required this.isEnabled,
    required this.cooldownUntil,
    required this.consecutiveFailures,
    required this.totalRequests,
    required this.lastErrorCode,
    required this.createdAt,
    this.discoveredModels = const [],
    this.detectedTier = AiKeyTier.unknown,
    this.routingPreference = AiRoutingPreference.autoBest,
    this.autoSelectModel = true,
    this.preferredModelOverride,
    this.customBaseUrl,
    this.supportsAudioTranscription = false,
    this.cooldownReason = AiCooldownReason.none,
    this.lastSyncedAt,
  });

  final String id;
  final AiProvider provider;
  final String label;
  final String modelId;
  final String maskedSuffix;
  final int priorityOrder;
  final bool isEnabled;
  final DateTime? cooldownUntil;
  final int consecutiveFailures;
  final int totalRequests;
  final String? lastErrorCode;
  final DateTime createdAt;
  final List<AiDiscoveredModel> discoveredModels;
  final AiKeyTier detectedTier;
  final AiRoutingPreference routingPreference;
  final bool autoSelectModel;
  final String? preferredModelOverride;
  final String? customBaseUrl;
  final bool supportsAudioTranscription;
  final AiCooldownReason cooldownReason;
  final DateTime? lastSyncedAt;

  bool get hasCustomEndpoint =>
      customBaseUrl != null && customBaseUrl!.trim().isNotEmpty;

  bool get isLocalEndpoint =>
      hasCustomEndpoint && isLocalEndpointUrl(customBaseUrl);

  AiKeyTier get effectiveTier {
    if (isLocalEndpoint) return AiKeyTier.local;
    if (detectedTier != AiKeyTier.unknown) return detectedTier;
    return provider.isFreeFirst ? AiKeyTier.free : AiKeyTier.paid;
  }

  String get maskedDisplay => maskedSuffix.isEmpty
      ? (isLocalEndpoint ? 'Local' : '••••')
      : '•••• $maskedSuffix';

  bool get hasAuthError =>
      cooldownReason == AiCooldownReason.authError ||
      lastErrorCode == '401' ||
      lastErrorCode == '403';

  bool get isMissingSecret => lastErrorCode == 'MISSING_KEY';

  /// Creator-friendly 1-line role description with zero developer jargon.
  String get roleSummary {
    if (!autoSelectModel &&
        preferredModelOverride != null &&
        preferredModelOverride!.trim().isNotEmpty) {
      return 'Pinned: ${preferredModelOverride!.trim()}';
    }
    if (hasCustomEndpoint) {
      return 'Auto: Custom endpoint';
    }
    if (routingPreference == AiRoutingPreference.freeOnly &&
        effectiveTier == AiKeyTier.paid) {
      return 'Auto: Free models only';
    }
    return switch (provider) {
      AiProvider.gemini =>
        effectiveTier == AiKeyTier.paid
            ? 'Auto: Best writing · Fast hooks'
            : 'Auto: Full posts & long notes',
      AiProvider.groq => 'Auto: Fast hooks & edits',
      AiProvider.openrouter =>
        effectiveTier == AiKeyTier.paid
            ? 'Auto: Flexible writing & backup'
            : 'Auto: Free backup pool',
      AiProvider.openai => 'Auto: Everyday writing & edits',
      AiProvider.anthropic => 'Auto: Natural posts & voice',
    };
  }

  /// Active model display label for the expandable sheet row.
  String get modelModeSummary {
    if (!autoSelectModel &&
        preferredModelOverride != null &&
        preferredModelOverride!.trim().isNotEmpty) {
      return preferredModelOverride!.trim();
    }
    if (routingPreference == AiRoutingPreference.freeOnly) {
      return 'Free models only';
    }
    return 'Smart Auto';
  }

  Duration cooldownRemaining(DateTime now) {
    final until = cooldownUntil;
    if (until == null || !until.isAfter(now)) return Duration.zero;
    return until.difference(now);
  }

  AiKeyHealth healthAt(DateTime now) {
    if (!isEnabled) return AiKeyHealth.disabled;
    if (hasAuthError) return AiKeyHealth.authError;
    if (isMissingSecret) return AiKeyHealth.missingSecret;
    if (cooldownRemaining(now) > Duration.zero) return AiKeyHealth.cooldown;
    return AiKeyHealth.ready;
  }

  /// Plain everyday health pill text (zero status codes or jargon).
  String healthLabelAt(DateTime now) {
    return switch (healthAt(now)) {
      AiKeyHealth.ready => 'Ready',
      AiKeyHealth.disabled => 'Off',
      AiKeyHealth.authError => 'Check key',
      AiKeyHealth.missingSecret => 'Check key',
      AiKeyHealth.cooldown => switch (cooldownReason) {
        AiCooldownReason.dailyQuota => 'Daily limit',
        AiCooldownReason.noCredits => 'No credits',
        AiCooldownReason.authError => 'Check key',
        AiCooldownReason.none ||
        AiCooldownReason.rateLimit ||
        AiCooldownReason.serverError =>
          'Paused ${_formatCompact(cooldownRemaining(now))}',
      },
    };
  }

  static String _formatCompact(Duration d) {
    final totalSeconds = (d.inMilliseconds / 1000).ceil().clamp(1, 86400);
    if (totalSeconds < 60) return '${totalSeconds}s';
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    if (minutes < 60) {
      return seconds == 0 ? '${minutes}m' : '${minutes}m ${seconds}s';
    }
    final hours = minutes ~/ 60;
    return '${hours}h ${minutes % 60}m';
  }

  @override
  String toString() =>
      'AiProviderKey(id: $id, provider: ${provider.storageKey}, '
      'tier: ${effectiveTier.storageKey}, masked: $maskedDisplay, '
      'priority: $priorityOrder)';
}

enum AiMessageRole { user, assistant }

@immutable
class AiMessage {
  const AiMessage({required this.role, required this.content});

  final AiMessageRole role;
  final String content;
}

@immutable
class AiCompletionRequest {
  const AiCompletionRequest({
    required this.messages,
    this.systemPrompt,
    this.temperature = 0.7,
    this.maxOutputTokens = 1024,
    this.preferredProvider,
    this.taskTier = AiTaskTier.balanced,
    this.expectJson = false,
    this.jsonSchemaHint,
    this.cacheTtl,
    this.cancelToken,
    this.metadata = const {},
  });

  final List<AiMessage> messages;
  final String? systemPrompt;
  final double temperature;
  final int maxOutputTokens;
  final AiProvider? preferredProvider;
  final AiTaskTier taskTier;
  final bool expectJson;
  final String? jsonSchemaHint;
  final Duration? cacheTtl;
  final CancelToken? cancelToken;
  final Map<String, Object?> metadata;

  /// Rough input token estimate (~4 characters per token).
  int get estimatedInputTokens {
    var chars = systemPrompt?.length ?? 0;
    for (final message in messages) {
      chars += message.content.length;
    }
    if (jsonSchemaHint != null) {
      chars += jsonSchemaHint!.length;
    }
    return (chars / 4).ceil();
  }

  AiCompletionRequest copyWith({
    List<AiMessage>? messages,
    String? systemPrompt,
    double? temperature,
    int? maxOutputTokens,
    AiProvider? preferredProvider,
    AiTaskTier? taskTier,
    bool? expectJson,
    String? jsonSchemaHint,
    Duration? cacheTtl,
    CancelToken? cancelToken,
    Map<String, Object?>? metadata,
  }) {
    return AiCompletionRequest(
      messages: messages ?? this.messages,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      temperature: temperature ?? this.temperature,
      maxOutputTokens: maxOutputTokens ?? this.maxOutputTokens,
      preferredProvider: preferredProvider ?? this.preferredProvider,
      taskTier: taskTier ?? this.taskTier,
      expectJson: expectJson ?? this.expectJson,
      jsonSchemaHint: jsonSchemaHint ?? this.jsonSchemaHint,
      cacheTtl: cacheTtl ?? this.cacheTtl,
      cancelToken: cancelToken ?? this.cancelToken,
      metadata: metadata ?? this.metadata,
    );
  }
}

@immutable
class AiCompletionResponse {
  const AiCompletionResponse({
    required this.text,
    required this.provider,
    required this.modelId,
    required this.keyId,
    required this.maskedSuffix,
    required this.latencyMs,
    required this.attemptCount,
    required this.failedOver,
    this.inputTokens,
    this.outputTokens,
    this.finishReason,
    this.fromCache = false,
  });

  final String text;
  final AiProvider provider;
  final String modelId;
  final String keyId;
  final String maskedSuffix;
  final int latencyMs;
  final int attemptCount;
  final bool failedOver;
  final int? inputTokens;
  final int? outputTokens;
  final String? finishReason;
  final bool fromCache;
}

sealed class AiStreamEvent {
  const AiStreamEvent();
}

final class AiStreamDelta extends AiStreamEvent {
  const AiStreamDelta(this.text);
  final String text;
}

final class AiStreamDone extends AiStreamEvent {
  const AiStreamDone(this.response);
  final AiCompletionResponse response;
}

@immutable
class AiHealthCheckResult {
  const AiHealthCheckResult({
    required this.success,
    required this.latencyMs,
    required this.provider,
    required this.modelId,
    required this.checkedAt,
    required this.message,
    this.errorCode,
    this.detectedTier,
    this.discoveredModels = const [],
    this.supportsAudioTranscription = false,
    this.cooldownReason,
  });

  final bool success;
  final int latencyMs;
  final AiProvider provider;
  final String modelId;
  final DateTime checkedAt;
  final String message;
  final String? errorCode;
  final AiKeyTier? detectedTier;
  final List<AiDiscoveredModel> discoveredModels;
  final bool supportsAudioTranscription;
  final AiCooldownReason? cooldownReason;
}

enum AiErrorCategory {
  rateLimit,
  dailyQuota,
  quotaExhausted,
  serverError,
  timeout,
  network,
  authError,
  modelNotFound,
  badRequest,
  parse,
  missingSecret,
  cancelled,
  unknown,
}

sealed class AiException implements Exception {
  const AiException(this.message);
  final String message;

  @override
  String toString() => message;
}

final class AiNoKeysConfiguredException extends AiException {
  const AiNoKeysConfiguredException([
    super.message =
        'No AI keys added yet. Add a key in Settings to start writing with AI.',
  ]);
}

final class AiAllKeysUnavailableException extends AiException {
  const AiAllKeysUnavailableException({
    required String message,
    required this.cooldownCount,
    required this.authErrorCount,
    required this.disabledCount,
    required this.missingSecretCount,
    this.soonestRetryAt,
    this.lastErrorCode,
  }) : super(message);

  final DateTime? soonestRetryAt;
  final int cooldownCount;
  final int authErrorCount;
  final int disabledCount;
  final int missingSecretCount;
  final String? lastErrorCode;
}

final class AiAdapterException extends AiException {
  const AiAdapterException({
    required this.category,
    required this.safeErrorCode,
    required String safeMessage,
    this.statusCode,
    this.retryAfter,
    this.responseHeaders = const {},
    this.isModelScoped = false,
  }) : super(safeMessage);

  final AiErrorCategory category;
  final String safeErrorCode;
  final int? statusCode;
  final Duration? retryAfter;
  final Map<String, String> responseHeaders;

  /// True when the error applies strictly to the chosen model (e.g. retired or
  /// restricted on a free tier) rather than the entire API key.
  final bool isModelScoped;

  AiCooldownReason get cooldownReason => switch (category) {
    AiErrorCategory.rateLimit => AiCooldownReason.rateLimit,
    AiErrorCategory.dailyQuota => AiCooldownReason.dailyQuota,
    AiErrorCategory.quotaExhausted => AiCooldownReason.noCredits,
    AiErrorCategory.authError => AiCooldownReason.authError,
    AiErrorCategory.serverError ||
    AiErrorCategory.timeout ||
    AiErrorCategory.network => AiCooldownReason.serverError,
    AiErrorCategory.modelNotFound ||
    AiErrorCategory.badRequest ||
    AiErrorCategory.parse ||
    AiErrorCategory.missingSecret ||
    AiErrorCategory.cancelled ||
    AiErrorCategory.unknown => AiCooldownReason.none,
  };

  bool get isCancelled => category == AiErrorCategory.cancelled;

  bool get triggersIntraKeyModelStepDown =>
      isModelScoped || category == AiErrorCategory.modelNotFound;

  bool get triggersCrossKeyFailover => switch (category) {
    AiErrorCategory.rateLimit ||
    AiErrorCategory.dailyQuota ||
    AiErrorCategory.quotaExhausted ||
    AiErrorCategory.serverError ||
    AiErrorCategory.timeout ||
    AiErrorCategory.network => true,
    AiErrorCategory.authError ||
    AiErrorCategory.modelNotFound ||
    AiErrorCategory.badRequest ||
    AiErrorCategory.parse ||
    AiErrorCategory.missingSecret ||
    AiErrorCategory.cancelled ||
    AiErrorCategory.unknown => false,
  };

  bool get marksAuthError => category == AiErrorCategory.authError;
}

@immutable
class AiPoolStatus {
  const AiPoolStatus({
    required this.evaluatedAt,
    required this.totalCount,
    required this.readyCount,
    required this.cooldownCount,
    required this.dailyLimitCount,
    required this.noCreditsCount,
    required this.authErrorCount,
    required this.disabledCount,
    required this.missingSecretCount,
    this.soonestRetryAt,
  });

  final DateTime evaluatedAt;
  final int totalCount;
  final int readyCount;
  final int cooldownCount;
  final int dailyLimitCount;
  final int noCreditsCount;
  final int authErrorCount;
  final int disabledCount;
  final int missingSecretCount;
  final DateTime? soonestRetryAt;

  bool get isEmpty => totalCount == 0;
  bool get hasReadyKey => readyCount > 0;
  bool get hasBackup => readyCount >= 2;

  String get headline {
    if (isEmpty) return 'No keys added';
    if (hasBackup) return 'Auto-backup active';
    if (hasReadyKey) return 'AI ready';
    if (dailyLimitCount > 0 && authErrorCount == 0) {
      return 'Daily limit reached';
    }
    if (noCreditsCount > 0 && cooldownCount == noCreditsCount) {
      return 'No credits left';
    }
    if (cooldownCount > 0) return 'Paused briefly';
    if (authErrorCount > 0 || missingSecretCount > 0) return 'Check your keys';
    return 'All keys turned off';
  }

  AiKeyHealth get badgeHealth {
    if (hasReadyKey) return AiKeyHealth.ready;
    if (isEmpty || disabledCount == totalCount) return AiKeyHealth.disabled;
    if (cooldownCount > 0) return AiKeyHealth.cooldown;
    return AiKeyHealth.authError;
  }
}
