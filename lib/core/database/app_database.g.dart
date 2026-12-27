// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $AppPreferencesTable extends AppPreferences
    with TableInfo<$AppPreferencesTable, AppPreference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppPreferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _themeModeMeta = const VerificationMeta(
    'themeMode',
  );
  @override
  late final GeneratedColumn<String> themeMode = GeneratedColumn<String>(
    'theme_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('system'),
  );
  static const VerificationMeta _accentMeta = const VerificationMeta('accent');
  @override
  late final GeneratedColumn<String> accent = GeneratedColumn<String>(
    'accent',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('vermilion'),
  );
  static const VerificationMeta _hasCompletedWelcomeMeta =
      const VerificationMeta('hasCompletedWelcome');
  @override
  late final GeneratedColumn<bool> hasCompletedWelcome = GeneratedColumn<bool>(
    'has_completed_welcome',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("has_completed_welcome" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _hasCompletedOnboardingMeta =
      const VerificationMeta('hasCompletedOnboarding');
  @override
  late final GeneratedColumn<bool> hasCompletedOnboarding =
      GeneratedColumn<bool>(
        'has_completed_onboarding',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("has_completed_onboarding" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    themeMode,
    accent,
    hasCompletedWelcome,
    hasCompletedOnboarding,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppPreference> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('theme_mode')) {
      context.handle(
        _themeModeMeta,
        themeMode.isAcceptableOrUnknown(data['theme_mode']!, _themeModeMeta),
      );
    }
    if (data.containsKey('accent')) {
      context.handle(
        _accentMeta,
        accent.isAcceptableOrUnknown(data['accent']!, _accentMeta),
      );
    }
    if (data.containsKey('has_completed_welcome')) {
      context.handle(
        _hasCompletedWelcomeMeta,
        hasCompletedWelcome.isAcceptableOrUnknown(
          data['has_completed_welcome']!,
          _hasCompletedWelcomeMeta,
        ),
      );
    }
    if (data.containsKey('has_completed_onboarding')) {
      context.handle(
        _hasCompletedOnboardingMeta,
        hasCompletedOnboarding.isAcceptableOrUnknown(
          data['has_completed_onboarding']!,
          _hasCompletedOnboardingMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AppPreference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppPreference(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      themeMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_mode'],
      )!,
      accent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}accent'],
      )!,
      hasCompletedWelcome: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}has_completed_welcome'],
      )!,
      hasCompletedOnboarding: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}has_completed_onboarding'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AppPreferencesTable createAlias(String alias) {
    return $AppPreferencesTable(attachedDatabase, alias);
  }
}

