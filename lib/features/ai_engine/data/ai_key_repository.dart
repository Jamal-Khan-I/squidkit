import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/ai_models.dart';
import 'secret_redactor.dart';
import 'secure_key_vault.dart';

/// Repository combining non-sensitive Drift metadata with encrypted raw API
/// keys stored exclusively in [SecureKeyVault].
class AiKeyRepository {
  AiKeyRepository({
    required AppDatabase database,
    required this._vault,
    Uuid? uuid,
  }) : _db = database,
       _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final SecureKeyVault _vault;
  final Uuid _uuid;

  Stream<List<AiProviderKey>> watchKeys() {
    return _db.watchAiProviderKeys().map(
      (rows) => rows.map(_mapRow).toList(growable: false),
    );
  }

  Future<List<AiProviderKey>> getKeys() async {
    final rows = await _db.getAiProviderKeys();
    return rows.map(_mapRow).toList(growable: false);
  }

  Future<AiProviderKey?> getKeyById(String id) async {
    final row = await _db.getAiProviderKeyById(id);
    return row == null ? null : _mapRow(row);
  }

  Future<String?> readSecret(String keyId) {
    return _vault.readKey(keyId);
  }

  /// Persists the raw key in [SecureKeyVault] (skipped strictly when targeting
  /// a local server with an empty key), then writes non-sensitive metadata to Drift.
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
    final cleanCustom = customBaseUrl?.trim();
    final hasCustom = cleanCustom != null && cleanCustom.isNotEmpty;
    final isLocal = hasCustom && isLocalEndpointUrl(cleanCustom);
    final trimmedKey = rawApiKey.trim();

    if (!isLocal && trimmedKey.length < 4) {
      throw ArgumentError('API key must be at least 4 characters.');
    }

    final cleanModel = (modelId == null || modelId.trim().isEmpty)
        ? (preferredModelOverride?.trim().isNotEmpty == true
              ? preferredModelOverride!.trim()
              : provider.defaultModelId)
        : modelId.trim();

    final id = _uuid.v4();
    final existingCount = (await _db.getAiProviderKeys())
        .where((row) => row.provider == provider.storageKey)
        .length;
    final defaultLabel = isLocal
        ? 'Local Server ${existingCount + 1}'
        : '${provider.displayName} ${existingCount + 1}';
    final cleanLabel = (label == null || label.trim().isEmpty)
        ? defaultLabel
        : label.trim();
    final suffix = trimmedKey.isEmpty
        ? ''
        : SecretRedactor.maskSuffix(trimmedKey);
    final priority = await _db.getNextAiKeyPriorityOrder();
    final now = DateTime.now();

    final tier =
        detectedTier ??
        (isLocal
            ? AiKeyTier.local
            : (hasCustom ? AiKeyTier.unknown : AiKeyTier.unknown));

    if (trimmedKey.isNotEmpty) {
      await _vault.saveKey(id, trimmedKey);
    }

    try {
      await _db.insertAiProviderKey(
        AiProviderKeysCompanion.insert(
          id: id,
          provider: provider.storageKey,
          label: cleanLabel,
          modelId: cleanModel,
          maskedSuffix: suffix,
          priorityOrder: Value(priority),
          createdAt: Value(now),
          discoveredModelsJson: Value(
            AiDiscoveredModel.encodeList(discoveredModels),
          ),
          detectedTier: Value(tier.storageKey),
          routingPreference: Value(routingPreference.storageKey),
          autoSelectModel: Value(autoSelectModel),
          preferredModelOverride: Value(
            preferredModelOverride?.trim().isNotEmpty == true
                ? preferredModelOverride!.trim()
                : null,
          ),
          customBaseUrl: Value(hasCustom ? cleanCustom : null),
          supportsAudioTranscription: Value(supportsAudioTranscription),
          cooldownReason: const Value('none'),
          lastSyncedAt: Value(lastSyncedAt),
        ),
      );
    } catch (_) {
      if (trimmedKey.isNotEmpty) {
        await _vault.deleteKey(id);
      }
      rethrow;
    }

