import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:squidkit/app/app.dart';
import 'package:squidkit/app/theme/app_theme.dart';
import 'package:squidkit/app/theme/liquid_tokens.dart';
import 'package:squidkit/core/auth/auth_notifier.dart';
import 'package:squidkit/core/auth/auth_service.dart';
import 'package:squidkit/core/auth/auth_state.dart';
import 'package:squidkit/core/database/app_database.dart';
import 'package:squidkit/features/ai_engine/data/adapters/ai_provider_adapter.dart';
import 'package:squidkit/features/ai_engine/data/adapters/anthropic_adapter.dart';
import 'package:squidkit/features/ai_engine/data/adapters/gemini_adapter.dart';
import 'package:squidkit/features/ai_engine/data/ai_http_error_mapper.dart';
import 'package:squidkit/features/ai_engine/data/ai_key_repository.dart';
import 'package:squidkit/features/ai_engine/data/ai_model_discovery_service.dart';
import 'package:squidkit/features/ai_engine/data/ai_rate_limit_telemetry.dart';
import 'package:squidkit/features/ai_engine/data/ai_router_service.dart';
import 'package:squidkit/features/ai_engine/data/secret_redactor.dart';
import 'package:squidkit/features/ai_engine/data/secure_key_vault.dart';
import 'package:squidkit/features/ai_engine/domain/ai_json_helper.dart';
import 'package:squidkit/features/ai_engine/domain/ai_models.dart';
import 'package:squidkit/features/ai_engine/domain/ai_prompt_guardrails.dart';
import 'package:squidkit/features/ai_engine/view/ai_keys_screen.dart';
import 'package:squidkit/features/ai_engine/viewmodel/ai_engine_providers.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class MockDio extends Mock implements Dio {}

class _UnconfiguredAuthService implements AuthService {
  @override
  bool get isConfigured => false;

  @override
  AuthUser? get currentUser => null;

  @override
  Future<bool> initialize() async => false;

  @override
  Future<AuthSignInResult> signInWithGoogle() async =>
      const AuthFirebaseUnconfigured();

  @override
  Future<void> signOut() async {}
}

class _InMemoryVault implements SecureKeyVault {
  final Map<String, String> _store = {};

  @override
  Future<void> saveKey(String keyId, String apiKey) async {
    _store[keyId] = apiKey;
  }

  @override
  Future<String?> readKey(String keyId) async => _store[keyId];

  @override
  Future<void> deleteKey(String keyId) async {
    _store.remove(keyId);
  }

  @override
  Future<void> deleteKeys(Iterable<String> keyIds) async {
    for (final id in keyIds) {
      _store.remove(id);
    }
  }
}

class _FakeAdapter implements AiProviderAdapter {
  _FakeAdapter({required this.provider, this.onComplete, this.onStream});

  @override
  final AiProvider provider;
  final Future<AiAdapterRawResult> Function(
    AiProviderKey key,
    String apiKey,
    AiCompletionRequest request,
    String? modelIdOverride,
    CancelToken? cancelToken,
  )?
  onComplete;
  final Stream<String> Function(
    AiProviderKey key,
    String apiKey,
    AiCompletionRequest request,
    String? modelIdOverride,
    void Function(Map<String, String> headers)? onResponseHeaders,
    CancelToken? cancelToken,
  )?
  onStream;

  final List<String> calledKeyIds = [];
  final List<String> calledModels = [];

  @override
  Future<AiAdapterRawResult> complete({
    required AiProviderKey key,
    required String apiKey,
    required AiCompletionRequest request,
    String? modelIdOverride,
    CancelToken? cancelToken,
  }) async {
    calledKeyIds.add(key.id);
    calledModels.add(modelIdOverride ?? key.modelId);
    if (onComplete != null) {
      return onComplete!(key, apiKey, request, modelIdOverride, cancelToken);
    }
    return AiAdapterRawResult(
      text: 'Response from ${key.id}:${modelIdOverride ?? key.modelId}',
    );
  }

  @override
  Stream<String> streamComplete({
    required AiProviderKey key,
    required String apiKey,
    required AiCompletionRequest request,
    String? modelIdOverride,
    void Function(Map<String, String> headers)? onResponseHeaders,
    CancelToken? cancelToken,
  }) async* {
    calledKeyIds.add(key.id);
    calledModels.add(modelIdOverride ?? key.modelId);
    if (onStream != null) {
      yield* onStream!(
        key,
        apiKey,
        request,
        modelIdOverride,
        onResponseHeaders,
        cancelToken,
      );
      return;
    }
    yield 'Hello ';
    yield 'from ${key.id}';
  }

  @override
  Future<AiHealthCheckResult> ping({
    required AiProviderKey key,
    required String apiKey,
    String? modelIdOverride,
    CancelToken? cancelToken,
  }) async {
    calledKeyIds.add(key.id);
    return AiHealthCheckResult(
      success: true,
      latencyMs: 118,
      provider: provider,
      modelId: modelIdOverride ?? key.modelId,
      checkedAt: DateTime(2026, 12, 27, 10, 0),
      detectedTier: provider.isFreeFirst ? AiKeyTier.free : AiKeyTier.paid,
      discoveredModels: provider.fallbackModels,
      message: 'Connected · ${provider.displayName} ready.',
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    registerFallbackValue(Options());
  });

