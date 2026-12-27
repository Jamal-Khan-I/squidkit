import 'dart:async';

import 'package:dio/dio.dart';

import '../../domain/ai_models.dart';
import '../ai_http_error_mapper.dart';
import '../secret_redactor.dart';
import 'ai_provider_adapter.dart';

/// Shared adapter for OpenAI-compatible Chat Completions providers:
/// OpenAI, Groq, OpenRouter, and custom/local OpenAI-compatible endpoints.
class OpenAiCompatibleAdapter implements AiProviderAdapter {
  OpenAiCompatibleAdapter({
    required this.provider,
    required this._dio,
    this.baseUrl,
  }) : assert(
         provider == AiProvider.openai ||
             provider == AiProvider.groq ||
             provider == AiProvider.openrouter,
         'OpenAiCompatibleAdapter only supports OpenAI, Groq, or OpenRouter.',
       );

  @override
  final AiProvider provider;
  final Dio _dio;
  final String? baseUrl;

  String _endpointFor(AiProviderKey key) {
    final custom = key.customBaseUrl?.trim();
    final root =
        (custom != null && custom.isNotEmpty
                ? custom
                : (baseUrl ?? provider.defaultBaseUrl))
            .replaceAll(RegExp(r'/+$'), '');
    return '$root/chat/completions';
  }

  Options _requestOptions(
    String apiKey, {
    required AiProviderKey key,
    Duration? receiveTimeout,
  }) {
    final trimmed = apiKey.trim();
    final headers = <String, String>{
      if (trimmed.isNotEmpty) 'Authorization': 'Bearer $trimmed',
      'content-type': 'application/json',
      if (!key.hasCustomEndpoint && provider == AiProvider.openrouter)
        'X-Title': 'Squidkit',
    };
    return Options(
      headers: headers,
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: receiveTimeout ?? const Duration(seconds: 45),
    );
  }