class AppPreference extends DataClass implements Insertable<AppPreference> {
  final int id;
  final String themeMode;
  final String accent;
  final bool hasCompletedWelcome;
  final bool hasCompletedOnboarding;
  final DateTime updatedAt;
  const AppPreference({
    required this.id,
    required this.themeMode,
    required this.accent,
    required this.hasCompletedWelcome,
    required this.hasCompletedOnboarding,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['theme_mode'] = Variable<String>(themeMode);
    map['accent'] = Variable<String>(accent);
    map['has_completed_welcome'] = Variable<bool>(hasCompletedWelcome);
    map['has_completed_onboarding'] = Variable<bool>(hasCompletedOnboarding);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  AppPreferencesCompanion toCompanion(bool nullToAbsent) {
    return AppPreferencesCompanion(
      id: Value(id),
      themeMode: Value(themeMode),
      accent: Value(accent),
      hasCompletedWelcome: Value(hasCompletedWelcome),
      hasCompletedOnboarding: Value(hasCompletedOnboarding),
      updatedAt: Value(updatedAt),
    );
  }

  factory AppPreference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppPreference(
      id: serializer.fromJson<int>(json['id']),
      themeMode: serializer.fromJson<String>(json['themeMode']),
      accent: serializer.fromJson<String>(json['accent']),
      hasCompletedWelcome: serializer.fromJson<bool>(
        json['hasCompletedWelcome'],
      ),
      hasCompletedOnboarding: serializer.fromJson<bool>(
        json['hasCompletedOnboarding'],
      ),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'themeMode': serializer.toJson<String>(themeMode),
      'accent': serializer.toJson<String>(accent),
      'hasCompletedWelcome': serializer.toJson<bool>(hasCompletedWelcome),
      'hasCompletedOnboarding': serializer.toJson<bool>(hasCompletedOnboarding),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  AppPreference copyWith({
    int? id,
    String? themeMode,
    String? accent,
    bool? hasCompletedWelcome,
    bool? hasCompletedOnboarding,
    DateTime? updatedAt,
  }) => AppPreference(
    id: id ?? this.id,
    themeMode: themeMode ?? this.themeMode,
    accent: accent ?? this.accent,
    hasCompletedWelcome: hasCompletedWelcome ?? this.hasCompletedWelcome,
    hasCompletedOnboarding:
        hasCompletedOnboarding ?? this.hasCompletedOnboarding,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AppPreference copyWithCompanion(AppPreferencesCompanion data) {
    return AppPreference(
      id: data.id.present ? data.id.value : this.id,
      themeMode: data.themeMode.present ? data.themeMode.value : this.themeMode,
      accent: data.accent.present ? data.accent.value : this.accent,
      hasCompletedWelcome: data.hasCompletedWelcome.present
          ? data.hasCompletedWelcome.value
          : this.hasCompletedWelcome,
      hasCompletedOnboarding: data.hasCompletedOnboarding.present
          ? data.hasCompletedOnboarding.value
          : this.hasCompletedOnboarding,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppPreference(')
          ..write('id: $id, ')
          ..write('themeMode: $themeMode, ')
          ..write('accent: $accent, ')
          ..write('hasCompletedWelcome: $hasCompletedWelcome, ')
          ..write('hasCompletedOnboarding: $hasCompletedOnboarding, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    themeMode,
    accent,
    hasCompletedWelcome,
    hasCompletedOnboarding,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppPreference &&
          other.id == this.id &&
          other.themeMode == this.themeMode &&
          other.accent == this.accent &&
          other.hasCompletedWelcome == this.hasCompletedWelcome &&
          other.hasCompletedOnboarding == this.hasCompletedOnboarding &&
          other.updatedAt == this.updatedAt);
}

class AppPreferencesCompanion extends UpdateCompanion<AppPreference> {
  final Value<int> id;
  final Value<String> themeMode;
  final Value<String> accent;
  final Value<bool> hasCompletedWelcome;
  final Value<bool> hasCompletedOnboarding;
  final Value<DateTime> updatedAt;
  const AppPreferencesCompanion({
    this.id = const Value.absent(),
    this.themeMode = const Value.absent(),
    this.accent = const Value.absent(),
    this.hasCompletedWelcome = const Value.absent(),
    this.hasCompletedOnboarding = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  AppPreferencesCompanion.insert({
    this.id = const Value.absent(),
    this.themeMode = const Value.absent(),
    this.accent = const Value.absent(),
    this.hasCompletedWelcome = const Value.absent(),
    this.hasCompletedOnboarding = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  static Insertable<AppPreference> custom({
    Expression<int>? id,
    Expression<String>? themeMode,
    Expression<String>? accent,
    Expression<bool>? hasCompletedWelcome,
    Expression<bool>? hasCompletedOnboarding,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (themeMode != null) 'theme_mode': themeMode,
      if (accent != null) 'accent': accent,
      if (hasCompletedWelcome != null)
        'has_completed_welcome': hasCompletedWelcome,
      if (hasCompletedOnboarding != null)
        'has_completed_onboarding': hasCompletedOnboarding,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  AppPreferencesCompanion copyWith({
    Value<int>? id,
    Value<String>? themeMode,
    Value<String>? accent,
    Value<bool>? hasCompletedWelcome,
    Value<bool>? hasCompletedOnboarding,
    Value<DateTime>? updatedAt,
  }) {
    return AppPreferencesCompanion(
      id: id ?? this.id,
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      hasCompletedWelcome: hasCompletedWelcome ?? this.hasCompletedWelcome,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (themeMode.present) {
      map['theme_mode'] = Variable<String>(themeMode.value);
    }
    if (accent.present) {
      map['accent'] = Variable<String>(accent.value);
    }
    if (hasCompletedWelcome.present) {
      map['has_completed_welcome'] = Variable<bool>(hasCompletedWelcome.value);
    }
    if (hasCompletedOnboarding.present) {
      map['has_completed_onboarding'] = Variable<bool>(
        hasCompletedOnboarding.value,
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppPreferencesCompanion(')
          ..write('id: $id, ')
          ..write('themeMode: $themeMode, ')
          ..write('accent: $accent, ')
          ..write('hasCompletedWelcome: $hasCompletedWelcome, ')
          ..write('hasCompletedOnboarding: $hasCompletedOnboarding, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $AiProviderKeysTable extends AiProviderKeys
    with TableInfo<$AiProviderKeysTable, AiProviderKeyRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiProviderKeysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _providerMeta = const VerificationMeta(
    'provider',
  );
  @override
  late final GeneratedColumn<String> provider = GeneratedColumn<String>(
    'provider',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelIdMeta = const VerificationMeta(
    'modelId',
  );
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
    'model_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _maskedSuffixMeta = const VerificationMeta(
    'maskedSuffix',
  );
  @override
  late final GeneratedColumn<String> maskedSuffix = GeneratedColumn<String>(
    'masked_suffix',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorityOrderMeta = const VerificationMeta(
    'priorityOrder',
  );
  @override
  late final GeneratedColumn<int> priorityOrder = GeneratedColumn<int>(
    'priority_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _cooldownUntilMeta = const VerificationMeta(
    'cooldownUntil',
  );
  @override
  late final GeneratedColumn<DateTime> cooldownUntil =
      GeneratedColumn<DateTime>(
        'cooldown_until',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _consecutiveFailuresMeta =
      const VerificationMeta('consecutiveFailures');
  @override
  late final GeneratedColumn<int> consecutiveFailures = GeneratedColumn<int>(
    'consecutive_failures',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalRequestsMeta = const VerificationMeta(
    'totalRequests',
  );
  @override
  late final GeneratedColumn<int> totalRequests = GeneratedColumn<int>(
    'total_requests',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorCodeMeta = const VerificationMeta(
    'lastErrorCode',
  );
  @override
  late final GeneratedColumn<String> lastErrorCode = GeneratedColumn<String>(
    'last_error_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _discoveredModelsJsonMeta =
      const VerificationMeta('discoveredModelsJson');
  @override
  late final GeneratedColumn<String> discoveredModelsJson =
      GeneratedColumn<String>(
        'discovered_models_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _detectedTierMeta = const VerificationMeta(
    'detectedTier',
  );
  @override
  late final GeneratedColumn<String> detectedTier = GeneratedColumn<String>(
    'detected_tier',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('unknown'),
  );
  static const VerificationMeta _routingPreferenceMeta = const VerificationMeta(
    'routingPreference',
  );
  @override
  late final GeneratedColumn<String> routingPreference =
      GeneratedColumn<String>(
        'routing_preference',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('autoBest'),
      );
  static const VerificationMeta _autoSelectModelMeta = const VerificationMeta(
    'autoSelectModel',
  );
  @override
  late final GeneratedColumn<bool> autoSelectModel = GeneratedColumn<bool>(
    'auto_select_model',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_select_model" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _preferredModelOverrideMeta =
      const VerificationMeta('preferredModelOverride');
  @override
  late final GeneratedColumn<String> preferredModelOverride =
      GeneratedColumn<String>(
        'preferred_model_override',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _customBaseUrlMeta = const VerificationMeta(
    'customBaseUrl',
  );
  @override
  late final GeneratedColumn<String> customBaseUrl = GeneratedColumn<String>(
    'custom_base_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _supportsAudioTranscriptionMeta =
      const VerificationMeta('supportsAudioTranscription');
  @override
  late final GeneratedColumn<bool> supportsAudioTranscription =
      GeneratedColumn<bool>(
        'supports_audio_transcription',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("supports_audio_transcription" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _cooldownReasonMeta = const VerificationMeta(
    'cooldownReason',
  );
  @override
  late final GeneratedColumn<String> cooldownReason = GeneratedColumn<String>(
    'cooldown_reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('none'),
  );
  static const VerificationMeta _lastSyncedAtMeta = const VerificationMeta(
    'lastSyncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSyncedAt = GeneratedColumn<DateTime>(
    'last_synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    provider,
    label,
    modelId,
    maskedSuffix,
    priorityOrder,
    isEnabled,
    cooldownUntil,
    consecutiveFailures,
    totalRequests,
    lastErrorCode,
    createdAt,
    discoveredModelsJson,
    detectedTier,
    routingPreference,
    autoSelectModel,
    preferredModelOverride,
    customBaseUrl,
    supportsAudioTranscription,
    cooldownReason,
    lastSyncedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_provider_keys';
  @override
  VerificationContext validateIntegrity(
    Insertable<AiProviderKeyRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('provider')) {
      context.handle(
        _providerMeta,
        provider.isAcceptableOrUnknown(data['provider']!, _providerMeta),
      );
    } else if (isInserting) {
      context.missing(_providerMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('model_id')) {
      context.handle(
        _modelIdMeta,
        modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('masked_suffix')) {
      context.handle(
        _maskedSuffixMeta,
        maskedSuffix.isAcceptableOrUnknown(
          data['masked_suffix']!,
          _maskedSuffixMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_maskedSuffixMeta);
    }
    if (data.containsKey('priority_order')) {
      context.handle(
        _priorityOrderMeta,
        priorityOrder.isAcceptableOrUnknown(
          data['priority_order']!,
          _priorityOrderMeta,
        ),
      );
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('cooldown_until')) {
      context.handle(
        _cooldownUntilMeta,
        cooldownUntil.isAcceptableOrUnknown(
          data['cooldown_until']!,
          _cooldownUntilMeta,
        ),
      );
    }
    if (data.containsKey('consecutive_failures')) {
      context.handle(
        _consecutiveFailuresMeta,
        consecutiveFailures.isAcceptableOrUnknown(
          data['consecutive_failures']!,
          _consecutiveFailuresMeta,
        ),
      );
    }
    if (data.containsKey('total_requests')) {
      context.handle(
        _totalRequestsMeta,
        totalRequests.isAcceptableOrUnknown(
          data['total_requests']!,
          _totalRequestsMeta,
        ),
      );
    }
    if (data.containsKey('last_error_code')) {
      context.handle(
        _lastErrorCodeMeta,
        lastErrorCode.isAcceptableOrUnknown(
          data['last_error_code']!,
          _lastErrorCodeMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('discovered_models_json')) {
      context.handle(
        _discoveredModelsJsonMeta,
        discoveredModelsJson.isAcceptableOrUnknown(
          data['discovered_models_json']!,
          _discoveredModelsJsonMeta,
        ),
      );
    }
    if (data.containsKey('detected_tier')) {
      context.handle(
        _detectedTierMeta,
        detectedTier.isAcceptableOrUnknown(
          data['detected_tier']!,
          _detectedTierMeta,
        ),
      );
    }
    if (data.containsKey('routing_preference')) {
      context.handle(
        _routingPreferenceMeta,
        routingPreference.isAcceptableOrUnknown(
          data['routing_preference']!,
          _routingPreferenceMeta,
        ),
      );
    }
    if (data.containsKey('auto_select_model')) {
      context.handle(
        _autoSelectModelMeta,
        autoSelectModel.isAcceptableOrUnknown(
          data['auto_select_model']!,
          _autoSelectModelMeta,
        ),
      );
    }
    if (data.containsKey('preferred_model_override')) {
      context.handle(
        _preferredModelOverrideMeta,
        preferredModelOverride.isAcceptableOrUnknown(
          data['preferred_model_override']!,
          _preferredModelOverrideMeta,
        ),
      );
    }
    if (data.containsKey('custom_base_url')) {
      context.handle(
        _customBaseUrlMeta,
        customBaseUrl.isAcceptableOrUnknown(
          data['custom_base_url']!,
          _customBaseUrlMeta,
        ),
      );
    }
    if (data.containsKey('supports_audio_transcription')) {
      context.handle(
        _supportsAudioTranscriptionMeta,
        supportsAudioTranscription.isAcceptableOrUnknown(
          data['supports_audio_transcription']!,
          _supportsAudioTranscriptionMeta,
        ),
      );
    }
    if (data.containsKey('cooldown_reason')) {
      context.handle(
        _cooldownReasonMeta,
        cooldownReason.isAcceptableOrUnknown(
          data['cooldown_reason']!,
          _cooldownReasonMeta,
        ),
      );
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
        _lastSyncedAtMeta,
        lastSyncedAt.isAcceptableOrUnknown(
          data['last_synced_at']!,
          _lastSyncedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiProviderKeyRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiProviderKeyRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      provider: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provider'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      modelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model_id'],
      )!,
      maskedSuffix: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}masked_suffix'],
      )!,
      priorityOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority_order'],
      )!,
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      cooldownUntil: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cooldown_until'],
      ),
      consecutiveFailures: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}consecutive_failures'],
      )!,
      totalRequests: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_requests'],
      )!,
      lastErrorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error_code'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      discoveredModelsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}discovered_models_json'],
      )!,
      detectedTier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}detected_tier'],
      )!,
      routingPreference: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}routing_preference'],
      )!,
      autoSelectModel: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_select_model'],
      )!,
      preferredModelOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}preferred_model_override'],
      ),
      customBaseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_base_url'],
      ),
      supportsAudioTranscription: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}supports_audio_transcription'],
      )!,
      cooldownReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cooldown_reason'],
      )!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_synced_at'],
      ),
    );
  }

  @override
  $AiProviderKeysTable createAlias(String alias) {
    return $AiProviderKeysTable(attachedDatabase, alias);
  }
}

class AiProviderKeyRow extends DataClass
    implements Insertable<AiProviderKeyRow> {
  final String id;
  final String provider;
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
  final String discoveredModelsJson;
  final String detectedTier;
  final String routingPreference;
  final bool autoSelectModel;
  final String? preferredModelOverride;
  final String? customBaseUrl;
  final bool supportsAudioTranscription;
  final String cooldownReason;
  final DateTime? lastSyncedAt;
  const AiProviderKeyRow({
    required this.id,
    required this.provider,
    required this.label,
    required this.modelId,
    required this.maskedSuffix,
    required this.priorityOrder,
    required this.isEnabled,
    this.cooldownUntil,
    required this.consecutiveFailures,
    required this.totalRequests,
    this.lastErrorCode,
    required this.createdAt,
    required this.discoveredModelsJson,
    required this.detectedTier,
    required this.routingPreference,
    required this.autoSelectModel,
    this.preferredModelOverride,
    this.customBaseUrl,
    required this.supportsAudioTranscription,
    required this.cooldownReason,
    this.lastSyncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['provider'] = Variable<String>(provider);
    map['label'] = Variable<String>(label);
    map['model_id'] = Variable<String>(modelId);
    map['masked_suffix'] = Variable<String>(maskedSuffix);
    map['priority_order'] = Variable<int>(priorityOrder);
    map['is_enabled'] = Variable<bool>(isEnabled);
    if (!nullToAbsent || cooldownUntil != null) {
      map['cooldown_until'] = Variable<DateTime>(cooldownUntil);
    }
    map['consecutive_failures'] = Variable<int>(consecutiveFailures);
    map['total_requests'] = Variable<int>(totalRequests);
    if (!nullToAbsent || lastErrorCode != null) {
      map['last_error_code'] = Variable<String>(lastErrorCode);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['discovered_models_json'] = Variable<String>(discoveredModelsJson);
    map['detected_tier'] = Variable<String>(detectedTier);
    map['routing_preference'] = Variable<String>(routingPreference);
    map['auto_select_model'] = Variable<bool>(autoSelectModel);
    if (!nullToAbsent || preferredModelOverride != null) {
      map['preferred_model_override'] = Variable<String>(
        preferredModelOverride,
      );
    }
    if (!nullToAbsent || customBaseUrl != null) {
      map['custom_base_url'] = Variable<String>(customBaseUrl);
    }
    map['supports_audio_transcription'] = Variable<bool>(
      supportsAudioTranscription,
    );
    map['cooldown_reason'] = Variable<String>(cooldownReason);
    if (!nullToAbsent || lastSyncedAt != null) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    }
    return map;
  }

  AiProviderKeysCompanion toCompanion(bool nullToAbsent) {
    return AiProviderKeysCompanion(
      id: Value(id),
      provider: Value(provider),
      label: Value(label),
      modelId: Value(modelId),
      maskedSuffix: Value(maskedSuffix),
      priorityOrder: Value(priorityOrder),
      isEnabled: Value(isEnabled),
      cooldownUntil: cooldownUntil == null && nullToAbsent
          ? const Value.absent()
          : Value(cooldownUntil),
      consecutiveFailures: Value(consecutiveFailures),
      totalRequests: Value(totalRequests),
      lastErrorCode: lastErrorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(lastErrorCode),
      createdAt: Value(createdAt),
      discoveredModelsJson: Value(discoveredModelsJson),
      detectedTier: Value(detectedTier),
      routingPreference: Value(routingPreference),
      autoSelectModel: Value(autoSelectModel),
      preferredModelOverride: preferredModelOverride == null && nullToAbsent
          ? const Value.absent()
          : Value(preferredModelOverride),
      customBaseUrl: customBaseUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(customBaseUrl),
      supportsAudioTranscription: Value(supportsAudioTranscription),
      cooldownReason: Value(cooldownReason),
      lastSyncedAt: lastSyncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAt),
    );
  }

  factory AiProviderKeyRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiProviderKeyRow(
      id: serializer.fromJson<String>(json['id']),
      provider: serializer.fromJson<String>(json['provider']),
      label: serializer.fromJson<String>(json['label']),
      modelId: serializer.fromJson<String>(json['modelId']),
      maskedSuffix: serializer.fromJson<String>(json['maskedSuffix']),
      priorityOrder: serializer.fromJson<int>(json['priorityOrder']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      cooldownUntil: serializer.fromJson<DateTime?>(json['cooldownUntil']),
      consecutiveFailures: serializer.fromJson<int>(
        json['consecutiveFailures'],
      ),
      totalRequests: serializer.fromJson<int>(json['totalRequests']),
      lastErrorCode: serializer.fromJson<String?>(json['lastErrorCode']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      discoveredModelsJson: serializer.fromJson<String>(
        json['discoveredModelsJson'],
      ),
      detectedTier: serializer.fromJson<String>(json['detectedTier']),
      routingPreference: serializer.fromJson<String>(json['routingPreference']),
      autoSelectModel: serializer.fromJson<bool>(json['autoSelectModel']),
      preferredModelOverride: serializer.fromJson<String?>(
        json['preferredModelOverride'],
      ),
      customBaseUrl: serializer.fromJson<String?>(json['customBaseUrl']),
      supportsAudioTranscription: serializer.fromJson<bool>(
        json['supportsAudioTranscription'],
      ),
      cooldownReason: serializer.fromJson<String>(json['cooldownReason']),
      lastSyncedAt: serializer.fromJson<DateTime?>(json['lastSyncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'provider': serializer.toJson<String>(provider),
      'label': serializer.toJson<String>(label),
      'modelId': serializer.toJson<String>(modelId),
      'maskedSuffix': serializer.toJson<String>(maskedSuffix),
      'priorityOrder': serializer.toJson<int>(priorityOrder),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'cooldownUntil': serializer.toJson<DateTime?>(cooldownUntil),
      'consecutiveFailures': serializer.toJson<int>(consecutiveFailures),
      'totalRequests': serializer.toJson<int>(totalRequests),
      'lastErrorCode': serializer.toJson<String?>(lastErrorCode),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'discoveredModelsJson': serializer.toJson<String>(discoveredModelsJson),
      'detectedTier': serializer.toJson<String>(detectedTier),
      'routingPreference': serializer.toJson<String>(routingPreference),
      'autoSelectModel': serializer.toJson<bool>(autoSelectModel),
      'preferredModelOverride': serializer.toJson<String?>(
        preferredModelOverride,
      ),
      'customBaseUrl': serializer.toJson<String?>(customBaseUrl),
      'supportsAudioTranscription': serializer.toJson<bool>(
        supportsAudioTranscription,
      ),
      'cooldownReason': serializer.toJson<String>(cooldownReason),
      'lastSyncedAt': serializer.toJson<DateTime?>(lastSyncedAt),
    };
  }

  AiProviderKeyRow copyWith({
    String? id,
    String? provider,
    String? label,
    String? modelId,
    String? maskedSuffix,
    int? priorityOrder,
    bool? isEnabled,
    Value<DateTime?> cooldownUntil = const Value.absent(),
    int? consecutiveFailures,
    int? totalRequests,
    Value<String?> lastErrorCode = const Value.absent(),
    DateTime? createdAt,
    String? discoveredModelsJson,
    String? detectedTier,
    String? routingPreference,
    bool? autoSelectModel,
    Value<String?> preferredModelOverride = const Value.absent(),
    Value<String?> customBaseUrl = const Value.absent(),
    bool? supportsAudioTranscription,
    String? cooldownReason,
    Value<DateTime?> lastSyncedAt = const Value.absent(),
  }) => AiProviderKeyRow(
    id: id ?? this.id,
    provider: provider ?? this.provider,
    label: label ?? this.label,
    modelId: modelId ?? this.modelId,
    maskedSuffix: maskedSuffix ?? this.maskedSuffix,
    priorityOrder: priorityOrder ?? this.priorityOrder,
    isEnabled: isEnabled ?? this.isEnabled,
    cooldownUntil: cooldownUntil.present
        ? cooldownUntil.value
        : this.cooldownUntil,
    consecutiveFailures: consecutiveFailures ?? this.consecutiveFailures,
    totalRequests: totalRequests ?? this.totalRequests,
    lastErrorCode: lastErrorCode.present
        ? lastErrorCode.value
        : this.lastErrorCode,
    createdAt: createdAt ?? this.createdAt,
    discoveredModelsJson: discoveredModelsJson ?? this.discoveredModelsJson,
    detectedTier: detectedTier ?? this.detectedTier,
    routingPreference: routingPreference ?? this.routingPreference,
    autoSelectModel: autoSelectModel ?? this.autoSelectModel,
    preferredModelOverride: preferredModelOverride.present
        ? preferredModelOverride.value
        : this.preferredModelOverride,
    customBaseUrl: customBaseUrl.present
        ? customBaseUrl.value
        : this.customBaseUrl,
    supportsAudioTranscription:
        supportsAudioTranscription ?? this.supportsAudioTranscription,
    cooldownReason: cooldownReason ?? this.cooldownReason,
    lastSyncedAt: lastSyncedAt.present ? lastSyncedAt.value : this.lastSyncedAt,
  );
  AiProviderKeyRow copyWithCompanion(AiProviderKeysCompanion data) {
    return AiProviderKeyRow(
      id: data.id.present ? data.id.value : this.id,
      provider: data.provider.present ? data.provider.value : this.provider,
      label: data.label.present ? data.label.value : this.label,
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      maskedSuffix: data.maskedSuffix.present
          ? data.maskedSuffix.value
          : this.maskedSuffix,
      priorityOrder: data.priorityOrder.present
          ? data.priorityOrder.value
          : this.priorityOrder,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      cooldownUntil: data.cooldownUntil.present
          ? data.cooldownUntil.value
          : this.cooldownUntil,
      consecutiveFailures: data.consecutiveFailures.present
          ? data.consecutiveFailures.value
          : this.consecutiveFailures,
      totalRequests: data.totalRequests.present
          ? data.totalRequests.value
          : this.totalRequests,
      lastErrorCode: data.lastErrorCode.present
          ? data.lastErrorCode.value
          : this.lastErrorCode,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      discoveredModelsJson: data.discoveredModelsJson.present
          ? data.discoveredModelsJson.value
          : this.discoveredModelsJson,
      detectedTier: data.detectedTier.present
          ? data.detectedTier.value
          : this.detectedTier,
      routingPreference: data.routingPreference.present
          ? data.routingPreference.value
          : this.routingPreference,
      autoSelectModel: data.autoSelectModel.present
          ? data.autoSelectModel.value
          : this.autoSelectModel,
      preferredModelOverride: data.preferredModelOverride.present
          ? data.preferredModelOverride.value
          : this.preferredModelOverride,
      customBaseUrl: data.customBaseUrl.present
          ? data.customBaseUrl.value
          : this.customBaseUrl,
      supportsAudioTranscription: data.supportsAudioTranscription.present
          ? data.supportsAudioTranscription.value
          : this.supportsAudioTranscription,
      cooldownReason: data.cooldownReason.present
          ? data.cooldownReason.value
          : this.cooldownReason,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiProviderKeyRow(')
          ..write('id: $id, ')
          ..write('provider: $provider, ')
          ..write('label: $label, ')
          ..write('modelId: $modelId, ')
          ..write('maskedSuffix: $maskedSuffix, ')
          ..write('priorityOrder: $priorityOrder, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('cooldownUntil: $cooldownUntil, ')
          ..write('consecutiveFailures: $consecutiveFailures, ')
          ..write('totalRequests: $totalRequests, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('createdAt: $createdAt, ')
          ..write('discoveredModelsJson: $discoveredModelsJson, ')
          ..write('detectedTier: $detectedTier, ')
          ..write('routingPreference: $routingPreference, ')
          ..write('autoSelectModel: $autoSelectModel, ')
          ..write('preferredModelOverride: $preferredModelOverride, ')
          ..write('customBaseUrl: $customBaseUrl, ')
          ..write('supportsAudioTranscription: $supportsAudioTranscription, ')
          ..write('cooldownReason: $cooldownReason, ')
          ..write('lastSyncedAt: $lastSyncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    provider,
    label,
    modelId,
    maskedSuffix,
    priorityOrder,
    isEnabled,
    cooldownUntil,
    consecutiveFailures,
    totalRequests,
    lastErrorCode,
    createdAt,
    discoveredModelsJson,
    detectedTier,
    routingPreference,
    autoSelectModel,
    preferredModelOverride,
    customBaseUrl,
    supportsAudioTranscription,
    cooldownReason,
    lastSyncedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiProviderKeyRow &&
          other.id == this.id &&
          other.provider == this.provider &&
          other.label == this.label &&
          other.modelId == this.modelId &&
          other.maskedSuffix == this.maskedSuffix &&
          other.priorityOrder == this.priorityOrder &&
          other.isEnabled == this.isEnabled &&
          other.cooldownUntil == this.cooldownUntil &&
          other.consecutiveFailures == this.consecutiveFailures &&
          other.totalRequests == this.totalRequests &&
          other.lastErrorCode == this.lastErrorCode &&
          other.createdAt == this.createdAt &&
          other.discoveredModelsJson == this.discoveredModelsJson &&
          other.detectedTier == this.detectedTier &&
          other.routingPreference == this.routingPreference &&
          other.autoSelectModel == this.autoSelectModel &&
          other.preferredModelOverride == this.preferredModelOverride &&
          other.customBaseUrl == this.customBaseUrl &&
          other.supportsAudioTranscription == this.supportsAudioTranscription &&
          other.cooldownReason == this.cooldownReason &&
          other.lastSyncedAt == this.lastSyncedAt);
}

class AiProviderKeysCompanion extends UpdateCompanion<AiProviderKeyRow> {
  final Value<String> id;
  final Value<String> provider;
  final Value<String> label;
  final Value<String> modelId;
  final Value<String> maskedSuffix;
  final Value<int> priorityOrder;
  final Value<bool> isEnabled;
  final Value<DateTime?> cooldownUntil;
  final Value<int> consecutiveFailures;
  final Value<int> totalRequests;
  final Value<String?> lastErrorCode;
  final Value<DateTime> createdAt;
  final Value<String> discoveredModelsJson;
  final Value<String> detectedTier;
  final Value<String> routingPreference;
  final Value<bool> autoSelectModel;
  final Value<String?> preferredModelOverride;
  final Value<String?> customBaseUrl;
  final Value<bool> supportsAudioTranscription;
  final Value<String> cooldownReason;
  final Value<DateTime?> lastSyncedAt;
  final Value<int> rowid;
  const AiProviderKeysCompanion({
    this.id = const Value.absent(),
    this.provider = const Value.absent(),
    this.label = const Value.absent(),
    this.modelId = const Value.absent(),
    this.maskedSuffix = const Value.absent(),
    this.priorityOrder = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.cooldownUntil = const Value.absent(),
    this.consecutiveFailures = const Value.absent(),
    this.totalRequests = const Value.absent(),
    this.lastErrorCode = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.discoveredModelsJson = const Value.absent(),
    this.detectedTier = const Value.absent(),
    this.routingPreference = const Value.absent(),
    this.autoSelectModel = const Value.absent(),
    this.preferredModelOverride = const Value.absent(),
    this.customBaseUrl = const Value.absent(),
    this.supportsAudioTranscription = const Value.absent(),
    this.cooldownReason = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AiProviderKeysCompanion.insert({
    required String id,
    required String provider,
    required String label,
    required String modelId,
    required String maskedSuffix,
    this.priorityOrder = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.cooldownUntil = const Value.absent(),
    this.consecutiveFailures = const Value.absent(),
    this.totalRequests = const Value.absent(),
    this.lastErrorCode = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.discoveredModelsJson = const Value.absent(),
    this.detectedTier = const Value.absent(),
    this.routingPreference = const Value.absent(),
    this.autoSelectModel = const Value.absent(),
    this.preferredModelOverride = const Value.absent(),
    this.customBaseUrl = const Value.absent(),
    this.supportsAudioTranscription = const Value.absent(),
    this.cooldownReason = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       provider = Value(provider),
       label = Value(label),
       modelId = Value(modelId),
       maskedSuffix = Value(maskedSuffix);
  static Insertable<AiProviderKeyRow> custom({
    Expression<String>? id,
    Expression<String>? provider,
    Expression<String>? label,
    Expression<String>? modelId,
    Expression<String>? maskedSuffix,
    Expression<int>? priorityOrder,
    Expression<bool>? isEnabled,
    Expression<DateTime>? cooldownUntil,
    Expression<int>? consecutiveFailures,
    Expression<int>? totalRequests,
    Expression<String>? lastErrorCode,
    Expression<DateTime>? createdAt,
    Expression<String>? discoveredModelsJson,
    Expression<String>? detectedTier,
    Expression<String>? routingPreference,
    Expression<bool>? autoSelectModel,
    Expression<String>? preferredModelOverride,
    Expression<String>? customBaseUrl,
    Expression<bool>? supportsAudioTranscription,
    Expression<String>? cooldownReason,
    Expression<DateTime>? lastSyncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (provider != null) 'provider': provider,
      if (label != null) 'label': label,
      if (modelId != null) 'model_id': modelId,
      if (maskedSuffix != null) 'masked_suffix': maskedSuffix,
      if (priorityOrder != null) 'priority_order': priorityOrder,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (cooldownUntil != null) 'cooldown_until': cooldownUntil,
      if (consecutiveFailures != null)
        'consecutive_failures': consecutiveFailures,
      if (totalRequests != null) 'total_requests': totalRequests,
      if (lastErrorCode != null) 'last_error_code': lastErrorCode,
      if (createdAt != null) 'created_at': createdAt,
      if (discoveredModelsJson != null)
        'discovered_models_json': discoveredModelsJson,
      if (detectedTier != null) 'detected_tier': detectedTier,
      if (routingPreference != null) 'routing_preference': routingPreference,
      if (autoSelectModel != null) 'auto_select_model': autoSelectModel,
      if (preferredModelOverride != null)
        'preferred_model_override': preferredModelOverride,
      if (customBaseUrl != null) 'custom_base_url': customBaseUrl,
      if (supportsAudioTranscription != null)
        'supports_audio_transcription': supportsAudioTranscription,
      if (cooldownReason != null) 'cooldown_reason': cooldownReason,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AiProviderKeysCompanion copyWith({
    Value<String>? id,
    Value<String>? provider,
    Value<String>? label,
    Value<String>? modelId,
    Value<String>? maskedSuffix,
    Value<int>? priorityOrder,
    Value<bool>? isEnabled,
    Value<DateTime?>? cooldownUntil,
    Value<int>? consecutiveFailures,
    Value<int>? totalRequests,
    Value<String?>? lastErrorCode,
    Value<DateTime>? createdAt,
    Value<String>? discoveredModelsJson,
    Value<String>? detectedTier,
    Value<String>? routingPreference,
    Value<bool>? autoSelectModel,
    Value<String?>? preferredModelOverride,
    Value<String?>? customBaseUrl,
    Value<bool>? supportsAudioTranscription,
    Value<String>? cooldownReason,
    Value<DateTime?>? lastSyncedAt,
    Value<int>? rowid,
  }) {
    return AiProviderKeysCompanion(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      label: label ?? this.label,
      modelId: modelId ?? this.modelId,
      maskedSuffix: maskedSuffix ?? this.maskedSuffix,
      priorityOrder: priorityOrder ?? this.priorityOrder,
      isEnabled: isEnabled ?? this.isEnabled,
      cooldownUntil: cooldownUntil ?? this.cooldownUntil,
      consecutiveFailures: consecutiveFailures ?? this.consecutiveFailures,
      totalRequests: totalRequests ?? this.totalRequests,
      lastErrorCode: lastErrorCode ?? this.lastErrorCode,
      createdAt: createdAt ?? this.createdAt,
      discoveredModelsJson: discoveredModelsJson ?? this.discoveredModelsJson,
      detectedTier: detectedTier ?? this.detectedTier,
      routingPreference: routingPreference ?? this.routingPreference,
      autoSelectModel: autoSelectModel ?? this.autoSelectModel,
      preferredModelOverride:
          preferredModelOverride ?? this.preferredModelOverride,
      customBaseUrl: customBaseUrl ?? this.customBaseUrl,
      supportsAudioTranscription:
          supportsAudioTranscription ?? this.supportsAudioTranscription,
      cooldownReason: cooldownReason ?? this.cooldownReason,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (provider.present) {
      map['provider'] = Variable<String>(provider.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (maskedSuffix.present) {
      map['masked_suffix'] = Variable<String>(maskedSuffix.value);
    }
    if (priorityOrder.present) {
      map['priority_order'] = Variable<int>(priorityOrder.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (cooldownUntil.present) {
      map['cooldown_until'] = Variable<DateTime>(cooldownUntil.value);
    }
    if (consecutiveFailures.present) {
      map['consecutive_failures'] = Variable<int>(consecutiveFailures.value);
    }
    if (totalRequests.present) {
      map['total_requests'] = Variable<int>(totalRequests.value);
    }
    if (lastErrorCode.present) {
      map['last_error_code'] = Variable<String>(lastErrorCode.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (discoveredModelsJson.present) {
      map['discovered_models_json'] = Variable<String>(
        discoveredModelsJson.value,
      );
    }
    if (detectedTier.present) {
      map['detected_tier'] = Variable<String>(detectedTier.value);
    }
    if (routingPreference.present) {
      map['routing_preference'] = Variable<String>(routingPreference.value);
    }
    if (autoSelectModel.present) {
      map['auto_select_model'] = Variable<bool>(autoSelectModel.value);
    }
    if (preferredModelOverride.present) {
      map['preferred_model_override'] = Variable<String>(
        preferredModelOverride.value,
      );
    }
    if (customBaseUrl.present) {
      map['custom_base_url'] = Variable<String>(customBaseUrl.value);
    }
    if (supportsAudioTranscription.present) {
      map['supports_audio_transcription'] = Variable<bool>(
        supportsAudioTranscription.value,
      );
    }
    if (cooldownReason.present) {
      map['cooldown_reason'] = Variable<String>(cooldownReason.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiProviderKeysCompanion(')
          ..write('id: $id, ')
          ..write('provider: $provider, ')
          ..write('label: $label, ')
          ..write('modelId: $modelId, ')
          ..write('maskedSuffix: $maskedSuffix, ')
          ..write('priorityOrder: $priorityOrder, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('cooldownUntil: $cooldownUntil, ')
          ..write('consecutiveFailures: $consecutiveFailures, ')
          ..write('totalRequests: $totalRequests, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('createdAt: $createdAt, ')
          ..write('discoveredModelsJson: $discoveredModelsJson, ')
          ..write('detectedTier: $detectedTier, ')
          ..write('routingPreference: $routingPreference, ')
          ..write('autoSelectModel: $autoSelectModel, ')
          ..write('preferredModelOverride: $preferredModelOverride, ')
          ..write('customBaseUrl: $customBaseUrl, ')
          ..write('supportsAudioTranscription: $supportsAudioTranscription, ')
          ..write('cooldownReason: $cooldownReason, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $AppPreferencesTable appPreferences = $AppPreferencesTable(this);
  late final $AiProviderKeysTable aiProviderKeys = $AiProviderKeysTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    appPreferences,
    aiProviderKeys,
  ];
}

typedef $$AppPreferencesTableCreateCompanionBuilder =
    AppPreferencesCompanion Function({
      Value<int> id,
      Value<String> themeMode,
      Value<String> accent,
      Value<bool> hasCompletedWelcome,
      Value<bool> hasCompletedOnboarding,
      Value<DateTime> updatedAt,
    });
typedef $$AppPreferencesTableUpdateCompanionBuilder =
    AppPreferencesCompanion Function({
      Value<int> id,
      Value<String> themeMode,
      Value<String> accent,
      Value<bool> hasCompletedWelcome,
      Value<bool> hasCompletedOnboarding,
      Value<DateTime> updatedAt,
    });

class $$AppPreferencesTableFilterComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accent => $composableBuilder(
    column: $table.accent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hasCompletedWelcome => $composableBuilder(
    column: $table.hasCompletedWelcome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hasCompletedOnboarding => $composableBuilder(
    column: $table.hasCompletedOnboarding,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppPreferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accent => $composableBuilder(
    column: $table.accent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hasCompletedWelcome => $composableBuilder(
    column: $table.hasCompletedWelcome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hasCompletedOnboarding => $composableBuilder(
    column: $table.hasCompletedOnboarding,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppPreferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get themeMode =>
      $composableBuilder(column: $table.themeMode, builder: (column) => column);

  GeneratedColumn<String> get accent =>
      $composableBuilder(column: $table.accent, builder: (column) => column);

  GeneratedColumn<bool> get hasCompletedWelcome => $composableBuilder(
    column: $table.hasCompletedWelcome,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hasCompletedOnboarding => $composableBuilder(
    column: $table.hasCompletedOnboarding,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AppPreferencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppPreferencesTable,
          AppPreference,
          $$AppPreferencesTableFilterComposer,
          $$AppPreferencesTableOrderingComposer,
          $$AppPreferencesTableAnnotationComposer,
          $$AppPreferencesTableCreateCompanionBuilder,
          $$AppPreferencesTableUpdateCompanionBuilder,
          (
            AppPreference,
            BaseReferences<_$AppDatabase, $AppPreferencesTable, AppPreference>,
          ),
          AppPreference,
          PrefetchHooks Function()
        > {
  $$AppPreferencesTableTableManager(
    _$AppDatabase db,
    $AppPreferencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppPreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppPreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppPreferencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
                Value<String> accent = const Value.absent(),
                Value<bool> hasCompletedWelcome = const Value.absent(),
                Value<bool> hasCompletedOnboarding = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => AppPreferencesCompanion(
                id: id,
                themeMode: themeMode,
                accent: accent,
                hasCompletedWelcome: hasCompletedWelcome,
                hasCompletedOnboarding: hasCompletedOnboarding,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
                Value<String> accent = const Value.absent(),
                Value<bool> hasCompletedWelcome = const Value.absent(),
                Value<bool> hasCompletedOnboarding = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => AppPreferencesCompanion.insert(
                id: id,
                themeMode: themeMode,
                accent: accent,
                hasCompletedWelcome: hasCompletedWelcome,
                hasCompletedOnboarding: hasCompletedOnboarding,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppPreferencesTable, AppPreference>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppPreferencesTable,
                    AppPreference
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppPreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppPreferencesTable,
      AppPreference,
      $$AppPreferencesTableFilterComposer,
      $$AppPreferencesTableOrderingComposer,
      $$AppPreferencesTableAnnotationComposer,
      $$AppPreferencesTableCreateCompanionBuilder,
      $$AppPreferencesTableUpdateCompanionBuilder,
      (
        AppPreference,
        BaseReferences<_$AppDatabase, $AppPreferencesTable, AppPreference>,
      ),
      AppPreference,
      PrefetchHooks Function()
    >;
typedef $$AiProviderKeysTableCreateCompanionBuilder =
    AiProviderKeysCompanion Function({
      required String id,
      required String provider,
      required String label,
      required String modelId,
      required String maskedSuffix,
      Value<int> priorityOrder,
      Value<bool> isEnabled,
      Value<DateTime?> cooldownUntil,
      Value<int> consecutiveFailures,
      Value<int> totalRequests,
      Value<String?> lastErrorCode,
      Value<DateTime> createdAt,
      Value<String> discoveredModelsJson,
      Value<String> detectedTier,
      Value<String> routingPreference,
      Value<bool> autoSelectModel,
      Value<String?> preferredModelOverride,
      Value<String?> customBaseUrl,
      Value<bool> supportsAudioTranscription,
      Value<String> cooldownReason,
      Value<DateTime?> lastSyncedAt,
      Value<int> rowid,
    });
typedef $$AiProviderKeysTableUpdateCompanionBuilder =
    AiProviderKeysCompanion Function({
      Value<String> id,
      Value<String> provider,
      Value<String> label,
      Value<String> modelId,
      Value<String> maskedSuffix,
      Value<int> priorityOrder,
      Value<bool> isEnabled,
      Value<DateTime?> cooldownUntil,
      Value<int> consecutiveFailures,
      Value<int> totalRequests,
      Value<String?> lastErrorCode,
      Value<DateTime> createdAt,
      Value<String> discoveredModelsJson,
      Value<String> detectedTier,
      Value<String> routingPreference,
      Value<bool> autoSelectModel,
      Value<String?> preferredModelOverride,
      Value<String?> customBaseUrl,
      Value<bool> supportsAudioTranscription,
      Value<String> cooldownReason,
      Value<DateTime?> lastSyncedAt,
      Value<int> rowid,
    });

class $$AiProviderKeysTableFilterComposer
    extends Composer<_$AppDatabase, $AiProviderKeysTable> {
  $$AiProviderKeysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get maskedSuffix => $composableBuilder(
    column: $table.maskedSuffix,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priorityOrder => $composableBuilder(
    column: $table.priorityOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get cooldownUntil => $composableBuilder(
    column: $table.cooldownUntil,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get consecutiveFailures => $composableBuilder(
    column: $table.consecutiveFailures,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalRequests => $composableBuilder(
    column: $table.totalRequests,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get discoveredModelsJson => $composableBuilder(
    column: $table.discoveredModelsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detectedTier => $composableBuilder(
    column: $table.detectedTier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routingPreference => $composableBuilder(
    column: $table.routingPreference,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoSelectModel => $composableBuilder(
    column: $table.autoSelectModel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get preferredModelOverride => $composableBuilder(
    column: $table.preferredModelOverride,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customBaseUrl => $composableBuilder(
    column: $table.customBaseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get supportsAudioTranscription => $composableBuilder(
    column: $table.supportsAudioTranscription,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cooldownReason => $composableBuilder(
    column: $table.cooldownReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AiProviderKeysTableOrderingComposer
    extends Composer<_$AppDatabase, $AiProviderKeysTable> {
  $$AiProviderKeysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get maskedSuffix => $composableBuilder(
    column: $table.maskedSuffix,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priorityOrder => $composableBuilder(
    column: $table.priorityOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cooldownUntil => $composableBuilder(
    column: $table.cooldownUntil,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get consecutiveFailures => $composableBuilder(
    column: $table.consecutiveFailures,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalRequests => $composableBuilder(
    column: $table.totalRequests,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get discoveredModelsJson => $composableBuilder(
    column: $table.discoveredModelsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detectedTier => $composableBuilder(
    column: $table.detectedTier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routingPreference => $composableBuilder(
    column: $table.routingPreference,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoSelectModel => $composableBuilder(
    column: $table.autoSelectModel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get preferredModelOverride => $composableBuilder(
    column: $table.preferredModelOverride,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customBaseUrl => $composableBuilder(
    column: $table.customBaseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get supportsAudioTranscription => $composableBuilder(
    column: $table.supportsAudioTranscription,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cooldownReason => $composableBuilder(
    column: $table.cooldownReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AiProviderKeysTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiProviderKeysTable> {
  $$AiProviderKeysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get provider =>
      $composableBuilder(column: $table.provider, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<String> get maskedSuffix => $composableBuilder(
    column: $table.maskedSuffix,
    builder: (column) => column,
  );

  GeneratedColumn<int> get priorityOrder => $composableBuilder(
    column: $table.priorityOrder,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<DateTime> get cooldownUntil => $composableBuilder(
    column: $table.cooldownUntil,
    builder: (column) => column,
  );

  GeneratedColumn<int> get consecutiveFailures => $composableBuilder(
    column: $table.consecutiveFailures,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalRequests => $composableBuilder(
    column: $table.totalRequests,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get discoveredModelsJson => $composableBuilder(
    column: $table.discoveredModelsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get detectedTier => $composableBuilder(
    column: $table.detectedTier,
    builder: (column) => column,
  );

  GeneratedColumn<String> get routingPreference => $composableBuilder(
    column: $table.routingPreference,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get autoSelectModel => $composableBuilder(
    column: $table.autoSelectModel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get preferredModelOverride => $composableBuilder(
    column: $table.preferredModelOverride,
    builder: (column) => column,
  );

  GeneratedColumn<String> get customBaseUrl => $composableBuilder(
    column: $table.customBaseUrl,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get supportsAudioTranscription => $composableBuilder(
    column: $table.supportsAudioTranscription,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cooldownReason => $composableBuilder(
    column: $table.cooldownReason,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => column,
  );
}

class $$AiProviderKeysTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AiProviderKeysTable,
          AiProviderKeyRow,
          $$AiProviderKeysTableFilterComposer,
          $$AiProviderKeysTableOrderingComposer,
          $$AiProviderKeysTableAnnotationComposer,
          $$AiProviderKeysTableCreateCompanionBuilder,
          $$AiProviderKeysTableUpdateCompanionBuilder,
          (
            AiProviderKeyRow,
            BaseReferences<
              _$AppDatabase,
              $AiProviderKeysTable,
              AiProviderKeyRow
            >,
          ),
          AiProviderKeyRow,
          PrefetchHooks Function()
        > {
  $$AiProviderKeysTableTableManager(
    _$AppDatabase db,
    $AiProviderKeysTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiProviderKeysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiProviderKeysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiProviderKeysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> provider = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<String> modelId = const Value.absent(),
                Value<String> maskedSuffix = const Value.absent(),
                Value<int> priorityOrder = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<DateTime?> cooldownUntil = const Value.absent(),
                Value<int> consecutiveFailures = const Value.absent(),
                Value<int> totalRequests = const Value.absent(),
                Value<String?> lastErrorCode = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> discoveredModelsJson = const Value.absent(),
                Value<String> detectedTier = const Value.absent(),
                Value<String> routingPreference = const Value.absent(),
                Value<bool> autoSelectModel = const Value.absent(),
                Value<String?> preferredModelOverride = const Value.absent(),
                Value<String?> customBaseUrl = const Value.absent(),
                Value<bool> supportsAudioTranscription = const Value.absent(),
                Value<String> cooldownReason = const Value.absent(),
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AiProviderKeysCompanion(
                id: id,
                provider: provider,
                label: label,
                modelId: modelId,
                maskedSuffix: maskedSuffix,
                priorityOrder: priorityOrder,
                isEnabled: isEnabled,
                cooldownUntil: cooldownUntil,
                consecutiveFailures: consecutiveFailures,
                totalRequests: totalRequests,
                lastErrorCode: lastErrorCode,
                createdAt: createdAt,
                discoveredModelsJson: discoveredModelsJson,
                detectedTier: detectedTier,
                routingPreference: routingPreference,
                autoSelectModel: autoSelectModel,
                preferredModelOverride: preferredModelOverride,
                customBaseUrl: customBaseUrl,
                supportsAudioTranscription: supportsAudioTranscription,
                cooldownReason: cooldownReason,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String provider,
                required String label,
                required String modelId,
                required String maskedSuffix,
                Value<int> priorityOrder = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<DateTime?> cooldownUntil = const Value.absent(),
                Value<int> consecutiveFailures = const Value.absent(),
                Value<int> totalRequests = const Value.absent(),
                Value<String?> lastErrorCode = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> discoveredModelsJson = const Value.absent(),
                Value<String> detectedTier = const Value.absent(),
                Value<String> routingPreference = const Value.absent(),
                Value<bool> autoSelectModel = const Value.absent(),
                Value<String?> preferredModelOverride = const Value.absent(),
                Value<String?> customBaseUrl = const Value.absent(),
                Value<bool> supportsAudioTranscription = const Value.absent(),
                Value<String> cooldownReason = const Value.absent(),
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AiProviderKeysCompanion.insert(
                id: id,
                provider: provider,
                label: label,
                modelId: modelId,
                maskedSuffix: maskedSuffix,
                priorityOrder: priorityOrder,
                isEnabled: isEnabled,
                cooldownUntil: cooldownUntil,
                consecutiveFailures: consecutiveFailures,
                totalRequests: totalRequests,
                lastErrorCode: lastErrorCode,
                createdAt: createdAt,
                discoveredModelsJson: discoveredModelsJson,
                detectedTier: detectedTier,
                routingPreference: routingPreference,
                autoSelectModel: autoSelectModel,
                preferredModelOverride: preferredModelOverride,
                customBaseUrl: customBaseUrl,
                supportsAudioTranscription: supportsAudioTranscription,
                cooldownReason: cooldownReason,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AiProviderKeysTable, AiProviderKeyRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AiProviderKeysTable,
                    AiProviderKeyRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AiProviderKeysTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AiProviderKeysTable,
      AiProviderKeyRow,
      $$AiProviderKeysTableFilterComposer,
      $$AiProviderKeysTableOrderingComposer,
      $$AiProviderKeysTableAnnotationComposer,
      $$AiProviderKeysTableCreateCompanionBuilder,
      $$AiProviderKeysTableUpdateCompanionBuilder,
      (
        AiProviderKeyRow,
        BaseReferences<_$AppDatabase, $AiProviderKeysTable, AiProviderKeyRow>,
      ),
      AiProviderKeyRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$AppPreferencesTableTableManager get appPreferences =>
      $$AppPreferencesTableTableManager(_db, _db.appPreferences);
  $$AiProviderKeysTableTableManager get aiProviderKeys =>
      $$AiProviderKeysTableTableManager(_db, _db.aiProviderKeys);
}
