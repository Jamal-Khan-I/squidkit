import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../data/adapters/ai_provider_adapter.dart';
import '../data/adapters/anthropic_adapter.dart';
import '../data/adapters/gemini_adapter.dart';
import '../data/adapters/openai_compatible_adapter.dart';
import '../data/ai_key_repository.dart';
import '../data/ai_model_discovery_service.dart';
import '../data/ai_rate_limit_telemetry.dart';
import '../data/ai_router_service.dart';
import '../data/secure_key_vault.dart';
import '../domain/ai_models.dart';

final secureKeyVaultProvider = Provider<SecureKeyVault>((ref) {
  return FlutterSecureKeyVault();
});

final aiDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 45),
      headers: const {'accept': 'application/json'},
    ),
  );
  ref.onDispose(() => dio.close(force: false));
  return dio;
});

final aiClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final aiRateLimitTelemetryProvider = Provider<AiRateLimitTelemetry>((ref) {
  return AiRateLimitTelemetry();
});

final aiModelDiscoveryServiceProvider = Provider<AiModelDiscoveryService>((
  ref,
) {
  final dio = ref.watch(aiDioProvider);
  final clock = ref.watch(aiClockProvider);
  return AiModelDiscoveryService(dio: dio, clock: clock);
});

final aiAdaptersProvider = Provider<Map<AiProvider, AiProviderAdapter>>((ref) {
  final dio = ref.watch(aiDioProvider);
  return {
    AiProvider.gemini: GeminiAdapter(dio: dio),
    AiProvider.openai: OpenAiCompatibleAdapter(
      provider: AiProvider.openai,
      dio: dio,
    ),
    AiProvider.anthropic: AnthropicAdapter(dio: dio),
    AiProvider.groq: OpenAiCompatibleAdapter(
      provider: AiProvider.groq,
      dio: dio,
    ),
    AiProvider.openrouter: OpenAiCompatibleAdapter(
      provider: AiProvider.openrouter,
      dio: dio,
    ),
  };
});

final aiKeyRepositoryProvider = Provider<AiKeyRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final vault = ref.watch(secureKeyVaultProvider);
  return AiKeyRepository(database: db, vault: vault);
});

final aiRouterServiceProvider = Provider<AiRouterService>((ref) {
  final repo = ref.watch(aiKeyRepositoryProvider);
  final adapters = ref.watch(aiAdaptersProvider);
  final discovery = ref.watch(aiModelDiscoveryServiceProvider);
  final telemetry = ref.watch(aiRateLimitTelemetryProvider);
  final clock = ref.watch(aiClockProvider);
  return AiRouterService(
    repository: repo,
    adapters: adapters,
    discoveryService: discovery,
    telemetry: telemetry,
    clock: clock,
  );
});

final aiKeysStreamProvider = StreamProvider<List<AiProviderKey>>((ref) {
  final repo = ref.watch(aiKeyRepositoryProvider);
  return repo.watchKeys();
});

@immutable
class AiEngineUiState {
  const AiEngineUiState({
    this.testingKeyIds = const {},
    this.lastResults = const {},
    this.isSaving = false,
  });

  final Set<String> testingKeyIds;
  final Map<String, AiHealthCheckResult> lastResults;
  final bool isSaving;

  AiEngineUiState copyWith({
    Set<String>? testingKeyIds,
    Map<String, AiHealthCheckResult>? lastResults,
    bool? isSaving,
  }) {
    return AiEngineUiState(
      testingKeyIds: testingKeyIds ?? this.testingKeyIds,
      lastResults: lastResults ?? this.lastResults,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}

class AiEngineController extends Notifier<AiEngineUiState> {
  @override
  AiEngineUiState build() => const AiEngineUiState();

  Future<AiProviderKey> addKey({
    required AiProvider provider,
    required String rawApiKey,
    String? modelId,
    String? label,
    AiRoutingPreference routingPreference = AiRoutingPreference.autoBest,
    bool autoSelectModel = true,
    String? preferredModelOverride,
    String? customBaseUrl,
    List<AiDiscoveredModel> discoveredModels = const [],
    AiKeyTier? detectedTier,
    bool supportsAudioTranscription = false,
    DateTime? lastSyncedAt,
  }) async {
    state = state.copyWith(isSaving: true);
    try {
      final repo = ref.read(aiKeyRepositoryProvider);
      return await repo.addKey(
        provider: provider,
        rawApiKey: rawApiKey,
        modelId: modelId,
        label: label,
        routingPreference: routingPreference,
        autoSelectModel: autoSelectModel,
        preferredModelOverride: preferredModelOverride,
        customBaseUrl: customBaseUrl,
        discoveredModels: discoveredModels,
        detectedTier: detectedTier,
        supportsAudioTranscription: supportsAudioTranscription,
        lastSyncedAt: lastSyncedAt,
      );
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isSaving: false);
      }
    }
  }

