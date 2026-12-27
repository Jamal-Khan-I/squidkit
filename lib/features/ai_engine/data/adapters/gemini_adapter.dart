import 'dart:async';

import 'package:dio/dio.dart';

import '../../domain/ai_models.dart';
import '../ai_http_error_mapper.dart';
import '../secret_redactor.dart';
import 'ai_provider_adapter.dart';

/// Adapter for Google Gemini REST API (`generativelanguage.googleapis.com`).
/// Passes the API key strictly via the `x-goog-api-key` header so credentials
/// never appear in request URLs, proxy logs, or exception metadata.
class GeminiAdapter implements AiProviderAdapter {
  GeminiAdapter({required this._dio, this.baseUrl});

  final Dio _dio;
  final String? baseUrl;

  @override
  AiProvider get provider => AiProvider.gemini;

  String _endpoint(
    String modelId, {
    required bool stream,
    String? customBaseUrl,
  }) {
    final root =
        (customBaseUrl?.trim().isNotEmpty == true
                ? customBaseUrl!.trim()
                : (baseUrl ?? provider.defaultBaseUrl))
            .replaceAll(RegExp(r'/+$'), '');
    final action = stream ? 'streamGenerateContent?alt=sse' : 'generateContent';
    return '$root/models/${Uri.encodeComponent(modelId)}:$action';
  }

  Options _requestOptions(String apiKey, {Duration? receiveTimeout}) {
    return Options(
      headers: {'x-goog-api-key': apiKey, 'content-type': 'application/json'},
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: receiveTimeout ?? const Duration(seconds: 45),
    );
  }

  Map<String, dynamic> _buildBody(
    AiCompletionRequest request, {
    bool isPing = false,
  }) {
    final contents = [
      for (final message in request.messages)
        {
          'role': message.role == AiMessageRole.assistant ? 'model' : 'user',
          'parts': [
            {'text': message.content},
          ],
        },
    ];

    final generationConfig = <String, dynamic>{
      if (!isPing) 'temperature': request.temperature,
      'maxOutputTokens': request.maxOutputTokens,
      if (!isPing && request.expectJson) 'responseMimeType': 'application/json',
    };

    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': generationConfig,
    };

    final systemBuffer = StringBuffer();
    final sys = request.systemPrompt?.trim();
    if (sys != null && sys.isNotEmpty) {
      systemBuffer.write(sys);
    }
    if (!isPing &&
        request.expectJson &&
        request.jsonSchemaHint?.trim().isNotEmpty == true) {
      if (systemBuffer.isNotEmpty) systemBuffer.writeln();
      systemBuffer.write('JSON schema hint: ${request.jsonSchemaHint!.trim()}');
    }