  Map<String, dynamic> _buildBody({
    required AiProviderKey key,
    required String modelId,
    required AiCompletionRequest request,
    required bool stream,
    required bool includeJsonFormat,
    bool isPing = false,
  }) {
    final messages = <Map<String, String>>[];
    final systemBuffer = StringBuffer();
    final sys = request.systemPrompt?.trim();
    if (sys != null && sys.isNotEmpty) {
      systemBuffer.write(sys);
    }
    if (!isPing && request.expectJson) {
      if (systemBuffer.isNotEmpty) systemBuffer.writeln();
      systemBuffer.write('Respond with valid JSON only.');
      if (request.jsonSchemaHint?.trim().isNotEmpty == true) {
        systemBuffer.write(
          ' JSON schema hint: ${request.jsonSchemaHint!.trim()}',
        );
      }
    }
    if (systemBuffer.isNotEmpty) {
      messages.add({'role': 'system', 'content': systemBuffer.toString()});
    }
    for (final message in request.messages) {
      messages.add({
        'role': message.role == AiMessageRole.assistant ? 'assistant' : 'user',
        'content': message.content,
      });
    }

    final body = <String, dynamic>{
      'model': modelId,
      'messages': messages,
      if (stream) 'stream': true,
      if (includeJsonFormat && !isPing && request.expectJson)
        'response_format': const {'type': 'json_object'},
    };

    if (!key.hasCustomEndpoint && provider == AiProvider.openai) {
      body['max_completion_tokens'] = request.maxOutputTokens;
      if (!isPing) {
        body['temperature'] = request.temperature;
      }
    } else {
      body['max_tokens'] = request.maxOutputTokens;
      body['temperature'] = isPing ? 0 : request.temperature;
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
    final endpoint = _endpointFor(key);
    final token = cancelToken ?? request.cancelToken;

    Future<Response<Map<String, dynamic>>> send({
      required bool includeJsonFormat,
    }) {
      return _dio.post<Map<String, dynamic>>(
        endpoint,
        data: _buildBody(
          key: key,
          modelId: activeModel,
          request: request,
          stream: false,
          includeJsonFormat: includeJsonFormat,
        ),
        options: _requestOptions(apiKey, key: key),
        cancelToken: token,
      );
    }

    try {
      Response<Map<String, dynamic>> response;
      try {
        response = await send(includeJsonFormat: request.expectJson);
      } on DioException catch (error) {
        final rawLower = error.response?.data?.toString().toLowerCase() ?? '';
        if (request.expectJson &&
            error.response?.statusCode == 400 &&
            rawLower.contains('response_format')) {
          response = await send(includeJsonFormat: false);
        } else {
          rethrow;
        }
      }

      final data = response.data;
      if (data == null) {
        throw const AiAdapterException(
          category: AiErrorCategory.parse,
          safeErrorCode: 'EMPTY_RESPONSE',
          safeMessage: 'Received an empty response. Try again.',
        );
      }

      final choices = data['choices'];
      String? text;
      String? finishReason;
      if (choices is List && choices.isNotEmpty) {
        final first = choices.first;
        if (first is Map<String, dynamic>) {
          finishReason = first['finish_reason'] as String?;
          final msg = first['message'];
          if (msg is Map<String, dynamic>) {
            text = _extractContent(msg['content']);
          }
        }
      }

      if (text == null || text.isEmpty) {
        throw const AiAdapterException(
          category: AiErrorCategory.parse,
          safeErrorCode: 'NO_CONTENT',
          safeMessage: 'No text was returned. Try again.',
        );
      }

      final usage = data['usage'] as Map<String, dynamic>?;
      return AiAdapterRawResult(
        text: text,
        inputTokens: (usage?['prompt_tokens'] as num?)?.toInt(),
        outputTokens: (usage?['completion_tokens'] as num?)?.toInt(),
        finishReason: finishReason,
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
      final options = _requestOptions(
        apiKey,
        key: key,
      ).copyWith(responseType: ResponseType.stream);
      final response = await _dio.post<ResponseBody>(
        _endpointFor(key),
        data: _buildBody(
          key: key,
          modelId: activeModel,
          request: request,
          stream: true,
          includeJsonFormat: request.expectJson,
        ),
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
        final choices = json['choices'];
        if (choices is List && choices.isNotEmpty) {
          final first = choices.first;
          if (first is Map<String, dynamic>) {
            final delta = first['delta'];
            if (delta is Map<String, dynamic>) {
              final chunk = _extractContent(delta['content']);
              if (chunk != null && chunk.isNotEmpty) {
                yield chunk;
              }
            }
          }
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
    final maxTokens = !key.hasCustomEndpoint && provider == AiProvider.openai
        ? 16
        : 4;
    try {
      await _dio.post<Map<String, dynamic>>(
        _endpointFor(key),
        data: _buildBody(
          key: key,
          modelId: activeModel,
          request: AiCompletionRequest(
            messages: const [
              AiMessage(role: AiMessageRole.user, content: 'ok'),
            ],
            temperature: 0,
            maxOutputTokens: maxTokens,
          ),
          stream: false,
          includeJsonFormat: false,
          isPing: true,
        ),
        options: _requestOptions(
          apiKey,
          key: key,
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
        message: key.hasCustomEndpoint
            ? 'Connected to custom endpoint.'
            : 'Connected to ${provider.displayName}.',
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
        message: SecretRedactor.redact(
          mapped.message,
          secrets: apiKey.trim().isEmpty ? const [] : [apiKey],
        ),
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

  static String? _extractContent(Object? raw) {
    if (raw is String) return raw;
    if (raw is List) {
      final buffer = StringBuffer();
      for (final part in raw) {
        if (part is Map<String, dynamic> && part['text'] is String) {
          buffer.write(part['text'] as String);
        }
      }
      return buffer.toString();
    }
    return null;
  }
}