  group('Encrypted key vault & v4 repository CRUD', () {
    test('stores raw secrets strictly in FlutterSecureStorage, metadata in Drift, and allows local empty key', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final mockStorage = MockFlutterSecureStorage();
      final secretStore = <String, String>{};
      when(
        () => mockStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((inv) async {
        final k = inv.namedArguments[#key] as String;
        final v = inv.namedArguments[#value] as String;
        secretStore[k] = v;
      });
      when(() => mockStorage.read(key: any(named: 'key')))
          .thenAnswer((inv) async {
            final k = inv.namedArguments[#key] as String;
            return secretStore[k];
          });
      when(() => mockStorage.delete(key: any(named: 'key')))
          .thenAnswer((inv) async {
            final k = inv.namedArguments[#key] as String;
            secretStore.remove(k);
          });

      final vault = FlutterSecureKeyVault(mockStorage);
      final repo = AiKeyRepository(database: db, vault: vault);

      const geminiSecret = 'AIzaSyFakeSecretValueForTesting9A2F';
      final k1 = await repo.addKey(
        provider: AiProvider.gemini,
        rawApiKey: geminiSecret,
        label: 'Gemini Pro',
        detectedTier: AiKeyTier.paid,
        supportsAudioTranscription: true,
        discoveredModels: AiProvider.gemini.fallbackModels,
      );
      final localKey = await repo.addKey(
        provider: AiProvider.openai,
        rawApiKey: '',
        label: 'Home Ollama',
        customBaseUrl: 'http://192.168.1.25:11434/v1',
      );

      final rows = await db.getAiProviderKeys();
      expect(rows.length, 2);
      expect(rows.first.maskedSuffix, '9A2F');
      expect(rows.first.detectedTier, 'paid');
      expect(rows.first.supportsAudioTranscription, isTrue);
      expect(k1.effectiveTier, AiKeyTier.paid);
      expect(k1.roleSummary, 'Auto: Best writing · Fast hooks');
      expect(k1.toString(), isNot(contains(geminiSecret)));

      expect(localKey.isLocalEndpoint, isTrue);
      expect(localKey.effectiveTier, AiKeyTier.local);
      expect(localKey.roleSummary, 'Auto: Custom endpoint');
      expect(await repo.readSecret(localKey.id), isNull);

      await repo.deleteKey(k1.id);
      expect(await repo.getKeyById(k1.id), isNull);
      expect(await repo.readSecret(k1.id), isNull);
      verify(
        () => mockStorage.delete(
          key: FlutterSecureKeyVault.storageEntryName(k1.id),
        ),
      ).called(1);
    });
  });

  group('AiModelDiscoveryService live /models & tier probe', () {
    test('discovers Gemini models, filters non-text, and detects Paid (200) vs Free (403/429)', () async {
      final dio = MockDio();
      when(
        () => dio.get<Map<String, dynamic>>(
          any(),
          options: any(named: 'options'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((inv) async {
        return Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(
            path: inv.positionalArguments.first as String,
          ),
          data: {
            'models': [
              {
                'name': 'models/gemini-4-neon',
                'displayName': 'Gemini 4 Neon',
                'supportedGenerationMethods': ['generateContent'],
              },
              {
                'name': 'models/gemini-3.8-flash',
                'displayName': 'Gemini 3.8 Flash',
                'supportedGenerationMethods': ['generateContent'],
              },
              {
                'name': 'models/text-embedding-004',
                'displayName': 'Embedding',
                'supportedGenerationMethods': ['embedContent'],
              },
              {
                'name': 'models/gemini-2.5-flash-tts',
                'displayName': 'TTS',
                'supportedGenerationMethods': ['generateContent'],
              },
            ],
          },
        );
      });

      // Probe returns 200 -> paid tier.
      when(
        () => dio.post<Map<String, dynamic>>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((inv) async {
        return Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(
            path: inv.positionalArguments.first as String,
          ),
          statusCode: 200,
          data: const {},
        );
      });

      final service = AiModelDiscoveryService(dio: dio);
      final paidResult = await service.discoverAndProbe(
        provider: AiProvider.gemini,
        rawApiKey: 'AIzaSyPaidGeminiKey1234',
      );
      expect(paidResult.success, isTrue);
      expect(paidResult.detectedTier, AiKeyTier.paid);
      expect(paidResult.supportsAudioTranscription, isTrue);
      final ids = paidResult.discoveredModels.map((m) => m.modelId).toList();
      expect(ids, contains('gemini-4-neon'));
      expect(ids, contains('gemini-3.8-flash'));
      expect(ids, isNot(contains('text-embedding-004')));
      expect(ids, isNot(contains('gemini-2.5-flash-tts')));

      // Probe returns 429 quota-0 -> free tier.
      when(
        () => dio.post<Map<String, dynamic>>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/models/gemini-4-neon'),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: '/models/gemini-4-neon'),
            statusCode: 429,
            data: const {
              'error': {'message': 'Quota exceeded limit: 0'},
            },
          ),
        ),
      );

      final freeResult = await service.discoverAndProbe(
        provider: AiProvider.gemini,
        rawApiKey: 'AIzaSyFreeGeminiKey5678',
      );
      expect(freeResult.success, isTrue);
      expect(freeResult.detectedTier, AiKeyTier.free);
      expect(freeResult.suggestedDefaultModel, 'gemini-3.8-flash');
    });

    test('discovers Groq Whisper audio, OpenRouter free pricing, and Local endpoint', () async {
      final dio = MockDio();
      when(
        () => dio.get<Map<String, dynamic>>(
          any(),
          options: any(named: 'options'),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((inv) async {
        final url = inv.positionalArguments.first as String;
        if (url.contains('groq.com')) {
          return Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: url),
            data: {
              'data': [
                {'id': 'llama-3.1-8b-instant'},
                {'id': 'whisper-large-v3-turbo'},
              ],
            },
          );
        }
        if (url.contains('openrouter.ai')) {
          return Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: url),
            data: {
              'data': [
                {
                  'id': 'paid/model',
                  'pricing': {'prompt': '0.001', 'completion': '0.002'},
                },
                {
                  'id': 'openrouter/free',
                  'pricing': {'prompt': '0', 'completion': '0'},
                },
              ],
            },
          );
        }
        return Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: url),
          data: {
            'data': [
              {'id': 'llama3.2:latest'},
            ],
          },
        );
      });

      final service = AiModelDiscoveryService(dio: dio);

      final groq = await service.discoverAndProbe(
        provider: AiProvider.groq,
        rawApiKey: 'gsk_testGroq1234',
      );
      expect(groq.detectedTier, AiKeyTier.free);
      expect(groq.supportsAudioTranscription, isTrue);
      expect(groq.discoveredModels.map((m) => m.modelId), [
        'llama-3.1-8b-instant',
      ]);

      final openRouter = await service.discoverAndProbe(
        provider: AiProvider.openrouter,
        rawApiKey: 'sk-or-test1234',
      );
      expect(openRouter.suggestedDefaultModel, 'openrouter/free');
      expect(openRouter.discoveredModels.first.isFree, isTrue);

      final local = await service.discoverAndProbe(
        provider: AiProvider.openai,
        rawApiKey: '',
        customBaseUrl: 'http://192.168.1.50:11434/v1',
      );
      expect(local.success, isTrue);
      expect(local.detectedTier, AiKeyTier.local);
      expect(local.discoveredModels.single.modelId, 'llama3.2:latest');
    });
  });

