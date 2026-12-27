import 'package:dio/dio.dart';

import '../domain/ai_models.dart';
import 'ai_http_error_mapper.dart';
import 'adapters/anthropic_adapter.dart';

/// Result of live `/models` discovery and automatic Paid/Free tier detection.
class AiModelDiscoveryResult {
  const AiModelDiscoveryResult({
    required this.success,
    required this.detectedTier,
    required this.discoveredModels,
    required this.supportsAudioTranscription,
    required this.syncedAt,
    required this.latencyMs,
    required this.message,
    this.suggestedDefaultModel,
    this.errorCode,
    this.cooldownReason,
  });

  final bool success;
  final AiKeyTier detectedTier;
  final List<AiDiscoveredModel> discoveredModels;
  final bool supportsAudioTranscription;
  final DateTime syncedAt;
  final int latencyMs;
  final String message;
  final String? suggestedDefaultModel;
  final String? errorCode;
  final AiCooldownReason? cooldownReason;
}

/// Live provider `/models` discovery + Paid/Free tier detection service.
///
/// Queries the provider's official model catalog on `Test key` / `Save key` /
/// `Refresh models` so Squidkit never relies on stale hardcoded model chips.
class AiModelDiscoveryService {
  AiModelDiscoveryService({required this._dio, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Dio _dio;
  final DateTime Function() _clock;

  static const Duration _discoveryTimeout = Duration(seconds: 12);

  Future<AiModelDiscoveryResult> discoverAndProbe({
    required AiProvider provider,
    required String rawApiKey,
    String? customBaseUrl,
    CancelToken? cancelToken,
  }) async {
    final stopwatch = Stopwatch()..start();
    final syncedAt = _clock();
    final trimmedKey = rawApiKey.trim();
    final cleanCustom = customBaseUrl?.trim();
    final hasCustom = cleanCustom != null && cleanCustom.isNotEmpty;

    try {
      if (hasCustom) {
        return await _discoverOpenAiCompatible(
          provider: provider,
          baseUrl: cleanCustom,
          apiKey: trimmedKey,
          isCustomEndpoint: true,
          syncedAt: syncedAt,
          stopwatch: stopwatch,
          cancelToken: cancelToken,
        );
      }

      if (trimmedKey.length < 4) {
        stopwatch.stop();
        return AiModelDiscoveryResult(
          success: false,
          detectedTier: AiKeyTier.unknown,
          discoveredModels: const [],
          supportsAudioTranscription: false,
          syncedAt: syncedAt,
          latencyMs: stopwatch.elapsedMilliseconds,
          errorCode: 'INVALID_INPUT',
          message: 'Paste a valid API key first.',
        );
      }

      return switch (provider) {
        AiProvider.gemini => await _discoverGemini(
          apiKey: trimmedKey,
          syncedAt: syncedAt,
          stopwatch: stopwatch,
          cancelToken: cancelToken,
        ),
        AiProvider.openrouter => await _discoverOpenRouter(
          apiKey: trimmedKey,
          syncedAt: syncedAt,
          stopwatch: stopwatch,
          cancelToken: cancelToken,
        ),
        AiProvider.groq => await _discoverOpenAiCompatible(
          provider: AiProvider.groq,
          baseUrl: AiProvider.groq.defaultBaseUrl,
          apiKey: trimmedKey,
          isCustomEndpoint: false,
          syncedAt: syncedAt,
          stopwatch: stopwatch,
          cancelToken: cancelToken,
        ),
        AiProvider.openai => await _discoverOpenAiCompatible(
          provider: AiProvider.openai,
          baseUrl: AiProvider.openai.defaultBaseUrl,
          apiKey: trimmedKey,
          isCustomEndpoint: false,
          syncedAt: syncedAt,
          stopwatch: stopwatch,
          cancelToken: cancelToken,
        ),
        AiProvider.anthropic => await _discoverAnthropic(
          apiKey: trimmedKey,
          syncedAt: syncedAt,
          stopwatch: stopwatch,
          cancelToken: cancelToken,
        ),
      };
    } on DioException catch (error) {
      stopwatch.stop();
      final mapped = AiHttpErrorMapper.fromDioException(
        error,
        apiKey: trimmedKey,
        now: _clock(),
      );
      return AiModelDiscoveryResult(
        success: false,
        detectedTier: hasCustom && isLocalEndpointUrl(cleanCustom)
            ? AiKeyTier.local
            : AiKeyTier.unknown,
        discoveredModels: const [],
        supportsAudioTranscription: false,
        syncedAt: syncedAt,
        latencyMs: stopwatch.elapsedMilliseconds,
        errorCode: mapped.safeErrorCode,
        cooldownReason: mapped.cooldownReason,
        message: mapped.message,
      );
    } catch (_) {
      stopwatch.stop();
      return AiModelDiscoveryResult(
        success: false,
        detectedTier: AiKeyTier.unknown,
        discoveredModels: const [],
        supportsAudioTranscription: false,
        syncedAt: syncedAt,
        latencyMs: stopwatch.elapsedMilliseconds,
        errorCode: 'UNKNOWN',
        message: 'Could not connect right now. Check your key and try again.',
      );
    }
  }

  Future<AiModelDiscoveryResult> _discoverGemini({
    required String apiKey,
    required DateTime syncedAt,
    required Stopwatch stopwatch,
    CancelToken? cancelToken,
  }) async {
    final root = AiProvider.gemini.defaultBaseUrl;
    final response = await _dio.get<Map<String, dynamic>>(
      '$root/models',
      options: Options(
        headers: {'x-goog-api-key': apiKey},
        sendTimeout: _discoveryTimeout,
        receiveTimeout: _discoveryTimeout,
      ),
      cancelToken: cancelToken,
    );

    final rawModels = response.data?['models'];
    final discovered = <AiDiscoveredModel>[];
    var supportsAudio = false;

    if (rawModels is List) {
      for (final entry in rawModels) {
        if (entry is! Map<String, dynamic>) continue;
        final methods = entry['supportedGenerationMethods'];
        final supportsGenerate =
            methods is List && methods.contains('generateContent');
        if (!supportsGenerate) continue;

        final rawName = (entry['name'] as String? ?? '').trim();
        final id = rawName.startsWith('models/')
            ? rawName.substring('models/'.length)
            : rawName;
        if (id.isEmpty || _isExcludedGeminiModel(id)) continue;

        final lower = id.toLowerCase();
        if (lower.contains('flash') ||
            lower.contains('pro') ||
            lower.contains('audio') ||
            lower.contains('transcribe')) {
          supportsAudio = true;
        }

        final isPaidOnly = _isGeminiPaidTierModel(lower);
        discovered.add(
          AiDiscoveredModel(
            modelId: id,
            displayName: (entry['displayName'] as String? ?? id).trim(),
            isFree: !isPaidOnly,
            supportsAudio:
                lower.contains('flash') ||
                lower.contains('pro') ||
                lower.contains('hydrogen') ||
                lower.contains('neon') ||
                lower.contains('carbon'),
            contextWindow: (entry['inputTokenLimit'] as num?)?.toInt(),
            rankHint: _rankGeminiModel(lower),
          ),
        );
      }
    }

    discovered.sort((a, b) => b.rankHint.compareTo(a.rankHint));

    // Tiny paid-tier probe against top available paid model (maxOutputTokens: 1).
    final probeModelId = _pickGeminiPaidProbe(discovered);
    final detectedTier = await _probeGeminiPaidTier(
      root: root,
      modelId: probeModelId,
      apiKey: apiKey,
      cancelToken: cancelToken,
    );

    stopwatch.stop();
    final eligible = detectedTier == AiKeyTier.paid
        ? discovered
        : discovered.where((m) => m.isFree).toList();
    final defaultModel = eligible.isNotEmpty
        ? eligible.first.modelId
        : (discovered.isNotEmpty
              ? discovered.first.modelId
              : AiProvider.gemini.defaultModelId);

    final tierWord = detectedTier == AiKeyTier.paid ? 'Paid' : 'Free';
    return AiModelDiscoveryResult(
      success: true,
      detectedTier: detectedTier,
      discoveredModels: discovered.isNotEmpty
          ? discovered
          : AiProvider.gemini.fallbackModels,
      supportsAudioTranscription: supportsAudio,
      syncedAt: syncedAt,
      latencyMs: stopwatch.elapsedMilliseconds,
      suggestedDefaultModel: defaultModel,
      message:
          'Connected · $tierWord tier detected (${discovered.length} models ready).',
    );
  }

  Future<AiKeyTier> _probeGeminiPaidTier({
    required String root,
    required String modelId,
    required String apiKey,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '$root/models/${Uri.encodeComponent(modelId)}:generateContent',
        data: const {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': 'ok'},
              ],
            },
          ],
          'generationConfig': {'maxOutputTokens': 1, 'temperature': 0},
        },
        options: Options(
          headers: {
            'x-goog-api-key': apiKey,
            'content-type': 'application/json',
          },
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
        ),
        cancelToken: cancelToken,
      );
      if (response.statusCode == 200) return AiKeyTier.paid;
      return AiKeyTier.free;
    } on DioException catch (error) {
      if (error.type == DioExceptionType.cancel) rethrow;
      final status = error.response?.statusCode;
      if (status == 403 || status == 429) {
        return AiKeyTier.free;
      }
      return AiKeyTier.free;
    }
  }

  Future<AiModelDiscoveryResult> _discoverOpenRouter({
    required String apiKey,
    required DateTime syncedAt,
    required Stopwatch stopwatch,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '${AiProvider.openrouter.defaultBaseUrl}/models',
      options: Options(
        headers: {'Authorization': 'Bearer $apiKey', 'X-Title': 'Squidkit'},
        sendTimeout: _discoveryTimeout,
        receiveTimeout: _discoveryTimeout,
      ),
      cancelToken: cancelToken,
    );

    final rawList = response.data?['data'];
    final discovered = <AiDiscoveredModel>[];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        final id = (item['id'] as String? ?? '').trim();
        if (id.isEmpty) continue;
        final pricing = item['pricing'];
        var isFree = id == 'openrouter/free' || id.endsWith(':free');
        if (!isFree && pricing is Map<String, dynamic>) {
          final prompt = _parsePrice(pricing['prompt']);
          final completion = _parsePrice(pricing['completion']);
          if (prompt != null &&
              completion != null &&
              prompt == 0 &&
              completion == 0) {
            isFree = true;
          }
        }
        discovered.add(
          AiDiscoveredModel(
            modelId: id,
            displayName: (item['name'] as String? ?? id).trim(),
            isFree: isFree,
            contextWindow: (item['context_length'] as num?)?.toInt(),
            rankHint: _rankOpenRouterModel(id, isFree: isFree),
          ),
        );
      }
    }

    // Prioritize openrouter/free and zero-cost models first when discovering.
    discovered.sort((a, b) {
      if (a.modelId == 'openrouter/free') return -1;
      if (b.modelId == 'openrouter/free') return 1;
      if (a.isFree != b.isFree) return a.isFree ? -1 : 1;
      return b.rankHint.compareTo(a.rankHint);
    });

    stopwatch.stop();
    final freeCount = discovered.where((m) => m.isFree).length;
    final defaultModel = discovered.isNotEmpty
        ? discovered.first.modelId
        : AiProvider.openrouter.defaultModelId;

    return AiModelDiscoveryResult(
      success: true,
      detectedTier: AiKeyTier.free,
      discoveredModels: discovered.isNotEmpty
          ? discovered.take(60).toList()
          : AiProvider.openrouter.fallbackModels,
      supportsAudioTranscription: false,
      syncedAt: syncedAt,
      latencyMs: stopwatch.elapsedMilliseconds,
      suggestedDefaultModel: defaultModel,
      message: 'Connected · $freeCount free backup models available.',
    );
  }

  Future<AiModelDiscoveryResult> _discoverOpenAiCompatible({
    required AiProvider provider,
    required String baseUrl,
    required String apiKey,
    required bool isCustomEndpoint,
    required DateTime syncedAt,
    required Stopwatch stopwatch,
    CancelToken? cancelToken,
  }) async {
    final normalized = baseUrl.replaceAll(RegExp(r'/+$'), '');
    final headers = <String, String>{
      if (apiKey.isNotEmpty) 'Authorization': 'Bearer $apiKey',
    };

    final response = await _dio.get<Map<String, dynamic>>(
      '$normalized/models',
      options: Options(
        headers: headers,
        sendTimeout: _discoveryTimeout,
        receiveTimeout: _discoveryTimeout,
      ),
      cancelToken: cancelToken,
    );

    final rawList = response.data?['data'];
    final discovered = <AiDiscoveredModel>[];
    var supportsAudio = false;

    if (rawList is List) {
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        final id = (item['id'] as String? ?? '').trim();
        if (id.isEmpty) continue;
        final lower = id.toLowerCase();

        if (lower.contains('whisper') || lower.contains('transcribe')) {
          supportsAudio = true;
          continue;
        }
        if (!isCustomEndpoint && _isExcludedOpenAiStyleModel(provider, lower)) {
          continue;
        }

        final isFree =
            isCustomEndpoint && isLocalEndpointUrl(baseUrl) ||
            provider == AiProvider.groq;
        discovered.add(
          AiDiscoveredModel(
            modelId: id,
            displayName: id,
            isFree: isFree,
            contextWindow: (item['context_window'] as num?)?.toInt(),
            rankHint: isCustomEndpoint
                ? 70
                : (provider == AiProvider.groq
                      ? _rankGroqModel(lower)
                      : _rankOpenAiModel(lower)),
          ),
        );
      }
    }

    discovered.sort((a, b) => b.rankHint.compareTo(a.rankHint));
    stopwatch.stop();

    final detectedTier = isCustomEndpoint
        ? (isLocalEndpointUrl(baseUrl) ? AiKeyTier.local : AiKeyTier.unknown)
        : (provider == AiProvider.groq ? AiKeyTier.free : AiKeyTier.paid);

    final defaultModel = discovered.isNotEmpty
        ? discovered.first.modelId
        : provider.defaultModelId;
    final audioNote = supportsAudio ? ' · Audio ready' : '';

    return AiModelDiscoveryResult(
      success: true,
      detectedTier: detectedTier,
      discoveredModels: discovered.isNotEmpty
          ? discovered.take(60).toList()
          : provider.fallbackModels,
      supportsAudioTranscription: supportsAudio,
      syncedAt: syncedAt,
      latencyMs: stopwatch.elapsedMilliseconds,
      suggestedDefaultModel: defaultModel,
      message: isCustomEndpoint
          ? 'Connected · ${discovered.length} models found$audioNote.'
          : 'Connected · ${detectedTier.badgeLabel} tier (${discovered.length} models$audioNote).',
    );
  }

  Future<AiModelDiscoveryResult> _discoverAnthropic({
    required String apiKey,
    required DateTime syncedAt,
    required Stopwatch stopwatch,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '${AiProvider.anthropic.defaultBaseUrl}/models',
      options: Options(
        headers: {
          'x-api-key': apiKey,
          'anthropic-version': AnthropicAdapter.apiVersion,
        },
        sendTimeout: _discoveryTimeout,
        receiveTimeout: _discoveryTimeout,
      ),
      cancelToken: cancelToken,
    );

    final rawList = response.data?['data'];
    final discovered = <AiDiscoveredModel>[];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        final id = (item['id'] as String? ?? '').trim();
        if (id.isEmpty || !id.toLowerCase().contains('claude')) continue;
        discovered.add(
          AiDiscoveredModel(
            modelId: id,
            displayName: (item['display_name'] as String? ?? id).trim(),
            isFree: false,
            rankHint: _rankAnthropicModel(id.toLowerCase()),
          ),
        );
      }
    }

    discovered.sort((a, b) => b.rankHint.compareTo(a.rankHint));
    stopwatch.stop();
    final defaultModel = discovered.isNotEmpty
        ? discovered.first.modelId
        : AiProvider.anthropic.defaultModelId;

    return AiModelDiscoveryResult(
      success: true,
      detectedTier: AiKeyTier.paid,
      discoveredModels: discovered.isNotEmpty
          ? discovered
          : AiProvider.anthropic.fallbackModels,
      supportsAudioTranscription: false,
      syncedAt: syncedAt,
      latencyMs: stopwatch.elapsedMilliseconds,
      suggestedDefaultModel: defaultModel,
      message: 'Connected · Paid tier (${discovered.length} models ready).',
    );
  }

  static bool _isExcludedGeminiModel(String id) {
    final lower = id.toLowerCase();
    const excluded = [
      'embedding',
      'aqa',
      'imagen',
      'veo',
      'tts',
      'live',
      'native-audio',
      'robotics',
      'computer-use',
      'learnlm',
      'bison',
      'gecko',
      'deprecated',
    ];
    for (final token in excluded) {
      if (lower.contains(token)) return true;
    }
    return false;
  }

  static bool _isGeminiPaidTierModel(String lower) {
    return lower.contains('neon') ||
        lower.contains('carbon') ||
        lower.contains('pro');
  }

  static String _pickGeminiPaidProbe(List<AiDiscoveredModel> discovered) {
    for (final preferred in const [
      'gemini-4-neon',
      'gemini-3.1-pro-preview',
      'gemini-3.1-pro',
      'gemini-4-carbon',
    ]) {
      for (final model in discovered) {
        if (model.modelId.toLowerCase().contains(preferred)) {
          return model.modelId;
        }
      }
    }
    for (final model in discovered) {
      if (_isGeminiPaidTierModel(model.modelId.toLowerCase())) {
        return model.modelId;
      }
    }
    return 'gemini-4-neon';
  }

  static int _rankGeminiModel(String lower) {
    if (lower.contains('neon')) return 100;
    if (lower.contains('carbon')) return 96;
    if (lower.contains('3.1-pro')) return 92;
    if (lower.contains('pro')) return 88;
    if (lower.contains('hydrogen')) return 82;
    if (lower.contains('3.8-flash')) return 78;
    if (lower.contains('flash-lite')) return 56;
    if (lower.contains('flash')) return 72;
    return 50;
  }

  static int _rankGroqModel(String lower) {
    if (lower.contains('70b')) return 80;
    if (lower.contains('120b')) return 82;
    if (lower.contains('27b') || lower.contains('32b')) return 74;
    if (lower.contains('8b-instant')) return 58;
    if (lower.contains('8b')) return 55;
    return 60;
  }

  static int _rankOpenAiModel(String lower) {
    // Prefer cost-efficient writing tiers ahead of ultra-expensive flagships.
    if (lower.contains('mini')) return 78;
    if (lower.contains('terra')) return 80;
    if (lower.contains('sol')) return 84;
    if (lower.contains('astra')) return 68;
    if (lower.contains('nano')) return 62;
    if (lower.contains('4o')) return 72;
    return 55;
  }

  static int _rankAnthropicModel(String lower) {
    // Prefer balanced/fast writing tiers ahead of ultra-expensive Opus unless pinned.
    if (lower.contains('sonnet')) return 86;
    if (lower.contains('haiku')) return 78;
    if (lower.contains('opus')) return 70;
    return 55;
  }

  static int _rankOpenRouterModel(String id, {required bool isFree}) {
    final lower = id.toLowerCase();
    if (lower == 'openrouter/free') return 95;
    if (lower.contains('ultra') || lower.contains('550b')) {
      return isFree ? 84 : 76;
    }
    if (lower.contains('lightning') || lower.contains('flash')) {
      return isFree ? 72 : 66;
    }
    if (lower.contains('qwen') ||
        lower.contains('gemma') ||
        lower.contains('llama')) {
      return isFree ? 74 : 62;
    }
    return isFree ? 60 : 50;
  }

  static bool _isExcludedOpenAiStyleModel(AiProvider provider, String lower) {
    const commonExcluded = [
      'embedding',
      'tts',
      'dall-e',
      'moderation',
      'realtime',
      'babbage',
      'davinci',
      'guard',
      'playai',
      'orpheus',
    ];
    for (final token in commonExcluded) {
      if (lower.contains(token)) return true;
    }
    if (provider == AiProvider.openai &&
        (lower.contains('audio') || lower.contains('image'))) {
      return true;
    }
    return false;
  }

  static double? _parsePrice(Object? raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }
}
