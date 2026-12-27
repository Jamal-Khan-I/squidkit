import 'dart:io';

import 'package:dio/dio.dart';

import '../domain/ai_models.dart';
import 'secret_redactor.dart';

/// Maps [DioException] and provider error bodies into sanitized,
/// creator-friendly [AiAdapterException] instances without retaining raw keys
/// or request Authorization headers.
abstract final class AiHttpErrorMapper {
  static const Duration minRetryAfter = Duration(seconds: 1);
  static const Duration maxRetryAfter = Duration(hours: 6);

  static Map<String, String> normalizeHeaders(Headers? headers) {
    if (headers == null) return const {};
    final map = <String, String>{};
    headers.forEach((name, values) {
      if (values.isNotEmpty) {
        map[name.toLowerCase()] = values.first;
      }
    });
    return map;
  }

  static AiAdapterException fromDioException(
    DioException error, {
    required String apiKey,
    DateTime? now,
  }) {
    final secrets = apiKey.trim().isEmpty ? const <String>[] : [apiKey];
    final currentTime = now ?? DateTime.now();

    switch (error.type) {
      case DioExceptionType.cancel:
        return const AiAdapterException(
          category: AiErrorCategory.cancelled,
          safeErrorCode: 'CANCELLED',
          safeMessage: 'Request stopped.',
        );
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const AiAdapterException(
          category: AiErrorCategory.timeout,
          safeErrorCode: 'TIMEOUT',
          safeMessage: 'That provider took too long. Switching to backup.',
        );
      case DioExceptionType.connectionError:
        return const AiAdapterException(
          category: AiErrorCategory.network,
          safeErrorCode: 'NETWORK',
          safeMessage: 'Could not reach the provider. Check your connection.',
        );
      case DioExceptionType.badCertificate:
        return const AiAdapterException(
          category: AiErrorCategory.network,
          safeErrorCode: 'TLS',
          safeMessage: 'Secure connection failed.',
        );
      case DioExceptionType.badResponse:
        final response = error.response;
        final status = response?.statusCode;
        final headers = normalizeHeaders(response?.headers);
        final retryAfter = parseRetryAfter(
          headers['retry-after'],
          now: currentTime,
        );
        final rawLower = _extractRawLowerBody(response?.data);
        final detail = _extractSafeProviderMessage(response?.data, secrets);
        return fromHttpStatus(
          statusCode: status,
          retryAfter: retryAfter,
          safeDetail: detail,
          rawBodyLower: rawLower,
          responseHeaders: headers,
        );
      case DioExceptionType.unknown:
        final sanitized = SecretRedactor.redact(
          error.message ?? '',
          secrets: secrets,
        );
        return AiAdapterException(
          category: AiErrorCategory.network,
          safeErrorCode: 'NETWORK',
          safeMessage: sanitized.isEmpty
              ? 'Connection ended before a response arrived.'
              : sanitized,
        );
    }
  }