    if (systemBuffer.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [
          {'text': systemBuffer.toString()},
        ],
      };
    }

    return body;
  }

  @override
  Future<AiAdapterRawResult> complete({
    required AiProviderKey key,
    required String apiKey,
    required AiCompletionRequest request,
    String? modelIdOverride,
    CancelToken? cancelToken,
  }) async {
    final activeModel = modelIdOverride ?? key.modelId;
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint(activeModel, stream: false, customBaseUrl: key.customBaseUrl),
        data: _buildBody(request),
        options: _requestOptions(apiKey),
        cancelToken: cancelToken ?? request.cancelToken,
      );

      final data = response.data;
      if (data == null) {
        throw const AiAdapterException(
          category: AiErrorCategory.parse,
          safeErrorCode: 'EMPTY_RESPONSE',
          safeMessage: 'Received an empty response. Try again.',
        );
      }

      final text = _extractText(data);
      final usage = data['usageMetadata'] as Map<String, dynamic>?;
      final candidates = data['candidates'] as List<dynamic>?;
      final firstCandidate = candidates != null && candidates.isNotEmpty
          ? candidates.first as Map<String, dynamic>?
          : null;

      return AiAdapterRawResult(
        text: text,
        inputTokens: (usage?['promptTokenCount'] as num?)?.toInt(),
        outputTokens: (usage?['candidatesTokenCount'] as num?)?.toInt(),
        finishReason: firstCandidate?['finishReason'] as String?,
        responseHeaders: AiHttpErrorMapper.normalizeHeaders(response.headers),
      );
    } on DioException catch (error) {
      throw AiHttpErrorMapper.fromDioException(error, apiKey: apiKey);
    } on AiAdapterException {
      rethrow;
    } catch (_) {
      throw const AiAdapterException(
        category: AiErrorCategory.parse,
        safeErrorCode: 'PARSE',
        safeMessage: 'Could not read the response format. Try again.',
      );
    }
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
    final activeModel = modelIdOverride ?? key.modelId;
    try {
      final options = _requestOptions(apiKey)
          .copyWith(responseType: ResponseType.stream);
      final response = await _dio.post<ResponseBody>(
        _endpoint(activeModel, stream: true, customBaseUrl: key.customBaseUrl),
        data: _buildBody(request),
        options: options,
        cancelToken: cancelToken ?? request.cancelToken,
      );

      onResponseHeaders?.call(
        AiHttpErrorMapper.normalizeHeaders(response.headers),
      );

      final body = response.data;
      if (body == null) {
        throw const AiAdapterException(
          category: AiErrorCategory.parse,
          safeErrorCode: 'EMPTY_STREAM',
          safeMessage: 'Received an empty stream. Try again.',
        );
      }

      await for (final json in decodeSseJsonStream(body.stream)) {
        final text = _extractText(json, allowEmpty: true);
        if (text.isNotEmpty) {
          yield text;
        }
      }
    } on DioException catch (error) {
      throw AiHttpErrorMapper.fromDioException(error, apiKey: apiKey);
    } on AiAdapterException {
      rethrow;
    } catch (_) {
      throw const AiAdapterException(
        category: AiErrorCategory.parse,
        safeErrorCode: 'PARSE',
        safeMessage: 'Could not read the live response stream.',
      );
    }
  }

  @override
  Future<AiHealthCheckResult> ping({
    required AiProviderKey key,
    required String apiKey,
    String? modelIdOverride,
    CancelToken? cancelToken,
  }) async {
    final activeModel = modelIdOverride ?? key.modelId;
    final stopwatch = Stopwatch()..start();
    final checkedAt = DateTime.now();
    try {
      await _dio.post<Map<String, dynamic>>(
        _endpoint(activeModel, stream: false, customBaseUrl: key.customBaseUrl),
        data: _buildBody(
          const AiCompletionRequest(
            messages: [AiMessage(role: AiMessageRole.user, content: 'ok')],
            temperature: 0,
            maxOutputTokens: 4,
          ),
          isPing: true,
        ),
        options: _requestOptions(
          apiKey,
          receiveTimeout: const Duration(seconds: 12),
        ),
        cancelToken: cancelToken,
      );
      stopwatch.stop();
      return AiHealthCheckResult(
        success: true,
        latencyMs: stopwatch.elapsedMilliseconds,
        provider: provider,
        modelId: activeModel,
        checkedAt: checkedAt,
        message: 'Connected to ${provider.displayName}.',
      );
    } on DioException catch (error) {
      stopwatch.stop();
      final mapped = AiHttpErrorMapper.fromDioException(error, apiKey: apiKey);
      return AiHealthCheckResult(
        success: false,
        latencyMs: stopwatch.elapsedMilliseconds,
        provider: provider,
        modelId: activeModel,
        checkedAt: checkedAt,
        errorCode: mapped.safeErrorCode,
        cooldownReason: mapped.cooldownReason,
        message: SecretRedactor.redact(mapped.message, secrets: [apiKey]),
      );
    } catch (_) {
      stopwatch.stop();
      return AiHealthCheckResult(
        success: false,
        latencyMs: stopwatch.elapsedMilliseconds,
        provider: provider,
        modelId: activeModel,
        checkedAt: checkedAt,
        errorCode: 'UNKNOWN',
        message: 'Could not verify this key right now.',
      );
    }
  }

  static String _extractText(
    Map<String, dynamic> data, {
    bool allowEmpty = false,
  }) {
    final candidates = data['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final first = candidates.first;
      if (first is Map<String, dynamic>) {
        final content = first['content'];
        if (content is Map<String, dynamic>) {
          final parts = content['parts'];
          if (parts is List) {
            final buffer = StringBuffer();
            for (final part in parts) {
              if (part is Map<String, dynamic> && part['text'] is String) {
                buffer.write(part['text'] as String);
              }
            }
            final text = buffer.toString();
            if (text.isNotEmpty || allowEmpty) return text;
          }
        }
      }
    }

    if (allowEmpty) return '';
    throw const AiAdapterException(
      category: AiErrorCategory.parse,
      safeErrorCode: 'NO_CONTENT',
      safeMessage: 'No text was returned. Try again.',
    );
  }
}