    return (await getKeyById(id))!;
  }

  /// Updates key metadata and optionally replaces the stored raw API key.
  /// Replacing the raw key clears stale cooldown and auth error states.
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
    final existing = await getKeyById(id);
    if (existing == null) {
      throw StateError('AI provider key not found.');
    }

    String? newSuffix;
    var clearHealth = false;
    final cleanReplacement = replacementRawApiKey?.trim();
    if (cleanReplacement != null && cleanReplacement.isNotEmpty) {
      if (cleanReplacement.length < 4) {
        throw ArgumentError('API key must be at least 4 characters.');
      }
      await _vault.saveKey(id, cleanReplacement);
      newSuffix = SecretRedactor.maskSuffix(cleanReplacement);
      clearHealth = true;
    } else if (modelId != null && modelId.trim() != existing.modelId) {
      clearHealth = existing.lastErrorCode == '404';
    }

    final cleanModel = modelId?.trim();
    final cleanLabel = label?.trim();
    final cleanBaseUrl = customBaseUrl?.trim();

    await _db.updateAiProviderKeyMetadata(
      id: id,
      provider: provider?.storageKey,
      label: (cleanLabel != null && cleanLabel.isNotEmpty) ? cleanLabel : null,
      modelId: (cleanModel != null && cleanModel.isNotEmpty)
          ? cleanModel
          : null,
      maskedSuffix: newSuffix,
      isEnabled: isEnabled,
      discoveredModelsJson: discoveredModels != null
          ? AiDiscoveredModel.encodeList(discoveredModels)
          : null,
      detectedTier: detectedTier?.storageKey,
      routingPreference: routingPreference?.storageKey,
      autoSelectModel: autoSelectModel,
      preferredModelOverride: preferredModelOverride?.trim(),
      clearPreferredModelOverride: clearPreferredModelOverride,
      customBaseUrl: (cleanBaseUrl != null && cleanBaseUrl.isNotEmpty)
          ? cleanBaseUrl
          : null,
      clearCustomBaseUrl: clearCustomBaseUrl,
      supportsAudioTranscription: supportsAudioTranscription,
      lastSyncedAt: lastSyncedAt,
      clearHealthState: clearHealth,
    );

    return (await getKeyById(id))!;
  }

  Future<void> setEnabled(String id, bool enabled) {
    return _db.updateAiProviderKeyMetadata(id: id, isEnabled: enabled);
  }

  Future<void> reorderKeys(List<String> orderedIds) {
    return _db.reorderAiProviderKeys(orderedIds);
  }

  Future<void> deleteKey(String id) async {
    await _db.deleteAiProviderKey(id);
    await _vault.deleteKey(id);
  }

  Future<void> recordSuccess(String id) {
    return _db.recordAiKeySuccess(id);
  }

  Future<void> recordFailure({
    required String id,
    required String errorCode,
    AiCooldownReason cooldownReason = AiCooldownReason.rateLimit,
    DateTime? cooldownUntil,
    bool incrementRequests = false,
  }) {
    return _db.recordAiKeyFailure(
      id: id,
      errorCode: errorCode,
      cooldownReason: cooldownReason.storageKey,
      cooldownUntil: cooldownUntil,
      incrementRequests: incrementRequests,
    );
  }

  Future<void> clearHealth(String id) {
    return _db.clearAiKeyHealth(id);
  }

  static AiProviderKey _mapRow(AiProviderKeyRow row) {
    return AiProviderKey(
      id: row.id,
      provider: AiProvider.fromStorageKey(row.provider),
      label: row.label,
      modelId: row.modelId,
      maskedSuffix: row.maskedSuffix,
      priorityOrder: row.priorityOrder,
      isEnabled: row.isEnabled,
      cooldownUntil: row.cooldownUntil,
      consecutiveFailures: row.consecutiveFailures,
      totalRequests: row.totalRequests,
      lastErrorCode: row.lastErrorCode,
      createdAt: row.createdAt,
      discoveredModels: AiDiscoveredModel.decodeList(row.discoveredModelsJson),
      detectedTier: AiKeyTier.fromStorageKey(row.detectedTier),
      routingPreference: AiRoutingPreference.fromStorageKey(
        row.routingPreference,
      ),
      autoSelectModel: row.autoSelectModel,
      preferredModelOverride: row.preferredModelOverride,
      customBaseUrl: row.customBaseUrl,
      supportsAudioTranscription: row.supportsAudioTranscription,
      cooldownReason: AiCooldownReason.fromStorageKey(row.cooldownReason),
      lastSyncedAt: row.lastSyncedAt,
    );
  }
}
