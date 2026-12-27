import 'dart:async';
import 'dart:collection';

import 'package:dio/dio.dart';

import '../domain/ai_json_helper.dart';
import '../domain/ai_models.dart';
import 'adapters/ai_provider_adapter.dart';
import 'ai_key_repository.dart';
import 'ai_model_discovery_service.dart';
import 'ai_rate_limit_telemetry.dart';
import 'secret_redactor.dart';

class _CachedResponse {
  const _CachedResponse({required this.response, required this.expiresAt});
  final AiCompletionResponse response;
  final DateTime expiresAt;
}

/// Free-first, auto-discovering, production-hardened smart AI router.
///
/// Features:
/// - Tier-aware (`fast` / `balanced` / `deep`) & payload-size-aware routing
///   (large prompts > 3,500 tokens favor high-throughput keys over tight free tiers).
/// - Proactive rate-limit header deprioritization before hard limits hit.
/// - Two-layer failover: intra-key model step-down on retired/locked models,
///   then cross-key rotation classified into short pause, daily limit,
///   no credits, check key, or server outage cooldowns.
/// - Native JSON mode + `AiJsonSanitizer` + 1 automatic self-healing retry.
/// - Real SSE token streaming with instant `CancelToken` abort (no retry waste).
/// - In-flight request deduplication and opt-in bounded TTL cache.
class AiRouterService {
  AiRouterService({
    required this._repository,
    required Map<AiProvider, AiProviderAdapter> adapters,
    this._discoveryService,
    AiRateLimitTelemetry? telemetry,
    DateTime Function()? clock,
  }) : _adapters = Map.unmodifiable(adapters),
       _telemetry = telemetry ?? AiRateLimitTelemetry(),
       _clock = clock ?? DateTime.now;

  static const int largePayloadTokenThreshold = 3500;
  static const int maxCacheEntries = 32;
  static const Duration dailyLimitMaxCooldown = Duration(hours: 6);
  static const Duration noCreditsCooldown = Duration(hours: 6);
  static const Duration modelUnavailableTtl = Duration(minutes: 30);

