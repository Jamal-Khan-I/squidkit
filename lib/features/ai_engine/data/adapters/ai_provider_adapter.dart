import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/ai_models.dart';

/// Raw completion payload returned by a concrete provider adapter.
class AiAdapterRawResult {
  const AiAdapterRawResult({
    required this.text,
    this.inputTokens,
    this.outputTokens,
    this.finishReason,
    this.responseHeaders = const {},
  });

  final String text;
  final int? inputTokens;
  final int? outputTokens;
  final String? finishReason;
  final Map<String, String> responseHeaders;
}

/// Provider-specific HTTP adapter interface.
abstract class AiProviderAdapter {
  AiProvider get provider;

  Future<AiAdapterRawResult> complete({
    required AiProviderKey key,
    required String apiKey,
    required AiCompletionRequest request,
    String? modelIdOverride,
    CancelToken? cancelToken,
  });

  Stream<String> streamComplete({
    required AiProviderKey key,
    required String apiKey,
    required AiCompletionRequest request,
    String? modelIdOverride,
    void Function(Map<String, String> headers)? onResponseHeaders,
    CancelToken? cancelToken,
  });

  Future<AiHealthCheckResult> ping({
    required AiProviderKey key,
    required String apiKey,
    String? modelIdOverride,
    CancelToken? cancelToken,
  });
}

/// Decodes Server-Sent Events `data:` JSON payloads from a Dio byte stream.
Stream<Map<String, dynamic>> decodeSseJsonStream(
  Stream<Uint8List> byteStream,
) async* {
  final lineStream = byteStream
      .map<List<int>>((chunk) => chunk)
      .transform(utf8.decoder)
      .transform(const LineSplitter());

  await for (final rawLine in lineStream) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith(':')) continue;
    if (!line.startsWith('data:')) continue;

    final payload = line.substring(5).trim();
    if (payload.isEmpty || payload == '[DONE]') {
      if (payload == '[DONE]') return;
      continue;
    }

    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        yield decoded;
      }
    } on FormatException {
      // Ignore partial or non-JSON keepalive frames safely.
    }
  }
}
