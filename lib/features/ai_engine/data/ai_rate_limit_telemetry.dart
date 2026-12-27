import 'dart:io';

/// In-memory snapshot of live provider rate-limit headers for one key.
class AiKeyRateLimitSnapshot {
  const AiKeyRateLimitSnapshot({
    this.remainingRequests,
    this.remainingTokens,
    this.resetRequestsAt,
    this.resetTokensAt,
    required this.updatedAt,
  });

  final int? remainingRequests;
  final int? remainingTokens;
  final DateTime? resetRequestsAt;
  final DateTime? resetTokensAt;
  final DateTime updatedAt;
}

/// Proactive rate-limit header tracker helping the router steer around tight
/// request/token buckets before a key hits a hard limit.
class AiRateLimitTelemetry {
  final Map<String, AiKeyRateLimitSnapshot> _snapshots = {};

  AiKeyRateLimitSnapshot? snapshotFor(String keyId) => _snapshots[keyId];

  void recordHeaders(
    String keyId,
    Map<String, String> headers, {
    required DateTime now,
  }) {
    if (headers.isEmpty) return;

    final remReq = _parseIntHeader(headers['x-ratelimit-remaining-requests']);
    final remTok = _parseIntHeader(headers['x-ratelimit-remaining-tokens']);
    final resetReqDur =
        parseResetDuration(headers['x-ratelimit-reset-requests'], now: now) ??
        parseResetDuration(headers['retry-after'], now: now);
    final resetTokDur =
        parseResetDuration(headers['x-ratelimit-reset-tokens'], now: now) ??
        parseResetDuration(headers['retry-after'], now: now);

    if (remReq == null &&
        remTok == null &&
        resetReqDur == null &&
        resetTokDur == null) {
      return;
    }

    final prev = _snapshots[keyId];
    _snapshots[keyId] = AiKeyRateLimitSnapshot(
      remainingRequests: remReq ?? prev?.remainingRequests,
      remainingTokens: remTok ?? prev?.remainingTokens,
      resetRequestsAt: resetReqDur != null
          ? now.add(resetReqDur)
          : prev?.resetRequestsAt,
      resetTokensAt: resetTokDur != null
          ? now.add(resetTokDur)
          : prev?.resetTokensAt,
      updatedAt: now,
    );
  }

  /// Returns true when the key has <= 1 request remaining or fewer tokens than
  /// [estimatedTokens] before its reset timestamp.
  bool isNearExhaustion(
    String keyId, {
    required int estimatedTokens,
    required DateTime now,
  }) {
    final snap = _snapshots[keyId];
    if (snap == null) return false;

    final reqWindowActive =
        snap.resetRequestsAt == null || snap.resetRequestsAt!.isAfter(now);
    if (reqWindowActive &&
        snap.remainingRequests != null &&
        snap.remainingRequests! <= 1) {
      return true;
    }

    final tokWindowActive =
        snap.resetTokensAt == null || snap.resetTokensAt!.isAfter(now);
    if (tokWindowActive &&
        snap.remainingTokens != null &&
        snap.remainingTokens! < estimatedTokens) {
      return true;
    }

    return false;
  }

  void clear(String keyId) => _snapshots.remove(keyId);

  void clearAll() => _snapshots.clear();

  static int? _parseIntHeader(String? raw) {
    if (raw == null) return null;
    return int.tryParse(raw.trim());
  }

  /// Parses durations like `"2m59.56s"`, `"12s"`, `"500ms"`, `"1h5m"`,
  /// integer seconds, or HTTP dates into a bounded [Duration].
  static Duration? parseResetDuration(String? raw, {DateTime? now}) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final plainSeconds = num.tryParse(trimmed);
    if (plainSeconds != null) {
      final ms = (plainSeconds * 1000).round();
      if (ms <= 0) return const Duration(seconds: 1);
      return Duration(milliseconds: ms.clamp(1000, 3600000));
    }

    final compound = RegExp(
      r'^(?:(\d+)h)?(?:(\d+)m)?(?:(\d+(?:\.\d+)?)s)?(?:(\d+)ms)?$',
    ).firstMatch(trimmed.toLowerCase());
    if (compound != null && compound.group(0)!.isNotEmpty) {
      final hours = int.tryParse(compound.group(1) ?? '') ?? 0;
      final mins = int.tryParse(compound.group(2) ?? '') ?? 0;
      final secs = double.tryParse(compound.group(3) ?? '') ?? 0;
      final ms = int.tryParse(compound.group(4) ?? '') ?? 0;
      final totalMs =
          hours * 3600000 + mins * 60000 + (secs * 1000).round() + ms;
      if (totalMs > 0) {
        return Duration(milliseconds: totalMs.clamp(1000, 3600000));
      }
    }

    try {
      final target = HttpDate.parse(trimmed);
      final diff = target.difference(now ?? DateTime.now());
      if (diff <= Duration.zero) return const Duration(seconds: 1);
      return diff > const Duration(hours: 1) ? const Duration(hours: 1) : diff;
    } on HttpException {
      return null;
    } on FormatException {
      return null;
    }
  }
}