  static AiAdapterException fromHttpStatus({
    required int? statusCode,
    Duration? retryAfter,
    String? safeDetail,
    String rawBodyLower = '',
    Map<String, String> responseHeaders = const {},
  }) {
    final code = statusCode?.toString() ?? 'UNKNOWN';

    final looksBillingOrNoCredits =
        statusCode == 402 ||
        rawBodyLower.contains('insufficient_quota') ||
        rawBodyLower.contains('billing') ||
        rawBodyLower.contains('credit balance') ||
        rawBodyLower.contains('out of credits') ||
        rawBodyLower.contains('exceeded your current quota');

    final looksQuotaZeroModel =
        (statusCode == 403 || statusCode == 429) &&
        (rawBodyLower.contains('limit: 0') ||
            rawBodyLower.contains('limit=0') ||
            rawBodyLower.contains('free_tier') && rawBodyLower.contains('0') ||
            rawBodyLower.contains('not available on the free tier') ||
            rawBodyLower.contains('requires billing'));

    final looksDailyQuota =
        statusCode == 429 &&
        (rawBodyLower.contains('per day') ||
            rawBodyLower.contains('per_day') ||
            rawBodyLower.contains('daily') ||
            rawBodyLower.contains('rpd') ||
            rawBodyLower.contains('requests per day') ||
            rawBodyLower.contains('generaterequestsperday') ||
            rawBodyLower.contains('resource_exhausted') &&
                rawBodyLower.contains('day'));

    final looksInvalidKey =
        statusCode == 401 ||
        (statusCode == 403 &&
            (rawBodyLower.contains('api_key_invalid') ||
                rawBodyLower.contains('invalid api key') ||
                rawBodyLower.contains('incorrect api key') ||
                rawBodyLower.contains('authentication') ||
                rawBodyLower.contains('unauthorized') ||
                rawBodyLower.isEmpty));

    if (looksQuotaZeroModel && !looksInvalidKey) {
      return AiAdapterException(
        category: AiErrorCategory.modelNotFound,
        safeErrorCode: 'MODEL_LOCKED',
        statusCode: statusCode,
        isModelScoped: true,
        responseHeaders: responseHeaders,
        safeMessage: 'That model is not included on this key. Trying another.',
      );
    }

    if (looksInvalidKey && !looksBillingOrNoCredits) {
      return AiAdapterException(
        category: AiErrorCategory.authError,
        safeErrorCode: code,
        statusCode: statusCode,
        responseHeaders: responseHeaders,
        safeMessage:
            'This key needs a quick check. Paste a valid key to continue.',
      );
    }

    if (looksBillingOrNoCredits) {
      return AiAdapterException(
        category: AiErrorCategory.quotaExhausted,
        safeErrorCode: statusCode == 402 ? '402' : 'NO_CREDITS',
        statusCode: statusCode,
        retryAfter: retryAfter,
        responseHeaders: responseHeaders,
        safeMessage: 'No credits left on this key. Switching to a backup key.',
      );
    }

    if (looksDailyQuota) {
      return AiAdapterException(
        category: AiErrorCategory.dailyQuota,
        safeErrorCode: 'DAILY_LIMIT',
        statusCode: 429,
        retryAfter: retryAfter,
        responseHeaders: responseHeaders,
        safeMessage:
            'Daily limit reached on this key. Switching to a backup key.',
      );
    }

    if (statusCode == 429) {
      return AiAdapterException(
        category: AiErrorCategory.rateLimit,
        safeErrorCode: '429',
        statusCode: 429,
        retryAfter: retryAfter,
        responseHeaders: responseHeaders,
        safeMessage: 'This key hit a short limit. Switching to a backup key.',
      );
    }

    if (statusCode == 404) {
      return AiAdapterException(
        category: AiErrorCategory.modelNotFound,
        safeErrorCode: '404',
        statusCode: 404,
        isModelScoped: true,
        responseHeaders: responseHeaders,
        safeMessage: 'That model is unavailable right now. Trying another.',
      );
    }

    if (statusCode == 403) {
      return AiAdapterException(
        category: AiErrorCategory.authError,
        safeErrorCode: '403',
        statusCode: 403,
        responseHeaders: responseHeaders,
        safeMessage: 'This key does not have permission for that request.',
      );
    }

    if (statusCode != null && statusCode >= 500 && statusCode <= 599) {
      return AiAdapterException(
        category: AiErrorCategory.serverError,
        safeErrorCode: code,
        statusCode: statusCode,
        retryAfter: retryAfter,
        responseHeaders: responseHeaders,
        safeMessage: 'That provider is temporarily busy. Trying a backup key.',
      );
    }

    if (statusCode != null && statusCode >= 400 && statusCode < 500) {
      return AiAdapterException(
        category: AiErrorCategory.badRequest,
        safeErrorCode: code,
        statusCode: statusCode,
        responseHeaders: responseHeaders,
        safeMessage: safeDetail?.isNotEmpty == true
            ? safeDetail!
            : 'That request could not be completed. Try again.',
      );
    }

    return AiAdapterException(
      category: AiErrorCategory.unknown,
      safeErrorCode: code,
      statusCode: statusCode,
      responseHeaders: responseHeaders,
      safeMessage: safeDetail?.isNotEmpty == true
          ? safeDetail!
          : 'Something unexpected happened. Try again.',
    );
  }

  /// Parses RFC 9110 `Retry-After` headers (delta-seconds or HTTP-date).
  static Duration? parseRetryAfter(String? headerValue, {DateTime? now}) {
    if (headerValue == null) return null;
    final trimmed = headerValue.trim();
    if (trimmed.isEmpty) return null;

    final seconds = int.tryParse(trimmed);
    if (seconds != null) {
      if (seconds <= 0) return minRetryAfter;
      final duration = Duration(seconds: seconds);
      return duration > maxRetryAfter ? maxRetryAfter : duration;
    }

    try {
      final targetDate = HttpDate.parse(trimmed);
      final current = now ?? DateTime.now();
      final diff = targetDate.difference(current);
      if (diff <= Duration.zero) return minRetryAfter;
      return diff > maxRetryAfter ? maxRetryAfter : diff;
    } on HttpException {
      return null;
    } on FormatException {
      return null;
    }
  }

  static String _extractRawLowerBody(Object? data) {
    if (data == null) return '';
    return data.toString().toLowerCase();
  }

  static String? _extractSafeProviderMessage(
    Object? data,
    Iterable<String> secrets,
  ) {
    String? raw;
    if (data is Map<Object?, Object?>) {
      final errorObj = data['error'];
      if (errorObj is Map<Object?, Object?>) {
        final message = errorObj['message'];
        if (message is String) raw = message;
      } else if (errorObj is String) {
        raw = errorObj;
      } else if (data['message'] is String) {
        raw = data['message'] as String;
      }
    } else if (data is String) {
      raw = data;
    }

    if (raw == null || raw.trim().isEmpty) return null;
    return SecretRedactor.redact(raw, secrets: secrets, maxLength: 140);
  }
}