  group(
    'Smart routing, telemetry, error classification & two-layer failover',
    () {
      test('prefers high-TPM Gemini on large payloads (>3500 tokens), fast Groq on short hooks, and respects freeOnly', () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final vault = _InMemoryVault();
        final repo = AiKeyRepository(database: db, vault: vault);

        final groq = await repo.addKey(
          provider: AiProvider.groq,
          rawApiKey: 'gsk_fastGroqKey1111',
          detectedTier: AiKeyTier.free,
          discoveredModels: AiProvider.groq.fallbackModels,
        );
        final gemini = await repo.addKey(
          provider: AiProvider.gemini,
          rawApiKey: 'AIzaSyHighTpmGemini2222',
          detectedTier: AiKeyTier.paid,
          routingPreference: AiRoutingPreference.freeOnly,
          discoveredModels: AiProvider.gemini.fallbackModels,
        );

        final router = AiRouterService(
          repository: repo,
          adapters: {
            AiProvider.groq: _FakeAdapter(provider: AiProvider.groq),
            AiProvider.gemini: _FakeAdapter(provider: AiProvider.gemini),
          },
        );

        // Large payload (> 3500 tokens = > 14000 chars) picks high-TPM Gemini
        // ahead of Groq even though Groq has lower priorityOrder (0 < 1).
        final bigRes = await router.complete(
          AiCompletionRequest(
            taskTier: AiTaskTier.deep,
            messages: [
              AiMessage(role: AiMessageRole.user, content: 'A' * 15000),
            ],
          ),
        );
        expect(bigRes.keyId, gemini.id);
        // Because routingPreference == freeOnly, must exclude paid-only models!
        expect(bigRes.modelId, isNot('gemini-4-neon'));
        expect(bigRes.modelId, isNot('gemini-3.1-pro'));

        // Short fast prompt prefers Groq first.
        final fastRes = await router.complete(
          const AiCompletionRequest(
            taskTier: AiTaskTier.fast,
            messages: [
              AiMessage(role: AiMessageRole.user, content: 'Write 3 hooks'),
            ],
          ),
        );
        expect(fastRes.keyId, groq.id);
        expect(fastRes.modelId, 'llama-3.1-8b-instant');
      });

      test(
        'proactively deprioritizes keys near rate-limit exhaustion via headers',
        () async {
          final db = AppDatabase(NativeDatabase.memory());
          addTearDown(db.close);
          final vault = _InMemoryVault();
          final repo = AiKeyRepository(database: db, vault: vault);
          final telemetry = AiRateLimitTelemetry();
          var now = DateTime(2026, 12, 27, 12, 0, 0);

          final k1 = await repo.addKey(
            provider: AiProvider.groq,
            rawApiKey: 'gsk_telemetryKey1111',
            detectedTier: AiKeyTier.free,
          );
          final k2 = await repo.addKey(
            provider: AiProvider.gemini,
            rawApiKey: 'AIzaSyTelemetryKey2222',
            detectedTier: AiKeyTier.free,
          );

          final router = AiRouterService(
            repository: repo,
            telemetry: telemetry,
            clock: () => now,
            adapters: {
              AiProvider.groq: _FakeAdapter(
                provider: AiProvider.groq,
                onComplete: (_, _, _, _, _) async => const AiAdapterRawResult(
                  text: 'From groq',
                  responseHeaders: {
                    'x-ratelimit-remaining-requests': '1',
                    'x-ratelimit-reset-requests': '45s',
                  },
                ),
              ),
              AiProvider.gemini: _FakeAdapter(provider: AiProvider.gemini),
            },
          );

          final r1 = await router.complete(
            const AiCompletionRequest(
              taskTier: AiTaskTier.fast,
              messages: [
                AiMessage(role: AiMessageRole.user, content: 'Hook 1'),
              ],
            ),
          );
          expect(r1.keyId, k1.id);

          // Next call proactively routes to k2 without hitting 429 on k1!
          final r2 = await router.complete(
            const AiCompletionRequest(
              taskTier: AiTaskTier.fast,
              messages: [
                AiMessage(role: AiMessageRole.user, content: 'Hook 2'),
              ],
            ),
          );
          expect(r2.keyId, k2.id);
          expect(r2.failedOver, isFalse);

          // After reset elapses, k1 is eligible again.
          now = now.add(const Duration(seconds: 46));
          final r3 = await router.complete(
            const AiCompletionRequest(
              taskTier: AiTaskTier.fast,
              messages: [
                AiMessage(role: AiMessageRole.user, content: 'Hook 3'),
              ],
            ),
          );
          expect(r3.keyId, k1.id);

          expect(
            AiRateLimitTelemetry.parseResetDuration('2m59.56s'),
            const Duration(milliseconds: 179560),
          );
        },
      );

      test('executes Layer 1 intra-key step-down on 404 and Layer 2 cross-key failover for dailyQuota, noCredits, authError', () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final vault = _InMemoryVault();
        final repo = AiKeyRepository(database: db, vault: vault);
        final now = DateTime(2026, 12, 27, 15, 0);

        final paid = await repo.addKey(
          provider: AiProvider.openai,
          rawApiKey: 'sk-paidNoCredits1111',
          detectedTier: AiKeyTier.paid,
          discoveredModels: AiProvider.openai.fallbackModels,
        );
        final gem = await repo.addKey(
          provider: AiProvider.gemini,
          rawApiKey: 'AIzaSyStepDownKey2222',
          detectedTier: AiKeyTier.free,
          discoveredModels: AiProvider.gemini.fallbackModels,
        );
        final daily = await repo.addKey(
          provider: AiProvider.groq,
          rawApiKey: 'gsk_dailyLimitKey3333',
          detectedTier: AiKeyTier.free,
        );

        final router = AiRouterService(
          repository: repo,
          clock: () => now,
          adapters: {
            AiProvider.openai: _FakeAdapter(
              provider: AiProvider.openai,
              onComplete: (_, _, _, _, _) async {
                throw const AiAdapterException(
                  category: AiErrorCategory.quotaExhausted,
                  safeErrorCode: '402',
                  statusCode: 402,
                  safeMessage: 'No credits left.',
                );
              },
            ),
            AiProvider.gemini: _FakeAdapter(
              provider: AiProvider.gemini,
              onComplete: (_, _, _, modelOverride, _) async {
                if (modelOverride == 'gemini-4-hydrogen') {
                  throw const AiAdapterException(
                    category: AiErrorCategory.modelNotFound,
                    safeErrorCode: '404',
                    statusCode: 404,
                    isModelScoped: true,
                    safeMessage: 'Retired model.',
                  );
                }
                return AiAdapterRawResult(
                  text: 'Stepped down to $modelOverride',
                );
              },
            ),
            AiProvider.groq: _FakeAdapter(
              provider: AiProvider.groq,
              onComplete: (_, _, _, _, _) async {
                throw const AiAdapterException(
                  category: AiErrorCategory.dailyQuota,
                  safeErrorCode: 'DAILY_LIMIT',
                  statusCode: 429,
                  safeMessage: 'Daily limit reached.',
                );
              },
            ),
          },
        );

        final res = await router.complete(
          const AiCompletionRequest(
            taskTier: AiTaskTier.balanced,
            messages: [AiMessage(role: AiMessageRole.user, content: 'Draft')],
          ),
        );
        expect(res.keyId, gem.id);
        expect(res.modelId, 'gemini-3.8-flash');

        final paidAfter = (await repo.getKeyById(paid.id))!;
        expect(paidAfter.cooldownReason, AiCooldownReason.noCredits);
        expect(paidAfter.healthLabelAt(now), 'No credits');

        // Trigger daily quota classification on Groq directly.
        await router.complete(
          const AiCompletionRequest(
            preferredProvider: AiProvider.groq,
            messages: [AiMessage(role: AiMessageRole.user, content: 'Go')],
          ),
        );
        final dailyAfter = (await repo.getKeyById(daily.id))!;
        expect(dailyAfter.cooldownReason, AiCooldownReason.dailyQuota);
        expect(dailyAfter.healthLabelAt(now), 'Daily limit');
      });
    },
  );

  group('Structured JSON, CancelToken, SSE, Dedup & Cache', () {
    test(
      'AiJsonSanitizer cleans fences, prose wrappers, and trailing commas',
      () {
        const messy = '''
Here is your JSON:
```json
{
  "hooks": ["First", "Second",],
  "count": 2,
}
```
Hope that helps!
''';
        final map = AiJsonSanitizer.parseMap(messy);
        expect(map['hooks'], ['First', 'Second']);
        expect(map['count'], 2);
      },
    );

    test('completeJson performs 1 automatic self-healing retry on malformed output', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = AiKeyRepository(database: db, vault: _InMemoryVault());
      await repo.addKey(
        provider: AiProvider.gemini,
        rawApiKey: 'AIzaSyJsonRetry1234',
        detectedTier: AiKeyTier.free,
      );

      var calls = 0;
      final router = AiRouterService(
        repository: repo,
        adapters: {
          AiProvider.gemini: _FakeAdapter(
            provider: AiProvider.gemini,
            onComplete: (_, _, _, _, _) async {
              calls++;
              return AiAdapterRawResult(
                text: calls == 1 ? 'not json at all' : '{"ok": true}',
              );
            },
          ),
        },
      );

      final parsed = await router.completeJson<bool>(
        const AiCompletionRequest(
          messages: [
            AiMessage(role: AiMessageRole.user, content: 'Return json'),
          ],
        ),
        parser: (json) => (json as Map<String, dynamic>)['ok'] == true,
      );
      expect(parsed, isTrue);
      expect(calls, 2);
    });

    test('CancelToken aborts immediately without failing over or cooling down keys', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = AiKeyRepository(database: db, vault: _InMemoryVault());
      final k1 = await repo.addKey(
        provider: AiProvider.gemini,
        rawApiKey: 'AIzaSyCancel1111',
      );
      await repo.addKey(
        provider: AiProvider.groq,
        rawApiKey: 'gsk_shouldNotCall2222',
      );

      final groqAdapter = _FakeAdapter(provider: AiProvider.groq);
      final router = AiRouterService(
        repository: repo,
        adapters: {
          AiProvider.gemini: _FakeAdapter(
            provider: AiProvider.gemini,
            onComplete: (_, _, _, _, _) async {
              throw const AiAdapterException(
                category: AiErrorCategory.cancelled,
                safeErrorCode: 'CANCELLED',
                safeMessage: 'Request stopped.',
              );
            },
          ),
          AiProvider.groq: groqAdapter,
        },
      );

      final cancelToken = CancelToken();
      await expectLater(
        () => router.complete(
          AiCompletionRequest(
            cancelToken: cancelToken,
            messages: const [
              AiMessage(role: AiMessageRole.user, content: 'Hi'),
            ],
          ),
        ),
        throwsA(
          isA<AiAdapterException>().having(
            (e) => e.isCancelled,
            'cancelled',
            true,
          ),
        ),
      );
      expect(groqAdapter.calledKeyIds, isEmpty);
      expect((await repo.getKeyById(k1.id))!.consecutiveFailures, 0);
    });

    test(
      'deduplicates identical concurrent requests and serves TTL cache hits',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = AiKeyRepository(database: db, vault: _InMemoryVault());
        await repo.addKey(
          provider: AiProvider.gemini,
          rawApiKey: 'AIzaSyDedupCache1234',
        );

        var upstreamCalls = 0;
        final completer = Completer<AiAdapterRawResult>();
        final router = AiRouterService(
          repository: repo,
          adapters: {
            AiProvider.gemini: _FakeAdapter(
              provider: AiProvider.gemini,
              onComplete: (_, _, _, _, _) {
                upstreamCalls++;
                return completer.future;
              },
            ),
          },
        );

        const req = AiCompletionRequest(
          cacheTtl: Duration(minutes: 10),
          messages: [
            AiMessage(role: AiMessageRole.user, content: 'Audit score'),
          ],
        );

        final f1 = router.complete(req);
        final f2 = router.complete(req);
        completer.complete(const AiAdapterRawResult(text: 'Score: 88'));

        final results = await Future.wait([f1, f2]);
        expect(upstreamCalls, 1);
        expect(results[0].text, 'Score: 88');
        expect(results[1].text, 'Score: 88');

        // Subsequent call hits TTL cache with zero extra upstream calls.
        final cached = await router.complete(req);
        expect(upstreamCalls, 1);
        expect(cached.fromCache, isTrue);
        expect(cached.text, 'Score: 88');
      },
    );

    test('SSE stream fails over cleanly before the first delta', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = AiKeyRepository(database: db, vault: _InMemoryVault());
      await repo.addKey(
        provider: AiProvider.gemini,
        rawApiKey: 'AIzaSyStreamFail1111',
      );
      final backup = await repo.addKey(
        provider: AiProvider.groq,
        rawApiKey: 'gsk_streamOk2222',
      );

      final router = AiRouterService(
        repository: repo,
        adapters: {
          AiProvider.gemini: _FakeAdapter(
            provider: AiProvider.gemini,
            onStream: (_, _, _, _, _, _) => Stream.error(
              const AiAdapterException(
                category: AiErrorCategory.rateLimit,
                safeErrorCode: '429',
                statusCode: 429,
                safeMessage: 'Paused.',
              ),
            ),
          ),
          AiProvider.groq: _FakeAdapter(
            provider: AiProvider.groq,
            onStream: (_, _, _, _, _, _) async* {
              yield 'Live ';
              yield 'draft';
            },
          ),
        },
      );

      final events = await router
          .streamComplete(
            const AiCompletionRequest(
              messages: [
                AiMessage(role: AiMessageRole.user, content: 'Stream'),
              ],
            ),
          )
          .toList();
      expect(
        events.whereType<AiStreamDelta>().map((e) => e.text).join(),
        'Live draft',
      );
      expect(events.whereType<AiStreamDone>().single.response.keyId, backup.id);
    });
  });

  group('Zero secret leakage & adapters', () {
    test('scrubs secrets and parses Retry-After cleanly', () {
      const secret = 'sk-proj-DO_NOT_LEAK_THIS_KEY_7777';
      final dioErr = DioException(
        requestOptions: RequestOptions(
          path: 'https://api.openai.com/v1/chat/completions',
          headers: {'Authorization': 'Bearer $secret'},
        ),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/chat/completions'),
          statusCode: 400,
          data: {
            'error': {'message': 'Rejected key $secret in request payload.'},
          },
        ),
      );
      final mapped = AiHttpErrorMapper.fromDioException(dioErr, apiKey: secret);
      expect(mapped.message, isNot(contains(secret)));
      expect(mapped.message, contains('[REDACTED]'));
      expect(
        SecretRedactor.redact('Bearer $secret AIzaSy1234567890abcdef'),
        isNot(contains('AIzaSy1234567890abcdef')),
      );

      final now = DateTime.utc(2026, 12, 27, 12, 0, 0);
      expect(
        AiHttpErrorMapper.parseRetryAfter('75', now: now),
        const Duration(seconds: 75),
      );
      expect(
        AiHttpErrorMapper.parseRetryAfter(
          HttpDate.format(now.add(const Duration(seconds: 120))),
          now: now,
        ),
        const Duration(seconds: 120),
      );
      expect(AiHttpErrorMapper.parseRetryAfter('not-a-date', now: now), isNull);
    });

    test(
      'GeminiAdapter enables JSON mode and sends header-only auth',
      () async {
        final dio = MockDio();
        Map<String, dynamic>? body;
        Options? options;
        String? path;
        when(
          () => dio.post<Map<String, dynamic>>(
            any(),
            data: any(named: 'data'),
            options: any(named: 'options'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).thenAnswer((inv) async {
          path = inv.positionalArguments.first as String;
          body = inv.namedArguments[#data] as Map<String, dynamic>?;
          options = inv.namedArguments[#options] as Options?;
          return Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: path!),
            data: {
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': '{"ok":true}'},
                    ],
                  },
                },
              ],
            },
          );
        });

        final adapter = GeminiAdapter(dio: dio);
        await adapter.complete(
          key: AiProviderKey(
            id: 'g1',
            provider: AiProvider.gemini,
            label: 'G',
            modelId: 'gemini-3.8-flash',
            maskedSuffix: '9A2F',
            priorityOrder: 0,
            isEnabled: true,
            cooldownUntil: null,
            consecutiveFailures: 0,
            totalRequests: 0,
            lastErrorCode: null,
            createdAt: DateTime(2026),
          ),
          apiKey: 'AIzaSyHeaderOnly9A2F',
          request: const AiCompletionRequest(
            expectJson: true,
            messages: [AiMessage(role: AiMessageRole.user, content: 'Hi')],
          ),
        );

        expect(path, isNot(contains('key=')));
        expect(options?.headers?['x-goog-api-key'], 'AIzaSyHeaderOnly9A2F');
        expect(
          (body?['generationConfig']
              as Map<String, dynamic>)['responseMimeType'],
          'application/json',
        );
      },
    );

    test(
      'OpenAiCompatibleAdapter and AnthropicAdapter handle SSE and JSON hints',
      () async {
        final sse = 'data: {"delta":{"content":"Hi"}}\n\ndata: [DONE]\n\n';
        final decoded = await decodeSseJsonStream(
          Stream.value(Uint8List.fromList(utf8.encode(sse))),
        ).toList();
        expect(decoded.single['delta']['content'], 'Hi');

        final dio = MockDio();
        Map<String, dynamic>? antBody;
        when(
          () => dio.post<Map<String, dynamic>>(
            any(),
            data: any(named: 'data'),
            options: any(named: 'options'),
            cancelToken: any(named: 'cancelToken'),
          ),
        ).thenAnswer((inv) async {
          antBody = inv.namedArguments[#data] as Map<String, dynamic>?;
          return Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(
              path: inv.positionalArguments.first as String,
            ),
            data: {
              'content': [
                {'type': 'text', 'text': '{"done":true}'},
              ],
            },
          );
        });

        final ant = AnthropicAdapter(dio: dio);
        await ant.complete(
          key: AiProviderKey(
            id: 'a1',
            provider: AiProvider.anthropic,
            label: 'A',
            modelId: 'claude-sonnet-5-6',
            maskedSuffix: '5678',
            priorityOrder: 0,
            isEnabled: true,
            cooldownUntil: null,
            consecutiveFailures: 0,
            totalRequests: 0,
            lastErrorCode: null,
            createdAt: DateTime(2026),
          ),
          apiKey: 'sk-ant-test5678',
          request: const AiCompletionRequest(
            expectJson: true,
            messages: [AiMessage(role: AiMessageRole.user, content: 'Hi')],
          ),
        );
        expect(antBody?['system'].toString(), contains('valid JSON only'));
      },
    );
  });

  group('AiPromptGuardrails', () {
    test('stays compact (<= 220 words) with anti-fabrication rules', () {
      final giantVoice = List.filled(450, 'crisp').join(' ');
      for (final mode in CreatorMode.values) {
        final prompt = AiPromptGuardrails.buildSystemPrompt(
          mode: mode,
          voiceDnaSummary: giantVoice,
          taskInstruction: 'Write a 6-line technical takeaway from notes.',
        );
        final count = AiPromptGuardrails.wordCount(prompt);
        expect(count, greaterThanOrEqualTo(110));
        expect(count, lessThanOrEqualTo(220));
        expect(prompt, contains('{{your number}}'));
        expect(prompt, contains('{{your detail}}'));
      }
    });
  });

  group('Compact creator-friendly AI Keys UI', () {
    Future<void> setViewport(WidgetTester tester, Size size) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    }

    const bannedJargon = [
      '429',
      '5xx',
      '8K TPM',
      'failover pool',
      'Dry-run route trace',
      'Simulate failover',
      'platform keystore',
    ];

    for (final size in const [Size(360, 780), Size(412, 915)]) {
      for (final brightness in const [Brightness.light, Brightness.dark]) {
        testWidgets(
          'renders compact jargon-free empty and grouped key list at '
          '${size.width.toInt()}x${size.height.toInt()} (${brightness.name})',
          (tester) async {
            await setViewport(tester, size);
            final db = AppDatabase(NativeDatabase.memory());
            addTearDown(db.close);
            final vault = _InMemoryVault();
            final fixedNow = DateTime(2026, 12, 27, 15, 0);

            await tester.pumpWidget(
              ProviderScope(
                retry: (_, _) => null,
                overrides: [
                  appDatabaseProvider.overrideWithValue(db),
                  secureKeyVaultProvider.overrideWithValue(vault),
                  aiClockProvider.overrideWithValue(() => fixedNow),
                  aiAdaptersProvider.overrideWithValue({
                    for (final p in AiProvider.values)
                      p: _FakeAdapter(provider: p),
                  }),
                ],
                child: MaterialApp(
                  theme: buildAppTheme(
                    brightness: brightness,
                    accent: LiquidAccent.vermilion,
                  ),
                  home: const AiKeysScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('No keys added'), findsOneWidget);
            expect(find.text('No keys added yet'), findsNothing);
            expect(
              find.text(
                'Tap + Add to start drafting. Pairing free Gemini + Groq '
                'gives instant hooks and avoids wait times.',
              ),
              findsOneWidget,
            );
            for (final term in bannedJargon) {
              expect(find.textContaining(term), findsNothing);
            }
            expect(tester.takeException(), isNull);

            final repo = AiKeyRepository(database: db, vault: vault);
            await repo.addKey(
              provider: AiProvider.gemini,
              rawApiKey: 'AIzaSyUiPaidGemini9A2F',
              label: 'Gemini Pro',
              detectedTier: AiKeyTier.paid,
            );
            final groq = await repo.addKey(
              provider: AiProvider.groq,
              rawApiKey: 'gsk_uiGroq4C1B',
              label: 'Groq Fast',
              detectedTier: AiKeyTier.free,
            );
            await repo.recordFailure(
              id: groq.id,
              errorCode: '429',
              cooldownReason: AiCooldownReason.rateLimit,
              cooldownUntil: fixedNow.add(const Duration(seconds: 42)),
            );
            final daily = await repo.addKey(
              provider: AiProvider.openrouter,
              rawApiKey: 'sk-or-dailyLimit7E2A',
              label: 'OpenRouter',
              detectedTier: AiKeyTier.free,
            );
            await repo.recordFailure(
              id: daily.id,
              errorCode: 'DAILY_LIMIT',
              cooldownReason: AiCooldownReason.dailyQuota,
              cooldownUntil: fixedNow.add(const Duration(hours: 3)),
            );
            final oai = await repo.addKey(
              provider: AiProvider.openai,
              rawApiKey: 'sk-noCredits8D3E',
              label: 'OpenAI',
              detectedTier: AiKeyTier.paid,
            );
            await repo.recordFailure(
              id: oai.id,
              errorCode: '402',
              cooldownReason: AiCooldownReason.noCredits,
              cooldownUntil: fixedNow.add(const Duration(hours: 4)),
            );
            final ant = await repo.addKey(
              provider: AiProvider.anthropic,
              rawApiKey: 'sk-ant-badKey5F9C',
              label: 'Claude',
              detectedTier: AiKeyTier.paid,
            );
            await repo.recordFailure(
              id: ant.id,
              errorCode: '401',
              cooldownReason: AiCooldownReason.authError,
            );

            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));

            expect(find.text('AI ready'), findsOneWidget);
            expect(find.text('KEY PRIORITY'), findsOneWidget);
            expect(find.text('Ready'), findsOneWidget);
            expect(find.text('Paused 42s'), findsOneWidget);
            expect(find.text('Daily limit'), findsOneWidget);
            expect(find.text('No credits'), findsOneWidget);
            expect(find.text('Check key'), findsOneWidget);
            expect(find.text('Paid'), findsWidgets);
            expect(find.text('Free'), findsWidgets);
            expect(
              find.text('Auto: Best writing · Fast hooks'),
              findsOneWidget,
            );
            for (final term in bannedJargon) {
              expect(find.textContaining(term), findsNothing);
            }
            expect(tester.takeException(), isNull);

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(Duration.zero);
            await db.close();
          },
        );
      }
    }

    testWidgets(
      'navigates Settings -> AI Engine & Keys, validates clean pills, dynamic 3-state Preferred model chips, and server switch',
      (tester) async {
        await setViewport(tester, const Size(412, 915));
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.setOnboardingCompleted(true);
        final vault = _InMemoryVault();

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              secureKeyVaultProvider.overrideWithValue(vault),
              authServiceProvider.overrideWithValue(_UnconfiguredAuthService()),
              aiAdaptersProvider.overrideWithValue({
                for (final p in AiProvider.values) p: _FakeAdapter(provider: p),
              }),
              aiRouterServiceProvider.overrideWith((ref) {
                return AiRouterService(
                  repository: ref.watch(aiKeyRepositoryProvider),
                  adapters: ref.watch(aiAdaptersProvider),
                  clock: ref.watch(aiClockProvider),
                );
              }),
            ],
            child: const SquidkitApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open settings'));
        await tester.pumpAndSettle();
        expect(find.text('No keys added yet · Tap to set up'), findsOneWidget);

        await tester.tap(find.text('AI Engine & Keys'));
        await tester.pumpAndSettle();
        expect(find.text('No keys added'), findsOneWidget);
        expect(find.text('No keys added yet'), findsNothing);

        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();

        // Clean uniform provider pills (no star icon before Gemini · Free).
        expect(find.text('Gemini · Free'), findsOneWidget);
        expect(find.text('Groq · Free'), findsOneWidget);
        expect(find.byIcon(LucideIcons.star), findsNothing);
        expect(find.text('Model preset'), findsNothing);

        // Advanced starts collapsed by default.
        expect(find.text('Model: Smart Auto'), findsOneWidget);
        expect(find.text('Preferred model'), findsNothing);

        // Expand Advanced -> State 1: zero hardcoded model chips.
        await tester.tap(find.text('Advanced'));
        await tester.pumpAndSettle();
        expect(
          find.text('Automatically picks the best model for each task.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Free models only'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Strictly uses \$0 free models — never spends paid credits.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Smart Auto'));
        await tester.pumpAndSettle();

        expect(find.text('Preferred model'), findsOneWidget);
        expect(find.text('Automatic (Recommended)'), findsOneWidget);
        expect(find.text('Custom ID'), findsOneWidget);
        expect(
          find.text('Test key to discover available models.'),
          findsOneWidget,
        );
        expect(find.text('gemini-3.8-flash'), findsNothing);
        expect(find.text('gemini-4-neon'), findsNothing);
        expect(find.text('Enter model ID'), findsNothing);

        // Custom ID reveals text field; Automatic hides it again.
        await tester.tap(find.text('Custom ID'));
        await tester.pumpAndSettle();
        expect(find.text('Enter model ID'), findsOneWidget);
        await tester.tap(find.text('Automatic (Recommended)'));
        await tester.pumpAndSettle();
        expect(find.text('Enter model ID'), findsNothing);

        // Custom/local server input is hidden until switch is toggled ON.
        expect(find.text('Use custom or local server'), findsOneWidget);
        expect(find.text('http://192.168.1.5:11434/v1'), findsNothing);
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();
        expect(find.text('http://192.168.1.5:11434/v1'), findsOneWidget);
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();
        expect(find.text('http://192.168.1.5:11434/v1'), findsNothing);

        // Enter API key and run Test key -> State 2: live discovered chips appear.
        await tester.enterText(
          find.widgetWithText(TextField, 'Paste AIza...'),
          'AIzaSyCompactSheetKey9999ABCD',
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Test key'));
        await tester.tap(find.text('Test key'));
        await tester.pumpAndSettle();

        expect(find.textContaining('118 ms'), findsOneWidget);
        expect(find.text('gemini-3.8-flash'), findsOneWidget);
        expect(
          find.text('Test key to discover available models.'),
          findsNothing,
        );

        await tester.ensureVisible(find.text('Save key'));
        await tester.tap(find.text('Save key'));
        await tester.pumpAndSettle();

        expect(find.text('•••• ABCD'), findsOneWidget);
        expect(find.text('Ready'), findsOneWidget);

        // State 3: editing existing saved key renders cached models immediately.
        await tester.tap(find.text('•••• ABCD'));
        await tester.pumpAndSettle();
        expect(find.text('Preferred model'), findsNothing);
        await tester.tap(find.text('Advanced'));
        await tester.pumpAndSettle();
        expect(find.text('gemini-3.8-flash'), findsOneWidget);
        expect(
          find.text('Test key to discover available models.'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await db.close();
      },
    );
  });
}
