import 'dart:async';

import 'package:dio/dio.dart';

import '../../domain/ai_models.dart';
import '../ai_http_error_mapper.dart';
import '../secret_redactor.dart';
import 'ai_provider_adapter.dart';

/// Adapter for Anthropic Messages API (`api.anthropic.com/v1/messages`).
class AnthropicAdapter implements AiProviderAdapter {
  AnthropicAdapter({required this._dio, this.baseUrl});

  static const String apiVersion = '2023-06-01';

  final Dio _dio;
  final String? baseUrl;

  @override
  AiProvider get provider => AiProvider.anthropic;

  String _endpointFor(AiProviderKey key) {
    final custom = key.customBaseUrl?.trim();
    final root =
        (custom != null && custom.isNotEmpty
                ? custom
                : (baseUrl ?? provider.defaultBaseUrl))
            .replaceAll(RegExp(r'/+$'), '');
    return '$root/messages';
  }

  Options _requestOptions(String apiKey, {Duration? receiveTimeout}) {
    return Options(
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': apiVersion,
        'content-type': 'application/json',
      },
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: receiveTimeout ?? const Duration(seconds: 45),
    );
  }

  Map<String, dynamic> _buildBody({
    required String modelId,
    required AiCompletionRequest request,
    required bool stream,
    bool isPing = false,
  }) {
    final body = <String, dynamic>{
      'model': modelId,
      'max_tokens': request.maxOutputTokens,
      'messages': [
        for (final message in request.messages)
          {
            'role': message.role == AiMessageRole.assistant
                ? 'assistant'
                : 'user',
            'content': message.content,
          },
      ],
      if (!isPing) 'temperature': request.temperature,
      if (stream) 'stream': true,
    };

    final systemBuffer = StringBuffer();
    final sys = request.systemPrompt?.trim();
    if (sys != null && sys.isNotEmpty) {
      systemBuffer.write(sys);
    }
    if (!isPing && request.expectJson) {
      if (systemBuffer.isNotEmpty) systemBuffer.writeln();
      systemBuffer.write(
        'Respond with valid JSON only. No markdown fences or commentary.',
      );
      if (request.jsonSchemaHint?.trim().isNotEmpty == true) {
        systemBuffer.write(
          ' JSON schema hint: ${request.jsonSchemaHint!.trim()}',
        );
      }
    }

    if (systemBuffer.isNotEmpty) {
      body['system'] = systemBuffer.toString();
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
        _endpointFor(key),
        data: _buildBody(modelId: activeModel, request: request, stream: false),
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

      final contentBlocks = data['content'];
      final buffer = StringBuffer();
      if (contentBlocks is List) {
        for (final block in contentBlocks) {
          if (block is Map<String, dynamic> &&
              block['type'] == 'text' &&
              block['text'] is String) {
            buffer.write(block['text'] as String);
          }
        }
      }

      final text = buffer.toString();
      if (text.isEmpty) {
        throw const AiAdapterException(
          category: AiErrorCategory.parse,
          safeErrorCode: 'NO_CONTENT',
          safeMessage: 'No text was returned. Try again.',
        );
      }

      final usage = data['usage'] as Map<String, dynamic>?;
      return AiAdapterRawResult(
        text: text,
        inputTokens: (usage?['input_tokens'] as num?)?.toInt(),
        outputTokens: (usage?['output_tokens'] as num?)?.toInt(),
        finishReason: data['stop_reason'] as String?,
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
        _endpointFor(key),
        data: _buildBody(modelId: activeModel, request: request, stream: true),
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
        if (json['type'] == 'content_block_delta') {
          final delta = json['delta'];
          if (delta is Map<String, dynamic> &&
              delta['type'] == 'text_delta' &&
              delta['text'] is String) {
            final text = delta['text'] as String;
            if (text.isNotEmpty) yield text;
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
    try {
      await _dio.post<Map<String, dynamic>>(
        _endpointFor(key),
        data: _buildBody(
          modelId: activeModel,
          request: const AiCompletionRequest(
            messages: [AiMessage(role: AiMessageRole.user, content: 'ok')],
            temperature: 0,
            maxOutputTokens: 4,
          ),
          stream: false,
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
}
