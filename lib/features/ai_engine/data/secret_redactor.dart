/// Sanitizes API keys, bearer tokens, and provider secret patterns so raw
/// credentials never leak into logs, Drift metadata, UI alerts, or exceptions.
abstract final class SecretRedactor {
  static final List<RegExp> _tokenPatterns = [
    RegExp(r'Bearer\s+[A-Za-z0-9._\-+/=]{8,}', caseSensitive: false),
    RegExp(r'x-api-key["\s:=]+[A-Za-z0-9._\-]{8,}', caseSensitive: false),
    RegExp(r'x-goog-api-key["\s:=]+[A-Za-z0-9._\-]{8,}', caseSensitive: false),
    RegExp(r'([?&]key=)[A-Za-z0-9._\-]{6,}', caseSensitive: false),
    RegExp(r'sk-ant-[A-Za-z0-9_\-]{8,}'),
    RegExp(r'sk-or-[A-Za-z0-9_\-]{8,}'),
    RegExp(r'sk-[A-Za-z0-9_\-]{12,}'),
    RegExp(r'AIza[A-Za-z0-9_\-]{12,}'),
    RegExp(r'gsk_[A-Za-z0-9_\-]{12,}'),
  ];

  /// Extracts only the final 4 characters for safe masked display.
  static String maskSuffix(String rawKey) {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= 4) return trimmed;
    return trimmed.substring(trimmed.length - 4);
  }

  /// Replaces any known secret strings or recognizable API key patterns.
  static String redact(
    String input, {
    Iterable<String> secrets = const [],
    int maxLength = 220,
  }) {
    var sanitized = input;

    for (final raw in secrets) {
      final secret = raw.trim();
      if (secret.length >= 4 && sanitized.contains(secret)) {
        sanitized = sanitized.replaceAll(secret, '[REDACTED]');
      }
    }

    for (final pattern in _tokenPatterns) {
      sanitized = sanitized.replaceAllMapped(pattern, (match) {
        if (match.groupCount >= 1 && match.group(1) != null) {
          return '${match.group(1)}[REDACTED]';
        }
        return '[REDACTED]';
      });
    }

    sanitized = sanitized.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (sanitized.length > maxLength) {
      return '${sanitized.substring(0, maxLength).trimRight()}...';
    }
    return sanitized;
  }
}