  Future<AiProviderKey> updateKey({
    required String id,
    AiProvider? provider,
    String? label,
    String? modelId,
    bool? isEnabled,
    String? replacementRawApiKey,
    AiRoutingPreference? routingPreference,
    bool? autoSelectModel,
    String? preferredModelOverride,
    bool clearPreferredModelOverride = false,
    String? customBaseUrl,
    bool clearCustomBaseUrl = false,
    List<AiDiscoveredModel>? discoveredModels,
    AiKeyTier? detectedTier,
    bool? supportsAudioTranscription,
    DateTime? lastSyncedAt,
  }) async {
    state = state.copyWith(isSaving: true);
    try {
      final repo = ref.read(aiKeyRepositoryProvider);
      final updated = await repo.updateKey(
        id: id,
        provider: provider,
        label: label,
        modelId: modelId,
        isEnabled: isEnabled,
        replacementRawApiKey: replacementRawApiKey,
        routingPreference: routingPreference,
        autoSelectModel: autoSelectModel,
        preferredModelOverride: preferredModelOverride,
        clearPreferredModelOverride: clearPreferredModelOverride,
        customBaseUrl: customBaseUrl,
        clearCustomBaseUrl: clearCustomBaseUrl,
        discoveredModels: discoveredModels,
        detectedTier: detectedTier,
        supportsAudioTranscription: supportsAudioTranscription,
        lastSyncedAt: lastSyncedAt,
      );
      ref.read(aiRouterServiceProvider).resetKeyRuntimeState(id);
      return updated;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isSaving: false);
      }
    }
  }

  Future<void> toggleEnabled(String id, bool enabled) async {
    final repo = ref.read(aiKeyRepositoryProvider);
    await repo.setEnabled(id, enabled);
    if (!ref.mounted) return;
  }

  Future<void> reorder(
    List<AiProviderKey> current,
    int oldIndex,
    int newIndex,
  ) async {
    if (oldIndex < 0 ||
        oldIndex >= current.length ||
        newIndex < 0 ||
        newIndex >= current.length ||
        newIndex == oldIndex) {
      return;
    }
    final reordered = [...current];
    final item = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, item);

    final repo = ref.read(aiKeyRepositoryProvider);
    await repo.reorderKeys(reordered.map((k) => k.id).toList(growable: false));
    if (!ref.mounted) return;
  }

  Future<void> deleteKey(String id) async {
    final repo = ref.read(aiKeyRepositoryProvider);
    await repo.deleteKey(id);
    if (!ref.mounted) return;
    ref.read(aiRouterServiceProvider).resetKeyRuntimeState(id);
    final nextResults = {...state.lastResults}..remove(id);
    final nextTesting = {...state.testingKeyIds}..remove(id);
    state = state.copyWith(
      lastResults: nextResults,
      testingKeyIds: nextTesting,
    );
  }

  Future<AiHealthCheckResult> testSavedKey(String keyId) async {
    state = state.copyWith(testingKeyIds: {...state.testingKeyIds, keyId});
    try {
      final router = ref.read(aiRouterServiceProvider);
      final result = await router.testSavedKey(keyId);
      if (ref.mounted) {
        state = state.copyWith(
          lastResults: {...state.lastResults, keyId: result},
        );
      }
      return result;
    } finally {
      if (ref.mounted) {
        final nextTesting = {...state.testingKeyIds}..remove(keyId);
        state = state.copyWith(testingKeyIds: nextTesting);
      }
    }
  }

  Future<AiHealthCheckResult> testDraftKey({
    required AiProvider provider,
    required String rawApiKey,
    String? modelId,
    String? customBaseUrl,
    CancelToken? cancelToken,
  }) async {
    final router = ref.read(aiRouterServiceProvider);
    return router.testDraftKey(
      provider: provider,
      rawApiKey: rawApiKey,
      modelId: modelId,
      customBaseUrl: customBaseUrl,
      cancelToken: cancelToken,
    );
  }
}

final aiEngineControllerProvider =
    NotifierProvider<AiEngineController, AiEngineUiState>(
      AiEngineController.new,
    );
