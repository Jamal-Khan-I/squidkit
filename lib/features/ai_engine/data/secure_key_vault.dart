import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted local vault interface for raw AI provider API keys.
abstract class SecureKeyVault {
  Future<void> saveKey(String keyId, String apiKey);
  Future<String?> readKey(String keyId);
  Future<void> deleteKey(String keyId);
  Future<void> deleteKeys(Iterable<String> keyIds);
}

/// Platform-keystore-backed vault via [FlutterSecureStorage].
/// Never persists raw secrets in Drift, SharedPreferences, or logs.
class FlutterSecureKeyVault implements SecureKeyVault {
  FlutterSecureKeyVault([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  final FlutterSecureStorage _storage;

  static String storageEntryName(String keyId) => 'squidkit_ai_key_$keyId';

  @override
  Future<void> saveKey(String keyId, String apiKey) {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('API key cannot be empty.');
    }
    return _storage.write(key: storageEntryName(keyId), value: trimmed);
  }

  @override
  Future<String?> readKey(String keyId) {
    return _storage.read(key: storageEntryName(keyId));
  }

  @override
  Future<void> deleteKey(String keyId) {
    return _storage.delete(key: storageEntryName(keyId));
  }

  @override
  Future<void> deleteKeys(Iterable<String> keyIds) async {
    for (final id in keyIds) {
      await deleteKey(id);
    }
  }
}
