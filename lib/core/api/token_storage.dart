import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config.dart';

/// Shared device token storage. The app ships with one token for all staff
/// devices; it is stored securely and can be swapped from the settings sheet.
class TokenStorage {
  static const _key = 'zhb.device_token';
  final _storage = const FlutterSecureStorage();

  Future<String> read() async {
    final saved = await _storage.read(key: _key);
    return (saved == null || saved.isEmpty) ? AppConfig.seedDeviceToken : saved;
  }

  Future<void> write(String token) =>
      _storage.write(key: _key, value: token.trim());
}