  static const List<Duration> cooldownSchedule = [
    Duration(seconds: 60),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  final AiKeyRepository _repository;
  final Map<AiProvider, AiProviderAdapter> _adapters;
  final AiModelDiscoveryService? _discoveryService;
  final AiRateLimitTelemetry _telemetry;
  final DateTime Function() _clock;

  final Map<String, Map<String, DateTime>> _unavailableModelsByKey = {};
  final Map<String, Future<AiCompletionResponse>> _inFlight = {};
  final LinkedHashMap<String, _CachedResponse> _cache = LinkedHashMap();

  AiRateLimitTelemetry get telemetry => _telemetry;

  /// Computes short exponential cooldown duration (60s -> 5m -> 15m or Retry-After).
  static Duration computeCooldownDuration({
    required int nextFailureCount,
    Duration? retryAfter,
  }) {
    if (retryAfter != null && retryAfter > Duration.zero) {
      return retryAfter;
    }
    final index = (nextFailureCount - 1).clamp(0, cooldownSchedule.length - 1);
    return cooldownSchedule[index];
  }

  /// Computes cooldown until next midnight UTC (capped at 6 hours so keys stay
  /// responsive across timezone changes and manual checks).
  static Duration computeDailyCooldownDuration(
    DateTime now, {
    Duration? retryAfter,
  }) {
    if (retryAfter != null && retryAfter > Duration.zero) {
      return retryAfter > dailyLimitMaxCooldown
          ? dailyLimitMaxCooldown
          : retryAfter;
    }
    final utc = now.toUtc();
    final nextMidnight = DateTime.utc(utc.year, utc.month, utc.day + 1);
    final untilReset = nextMidnight.difference(utc);
    if (untilReset <= Duration.zero) return const Duration(minutes: 15);
    return untilReset > dailyLimitMaxCooldown
        ? dailyLimitMaxCooldown
        : untilReset;
  }

  /// Clears cached responses, telemetry, and model blocks for a refreshed key.
  void resetKeyRuntimeState(String keyId) {
    _telemetry.clear(keyId);
    _unavailableModelsByKey.remove(keyId);
  }

  /// Executes a non-streaming completion with smart routing, deduplication,
  /// optional TTL caching, and two-layer failover.
  Future<AiCompletionResponse> complete(
    AiCompletionRequest request, {
    CancelToken? cancelToken,
  }) async {
    final activeCancel = cancelToken ?? request.cancelToken;
    final effectiveRequest = activeCancel == request.cancelToken
        ? request
        : request.copyWith(cancelToken: activeCancel);

    if (activeCancel?.isCancelled == true) {
      throw const AiAdapterException(
        category: AiErrorCategory.cancelled,
        safeErrorCode: 'CANCELLED',
        safeMessage: 'Request stopped.',
      );
    }

    final cacheKey = _computeRequestKey(effectiveRequest);
    final now = _clock();

    final ttl = effectiveRequest.cacheTtl;
    if (ttl != null && ttl > Duration.zero) {
      final cached = _cache[cacheKey];
      if (cached != null) {
        if (cached.expiresAt.isAfter(now)) {
          return AiCompletionResponse(
            text: cached.response.text,
            provider: cached.response.provider,
            modelId: cached.response.modelId,
            keyId: cached.response.keyId,
            maskedSuffix: cached.response.maskedSuffix,
            latencyMs: 0,
            attemptCount: 0,
            failedOver: false,
            inputTokens: cached.response.inputTokens,
            outputTokens: cached.response.outputTokens,
            finishReason: cached.response.finishReason,
            fromCache: true,
          );
        }
        _cache.remove(cacheKey);
      }
    }

    // Deduplicate identical concurrent requests without risking cross-caller cancels.
    if (activeCancel == null) {
      final existing = _inFlight[cacheKey];
      if (existing != null) return existing;

      final future = _executeComplete(effectiveRequest, cacheKey: cacheKey);
      _inFlight[cacheKey] = future;
      try {
        return await future;
      } finally {
        _inFlight.remove(cacheKey);
      }
    }

    return _executeComplete(effectiveRequest, cacheKey: cacheKey);
  }

  /// Requests structured JSON and automatically runs **1 self-healing retry**
  /// if the first output cannot be sanitized/parsed by [parser].
  Future<T> completeJson<T>(
    AiCompletionRequest request, {
    required T Function(Object? json) parser,
    CancelToken? cancelToken,
  }) async {
    final jsonRequest = request.copyWith(
      expectJson: true,
      cancelToken: cancelToken ?? request.cancelToken,
    );

    final first = await complete(jsonRequest);
    try {
      final decoded = AiJsonSanitizer.parse(first.text);
      return parser(decoded);
    } on FormatException catch (firstError) {
      if (jsonRequest.cancelToken?.isCancelled == true) {
        throw const AiAdapterException(
          category: AiErrorCategory.cancelled,
          safeErrorCode: 'CANCELLED',
          safeMessage: 'Request stopped.',
        );
      }

      final repairRequest = jsonRequest.copyWith(
        cacheTtl: null,
        temperature: 0.2,
        messages: [
          ...jsonRequest.messages,
          AiMessage(role: AiMessageRole.assistant, content: first.text),
          AiMessage(
            role: AiMessageRole.user,
            content:
                'Your previous reply was not valid JSON (${firstError.message}). '
                'Return strictly valid JSON only with no markdown fences or extra text.',
          ),
        ],
      );

      final second = await complete(repairRequest);
      try {
        final decoded = AiJsonSanitizer.parse(second.text);
        return parser(decoded);
      } on FormatException {
        throw const AiAdapterException(
          category: AiErrorCategory.parse,
          safeErrorCode: 'JSON_PARSE',
          safeMessage: 'Could not format that response cleanly. Try again.',
        );
      }
    }
  }

  Future<AiCompletionResponse> _executeComplete(
    AiCompletionRequest request, {
    required String cacheKey,
  }) async {
    final allKeys = await _repository.getKeys();
    if (allKeys.isEmpty) {
      throw const AiNoKeysConfiguredException();
    }

    final now = _clock();
    final estimatedTokens = request.estimatedInputTokens;
    final ordered = _rankHealthyKeys(
      allKeys,
      request: request,
      estimatedTokens: estimatedTokens,
      now: now,
    );

    if (ordered.isEmpty) {
      throw _buildUnavailableException(allKeys, now);
    }

    var attempts = 0;
    String? lastErrorCode;
    final seenSecrets = <String>[];

    for (final key in ordered) {
      if (request.cancelToken?.isCancelled == true) {
        throw const AiAdapterException(
          category: AiErrorCategory.cancelled,
          safeErrorCode: 'CANCELLED',
          safeMessage: 'Request stopped.',
        );
      }

      final apiKey = await _readUsableSecret(key);
      if (apiKey == null) {
        await _repository.recordFailure(
          id: key.id,
          errorCode: 'MISSING_KEY',
          cooldownReason: AiCooldownReason.authError,
          cooldownUntil: null,
        );
        lastErrorCode = 'MISSING_KEY';
        continue;
      }
      if (apiKey.isNotEmpty) seenSecrets.add(apiKey);

      final adapter = _adapters[key.provider];
      if (adapter == null) {
        lastErrorCode = 'NO_ADAPTER';
        continue;
      }

      final models = _selectModelsForKey(key, request.taskTier, now);
      if (models.isEmpty) continue;

      for (final modelId in models) {
        attempts++;
        final stopwatch = Stopwatch()..start();
        try {
          final raw = await adapter.complete(
            key: key,
            apiKey: apiKey,
            request: request,
            modelIdOverride: modelId,
            cancelToken: request.cancelToken,
          );
          stopwatch.stop();
          _telemetry.recordHeaders(key.id, raw.responseHeaders, now: _clock());
          await _repository.recordSuccess(key.id);

          final response = AiCompletionResponse(
            text: raw.text,
            provider: key.provider,
            modelId: modelId,
            keyId: key.id,
            maskedSuffix: key.maskedSuffix,
            latencyMs: stopwatch.elapsedMilliseconds,
            attemptCount: attempts,
            failedOver: attempts > 1,
            inputTokens: raw.inputTokens,
            outputTokens: raw.outputTokens,
            finishReason: raw.finishReason,
          );

          final ttl = request.cacheTtl;
          if (ttl != null && ttl > Duration.zero) {
            _writeCache(cacheKey, response, _clock().add(ttl));
          }

          return response;
        } on AiAdapterException catch (error) {
          stopwatch.stop();
          _telemetry.recordHeaders(
            key.id,
            error.responseHeaders,
            now: _clock(),
          );
          lastErrorCode = error.safeErrorCode;
          final safeMsg = SecretRedactor.redact(
            error.message,
            secrets: seenSecrets,
          );

          if (error.isCancelled) {
            throw AiAdapterException(
              category: error.category,
              safeErrorCode: error.safeErrorCode,
              safeMessage: safeMsg,
              statusCode: error.statusCode,
            );
          }

          // Layer 1 (Intra-key): retire/step-down model and keep trying same key.
          if (error.triggersIntraKeyModelStepDown) {
            _markModelUnavailable(key.id, modelId, _clock());
            continue;
          }

          // Layer 2 (Cross-key): classify failure & put key on appropriate cooldown.
          if (error.marksAuthError) {
            await _repository.recordFailure(
              id: key.id,
              errorCode: error.safeErrorCode,
              cooldownReason: AiCooldownReason.authError,
              cooldownUntil: null,
              incrementRequests: true,
            );
            break;
          }

          if (error.triggersCrossKeyFailover) {
            await _recordClassifiedCooldown(key, error);
            break;
          }

          await _repository.recordFailure(
            id: key.id,
            errorCode: error.safeErrorCode,
            cooldownReason: AiCooldownReason.none,
            cooldownUntil: null,
            incrementRequests: true,
          );
          throw AiAdapterException(
            category: error.category,
            safeErrorCode: error.safeErrorCode,
            safeMessage: safeMsg,
            statusCode: error.statusCode,
          );
        }
      }
    }

    final refreshed = await _repository.getKeys();
    throw _buildUnavailableException(
      refreshed,
      _clock(),
      lastErrorCode: lastErrorCode,
    );
  }

  /// True SSE token streaming with instant `CancelToken` abort and two-layer
  /// failover strictly before the first token arrives.
  Stream<AiStreamEvent> streamComplete(
    AiCompletionRequest request, {
    CancelToken? cancelToken,
  }) async* {
    final activeCancel = cancelToken ?? request.cancelToken;
    final effectiveRequest = activeCancel == request.cancelToken
        ? request
        : request.copyWith(cancelToken: activeCancel);

    if (activeCancel?.isCancelled == true) {
      throw const AiAdapterException(
        category: AiErrorCategory.cancelled,
        safeErrorCode: 'CANCELLED',
        safeMessage: 'Request stopped.',
      );
    }

    final allKeys = await _repository.getKeys();
    if (allKeys.isEmpty) {
      throw const AiNoKeysConfiguredException();
    }

    final now = _clock();
    final ordered = _rankHealthyKeys(
      allKeys,
      request: effectiveRequest,
      estimatedTokens: effectiveRequest.estimatedInputTokens,
      now: now,
    );

    if (ordered.isEmpty) {
      throw _buildUnavailableException(allKeys, now);
    }

    var attempts = 0;
    String? lastErrorCode;
    final seenSecrets = <String>[];

    for (final key in ordered) {
      if (activeCancel?.isCancelled == true) {
        throw const AiAdapterException(
          category: AiErrorCategory.cancelled,
          safeErrorCode: 'CANCELLED',
          safeMessage: 'Request stopped.',
        );
      }

      final apiKey = await _readUsableSecret(key);
      if (apiKey == null) {
        await _repository.recordFailure(
          id: key.id,
          errorCode: 'MISSING_KEY',
          cooldownReason: AiCooldownReason.authError,
          cooldownUntil: null,
        );
        lastErrorCode = 'MISSING_KEY';
        continue;
      }
      if (apiKey.isNotEmpty) seenSecrets.add(apiKey);

      final adapter = _adapters[key.provider];
      if (adapter == null) {
        lastErrorCode = 'NO_ADAPTER';
        continue;
      }

      final models = _selectModelsForKey(key, effectiveRequest.taskTier, now);
      if (models.isEmpty) continue;

      var moveToNextKey = false;
      for (final modelId in models) {
        attempts++;
        var emittedAny = false;
        final buffer = StringBuffer();
        final stopwatch = Stopwatch()..start();

        try {
          await for (final chunk in adapter.streamComplete(
            key: key,
            apiKey: apiKey,
            request: effectiveRequest,
            modelIdOverride: modelId,
            onResponseHeaders: (headers) {
              _telemetry.recordHeaders(key.id, headers, now: _clock());
            },
            cancelToken: activeCancel,
          )) {
            emittedAny = true;
            buffer.write(chunk);
            yield AiStreamDelta(chunk);
          }

          stopwatch.stop();
          await _repository.recordSuccess(key.id);
          yield AiStreamDone(
            AiCompletionResponse(
              text: buffer.toString(),
              provider: key.provider,
              modelId: modelId,
              keyId: key.id,
              maskedSuffix: key.maskedSuffix,
              latencyMs: stopwatch.elapsedMilliseconds,
              attemptCount: attempts,
              failedOver: attempts > 1,
            ),
          );
          return;
        } on AiAdapterException catch (error) {
          stopwatch.stop();
          _telemetry.recordHeaders(
            key.id,
            error.responseHeaders,
            now: _clock(),
          );
          lastErrorCode = error.safeErrorCode;
          final safeMsg = SecretRedactor.redact(
            error.message,
            secrets: seenSecrets,
          );

          if (error.isCancelled) {
            throw AiAdapterException(
              category: error.category,
              safeErrorCode: error.safeErrorCode,
              safeMessage: safeMsg,
              statusCode: error.statusCode,
            );
          }

          if (error.triggersIntraKeyModelStepDown && !emittedAny) {
            _markModelUnavailable(key.id, modelId, _clock());
            continue;
          }

          if (error.marksAuthError) {
            await _repository.recordFailure(
              id: key.id,
              errorCode: error.safeErrorCode,
              cooldownReason: AiCooldownReason.authError,
              cooldownUntil: null,
              incrementRequests: true,
            );
            moveToNextKey = true;
          } else if (error.triggersCrossKeyFailover) {
            await _recordClassifiedCooldown(key, error);
            moveToNextKey = true;
          } else {
            await _repository.recordFailure(
              id: key.id,
              errorCode: error.safeErrorCode,
              cooldownReason: AiCooldownReason.none,
              cooldownUntil: null,
              incrementRequests: true,
            );
            throw AiAdapterException(
              category: error.category,
              safeErrorCode: error.safeErrorCode,
              safeMessage: safeMsg,
              statusCode: error.statusCode,
            );
          }

          if (emittedAny) {
            throw AiAdapterException(
              category: error.category,
              safeErrorCode: error.safeErrorCode,
              safeMessage: safeMsg,
              statusCode: error.statusCode,
            );
          }
          if (moveToNextKey) break;
        }
      }
    }

    final refreshed = await _repository.getKeys();
    throw _buildUnavailableException(
      refreshed,
      _clock(),
      lastErrorCode: lastErrorCode,
    );
  }

  /// Tests a saved key and refreshes its discovered model catalog & tier.
  Future<AiHealthCheckResult> testSavedKey(
    String keyId, {
    bool discoverModels = true,
  }) async {
    final key = await _repository.getKeyById(keyId);
    if (key == null) {
      return AiHealthCheckResult(
        success: false,
        latencyMs: 0,
        provider: AiProvider.gemini,
        modelId: '',
        checkedAt: _clock(),
        errorCode: 'NOT_FOUND',
        message: 'This key was already removed.',
      );
    }

    final apiKey = await _readUsableSecret(key);
    if (apiKey == null) {
      await _repository.recordFailure(
        id: keyId,
        errorCode: 'MISSING_KEY',
        cooldownReason: AiCooldownReason.authError,
        cooldownUntil: null,
      );
      return AiHealthCheckResult(
        success: false,
        latencyMs: 0,
        provider: key.provider,
        modelId: key.modelId,
        checkedAt: _clock(),
        errorCode: 'MISSING_KEY',
        cooldownReason: AiCooldownReason.authError,
        message: 'Paste your key again to reconnect it.',
      );
    }

    final result = await testDraftKey(
      provider: key.provider,
      modelId: key.autoSelectModel ? null : key.preferredModelOverride,
      rawApiKey: apiKey,
      customBaseUrl: key.customBaseUrl,
      discoverModels: discoverModels,
    );

    if (result.success) {
      resetKeyRuntimeState(keyId);
      if (result.discoveredModels.isNotEmpty) {
        await _repository.updateKey(
          id: keyId,
          modelId: key.autoSelectModel ? result.modelId : key.modelId,
          discoveredModels: result.discoveredModels,
          detectedTier: result.detectedTier,
          supportsAudioTranscription: result.supportsAudioTranscription,
          lastSyncedAt: result.checkedAt,
        );
      }
      await _repository.recordSuccess(keyId);
    } else {
      final reason = result.cooldownReason ?? AiCooldownReason.rateLimit;
      final isAuth = reason == AiCooldownReason.authError;
      final cooldown = switch (reason) {
        AiCooldownReason.dailyQuota => _clock().add(
          computeDailyCooldownDuration(_clock()),
        ),
        AiCooldownReason.noCredits => _clock().add(noCreditsCooldown),
        AiCooldownReason.rateLimit ||
        AiCooldownReason.serverError => _clock().add(
          computeCooldownDuration(
            nextFailureCount: key.consecutiveFailures + 1,
          ),
        ),
        AiCooldownReason.authError || AiCooldownReason.none => null,
      };
      await _repository.recordFailure(
        id: keyId,
        errorCode: result.errorCode ?? 'UNKNOWN',
        cooldownReason: isAuth ? AiCooldownReason.authError : reason,
        cooldownUntil: isAuth ? null : cooldown,
        incrementRequests: true,
      );
    }

    return result;
  }

  /// Verifies a draft key (and runs live `/models` discovery + tier detection).
  Future<AiHealthCheckResult> testDraftKey({
    required AiProvider provider,
    required String rawApiKey,
    String? modelId,
    String? customBaseUrl,
    bool discoverModels = true,
    CancelToken? cancelToken,
  }) async {
    final cleanCustom = customBaseUrl?.trim();
    final hasCustom = cleanCustom != null && cleanCustom.isNotEmpty;
    final isLocal = hasCustom && isLocalEndpointUrl(cleanCustom);
    final trimmed = rawApiKey.trim();

    if (!isLocal && trimmed.length < 4) {
      return AiHealthCheckResult(
        success: false,
        latencyMs: 0,
        provider: provider,
        modelId: modelId ?? provider.defaultModelId,
        checkedAt: _clock(),
        errorCode: 'INVALID_INPUT',
        message: 'Paste a valid API key first.',
      );
    }

    if (discoverModels && _discoveryService != null) {
      final discovery = await _discoveryService.discoverAndProbe(
        provider: provider,
        rawApiKey: trimmed,
        customBaseUrl: hasCustom ? cleanCustom : null,
        cancelToken: cancelToken,
      );
      if (discovery.success) {
        final chosenModel = (modelId != null && modelId.trim().isNotEmpty)
            ? modelId.trim()
            : (discovery.suggestedDefaultModel ?? provider.defaultModelId);
        return AiHealthCheckResult(
          success: true,
          latencyMs: discovery.latencyMs,
          provider: provider,
          modelId: chosenModel,
          checkedAt: discovery.syncedAt,
          detectedTier: discovery.detectedTier,
          discoveredModels: discovery.discoveredModels,
          supportsAudioTranscription: discovery.supportsAudioTranscription,
          message: discovery.message,
        );
      }
      return AiHealthCheckResult(
        success: false,
        latencyMs: discovery.latencyMs,
        provider: provider,
        modelId: modelId ?? provider.defaultModelId,
        checkedAt: discovery.syncedAt,
        errorCode: discovery.errorCode,
        cooldownReason: discovery.cooldownReason,
        message: SecretRedactor.redact(
          discovery.message,
          secrets: trimmed.isEmpty ? const [] : [trimmed],
        ),
      );
    }

    final adapter = _adapters[provider];
    if (adapter == null) {
      return AiHealthCheckResult(
        success: false,
        latencyMs: 0,
        provider: provider,
        modelId: modelId ?? provider.defaultModelId,
        checkedAt: _clock(),
        errorCode: 'NO_ADAPTER',
        message: 'This provider is not available right now.',
      );
    }

    final cleanModel = (modelId == null || modelId.trim().isEmpty)
        ? provider.defaultModelId
        : modelId.trim();
    final draftKey = AiProviderKey(
      id: 'draft-health-check',
      provider: provider,
      label: provider.displayName,
      modelId: cleanModel,
      maskedSuffix: trimmed.isEmpty ? '' : SecretRedactor.maskSuffix(trimmed),
      priorityOrder: 0,
      isEnabled: true,
      cooldownUntil: null,
      consecutiveFailures: 0,
      totalRequests: 0,
      lastErrorCode: null,
      createdAt: _clock(),
      customBaseUrl: hasCustom ? cleanCustom : null,
      detectedTier: isLocal ? AiKeyTier.local : AiKeyTier.unknown,
    );

    final result = await adapter.ping(
      key: draftKey,
      apiKey: trimmed,
      cancelToken: cancelToken,
    );
    return AiHealthCheckResult(
      success: result.success,
      latencyMs: result.latencyMs,
      provider: result.provider,
      modelId: result.modelId,
      checkedAt: result.checkedAt,
      errorCode: result.errorCode,
      cooldownReason: result.cooldownReason,
      detectedTier: result.detectedTier,
      discoveredModels: result.discoveredModels,
      supportsAudioTranscription: result.supportsAudioTranscription,
      message: SecretRedactor.redact(
        result.message,
        secrets: trimmed.isEmpty ? const [] : [trimmed],
      ),
    );
  }

  /// Derives a plain, compact status summary for the UI header banner.
  AiPoolStatus buildPoolStatus(List<AiProviderKey> keys, {DateTime? now}) {
    final evalTime = now ?? _clock();
    var readyCount = 0;
    var cooldownCount = 0;
    var dailyLimitCount = 0;
    var noCreditsCount = 0;
    var authErrorCount = 0;
    var disabledCount = 0;
    var missingSecretCount = 0;
    DateTime? soonestRetryAt;

    for (final key in keys) {
      final health = key.healthAt(evalTime);
      switch (health) {
        case AiKeyHealth.ready:
          readyCount++;
        case AiKeyHealth.cooldown:
          cooldownCount++;
          if (key.cooldownReason == AiCooldownReason.dailyQuota) {
            dailyLimitCount++;
          } else if (key.cooldownReason == AiCooldownReason.noCredits) {
            noCreditsCount++;
          }
          final until = key.cooldownUntil;
          if (until != null &&
              (soonestRetryAt == null || until.isBefore(soonestRetryAt))) {
            soonestRetryAt = until;
          }
        case AiKeyHealth.authError:
          authErrorCount++;
        case AiKeyHealth.missingSecret:
          missingSecretCount++;
        case AiKeyHealth.disabled:
          disabledCount++;
      }
    }

    return AiPoolStatus(
      evaluatedAt: evalTime,
      totalCount: keys.length,
      readyCount: readyCount,
      cooldownCount: cooldownCount,
      dailyLimitCount: dailyLimitCount,
      noCreditsCount: noCreditsCount,
      authErrorCount: authErrorCount,
      disabledCount: disabledCount,
      missingSecretCount: missingSecretCount,
      soonestRetryAt: soonestRetryAt,
    );
  }

  /// Exposes the ranked model list for a key (also used by tests).
  List<String> selectModelsForKey(
    AiProviderKey key,
    AiTaskTier taskTier, {
    DateTime? now,
  }) => _selectModelsForKey(key, taskTier, now ?? _clock());

  Future<String?> _readUsableSecret(AiProviderKey key) async {
    final secret = await _repository.readSecret(key.id);
    if (secret != null && secret.trim().isNotEmpty) return secret.trim();
    if (key.isLocalEndpoint) return '';
    return null;
  }

  List<AiProviderKey> _rankHealthyKeys(
    List<AiProviderKey> keys, {
    required AiCompletionRequest request,
    required int estimatedTokens,
    required DateTime now,
  }) {
    final healthy = keys
        .where((key) => key.healthAt(now) == AiKeyHealth.ready)
        .toList();
    if (healthy.isEmpty) return const [];

    final isLargePayload = estimatedTokens > largePayloadTokenThreshold;
    final isFastShort = request.taskTier == AiTaskTier.fast && !isLargePayload;

    int scoreKey(AiProviderKey key) {
      var score = 0;
      if (request.preferredProvider != null &&
          key.provider == request.preferredProvider) {
        score += 1000;
      }

      // Proactive rate-limit header deprioritization.
      final nearLimit = _telemetry.isNearExhaustion(
        key.id,
        estimatedTokens: estimatedTokens,
        now: now,
      );
      if (nearLimit) {
        score -= 500;
      }

      if (isLargePayload) {
        // Favor high-TPM keys ahead of tight free tiers (e.g. Groq free 8K TPM).
        score += key.provider.internalDefaultTpmHint >= 100000 ? 120 : -80;
        if (key.provider == AiProvider.gemini) score += 40;
      } else if (isFastShort) {
        // Favor fast high-RPM providers (Groq or Flash-Lite Gemini) first.
        if (key.provider == AiProvider.groq) score += 60;
        if (key.provider == AiProvider.gemini &&
            key.effectiveTier == AiKeyTier.free) {
          score += 20;
        }
      }

      return score;
    }

    healthy.sort((a, b) {
      final scoreDiff = scoreKey(b).compareTo(scoreKey(a));
      if (scoreDiff != 0) return scoreDiff;
      final priorityDiff = a.priorityOrder.compareTo(b.priorityOrder);
      if (priorityDiff != 0) return priorityDiff;
      return a.createdAt.compareTo(b.createdAt);
    });

    return healthy;
  }

  List<String> _selectModelsForKey(
    AiProviderKey key,
    AiTaskTier taskTier,
    DateTime now,
  ) {
    final blocked = _unavailableModelsByKey[key.id];
    bool isAvailable(String id) {
      final until = blocked?[id];
      if (until == null) return true;
      return !until.isAfter(now);
    }

    final catalog = key.discoveredModels.isNotEmpty
        ? key.discoveredModels
        : key.provider.fallbackModels;

    final restrictToFree =
        !key.isLocalEndpoint &&
        (key.effectiveTier == AiKeyTier.free ||
            key.routingPreference == AiRoutingPreference.freeOnly);

    final eligibleCatalog = restrictToFree
        ? catalog.where((m) => m.isFree).toList()
        : [...catalog];

    final pool = eligibleCatalog.isNotEmpty ? eligibleCatalog : [...catalog];

    pool.sort((a, b) {
      return switch (taskTier) {
        AiTaskTier.deep => b.rankHint.compareTo(a.rankHint),
        AiTaskTier.fast => _fastModelScore(b).compareTo(_fastModelScore(a)),
        AiTaskTier.balanced => _balancedModelScore(
          b,
        ).compareTo(_balancedModelScore(a)),
      };
    });

    final orderedIds = <String>[];
    void addUnique(String id) {
      final clean = id.trim();
      if (clean.isEmpty || orderedIds.contains(clean) || !isAvailable(clean)) {
        return;
      }
      orderedIds.add(clean);
    }

    if (!key.autoSelectModel &&
        key.preferredModelOverride?.trim().isNotEmpty == true) {
      addUnique(key.preferredModelOverride!);
    }

    for (final model in pool) {
      addUnique(model.modelId);
    }
    if (orderedIds.isEmpty) {
      addUnique(key.modelId);
      addUnique(key.provider.defaultModelId);
    }
    return orderedIds;
  }

  static int _fastModelScore(AiDiscoveredModel model) {
    final lower = model.modelId.toLowerCase();
    var score = 100 - model.rankHint;
    if (lower.contains('flash-lite') ||
        lower.contains('8b-instant') ||
        lower.contains('lightning') ||
        lower.contains('mini') ||
        lower.contains('haiku') ||
        lower == 'openrouter/free') {
      score += 60;
    }
    return score;
  }

  static int _balancedModelScore(AiDiscoveredModel model) {
    final lower = model.modelId.toLowerCase();
    var score = model.rankHint;
    if (lower.contains('hydrogen') ||
        lower.contains('3.8-flash') ||
        lower.contains('70b') ||
        lower.contains('sol') ||
        lower.contains('terra') ||
        lower.contains('sonnet') ||
        lower == 'openrouter/free') {
      score += 30;
    }
    return score;
  }

  void _markModelUnavailable(String keyId, String modelId, DateTime now) {
    final bucket = _unavailableModelsByKey.putIfAbsent(keyId, () => {});
    bucket[modelId] = now.add(modelUnavailableTtl);
  }

  Future<void> _recordClassifiedCooldown(
    AiProviderKey key,
    AiAdapterException error,
  ) async {
    final now = _clock();
    final Duration cooldown;
    final AiCooldownReason reason = error.cooldownReason;

    switch (error.category) {
      case AiErrorCategory.dailyQuota:
        cooldown = computeDailyCooldownDuration(
          now,
          retryAfter: error.retryAfter,
        );
      case AiErrorCategory.quotaExhausted:
        cooldown = noCreditsCooldown;
      case AiErrorCategory.rateLimit:
        cooldown = computeCooldownDuration(
          nextFailureCount: key.consecutiveFailures + 1,
          retryAfter: error.retryAfter,
        );
      case AiErrorCategory.serverError:
      case AiErrorCategory.timeout:
      case AiErrorCategory.network:
        cooldown = error.retryAfter ?? const Duration(seconds: 60);
      default:
        cooldown = const Duration(seconds: 60);
    }

    await _repository.recordFailure(
      id: key.id,
      errorCode: error.safeErrorCode,
      cooldownReason: reason,
      cooldownUntil: now.add(cooldown),
      incrementRequests: true,
    );
  }

  String _computeRequestKey(AiCompletionRequest request) {
    final buffer = StringBuffer()
      ..write(request.taskTier.name)
      ..write('|')
      ..write(request.expectJson)
      ..write('|')
      ..write(request.preferredProvider?.storageKey ?? '')
      ..write('|')
      ..write(request.systemPrompt ?? '')
      ..write('|')
      ..write(request.jsonSchemaHint ?? '');
    for (final m in request.messages) {
      buffer
        ..write('|')
        ..write(m.role.name)
        ..write(':')
        ..write(m.content);
    }
    final text = buffer.toString();
    // Fast deterministic FNV-1a 64-bit style digest (no external crypto dep).
    var hashA = 0x811c9dc5;
    var hashB = 0x9e3779b9;
    for (var i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      hashA = ((hashA ^ code) * 0x01000193) & 0xFFFFFFFF;
      hashB = ((hashB ^ (code + i)) * 0x85ebca6b) & 0xFFFFFFFF;
    }
    return '${hashA.toRadixString(16)}_${hashB.toRadixString(16)}_${text.length}';
  }

  void _writeCache(
    String key,
    AiCompletionResponse response,
    DateTime expiresAt,
  ) {
    _cache.remove(key);
    _cache[key] = _CachedResponse(response: response, expiresAt: expiresAt);
    while (_cache.length > maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  AiAllKeysUnavailableException _buildUnavailableException(
    List<AiProviderKey> keys,
    DateTime now, {
    String? lastErrorCode,
  }) {
    final status = buildPoolStatus(keys, now: now);
    final String message;

    if (status.dailyLimitCount > 0 && status.readyCount == 0) {
      message = 'Daily limits reached on your keys. Add a backup key or try again after reset.';
    } else if (status.noCreditsCount > 0 &&
        status.cooldownCount == status.noCreditsCount) {
      message = 'No credits left on your active keys. Add a free Gemini or Groq key to keep writing.';
    } else if (status.cooldownCount > 0 && status.soonestRetryAt != null) {
      final secs =
          (status.soonestRetryAt!.difference(now).inMilliseconds / 1000)
              .ceil()
              .clamp(1, 86400);
      final waitText = secs < 60 ? '${secs}s' : '${(secs / 60).ceil()}m';
      message =
          'All keys are paused briefly. Next one is ready in about $waitText.';
    } else if (status.authErrorCount > 0 || status.missingSecretCount > 0) {
      message = 'Check your saved keys in Settings to keep writing with AI.';
    } else if (status.disabledCount == status.totalCount) {
      message = 'All keys are turned off. Turn one on in Settings.';
    } else {
      message = 'No ready AI key right now. Check your keys in Settings.';
    }

    return AiAllKeysUnavailableException(
      message: message,
      cooldownCount: status.cooldownCount,
      authErrorCount: status.authErrorCount,
      disabledCount: status.disabledCount,
      missingSecretCount: status.missingSecretCount,
      soonestRetryAt: status.soonestRetryAt,
      lastErrorCode: lastErrorCode,
    );
  }
}
