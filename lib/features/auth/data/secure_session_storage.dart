import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Windows keeps the Supabase session in OS-protected storage, not preferences.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage(String projectUrl)
    : _legacyKey =
          'sb-${Uri.parse(projectUrl).host.split('.').first}-auth-token';

  static const vault = FlutterSecureStorage();
  final String _legacyKey;
  String get _key => 'criph.secure.$_legacyKey';

  @override
  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final previous = preferences.getString(_legacyKey);
    if (previous != null) {
      if (await vault.read(key: _key) == null) {
        await vault.write(key: _key, value: previous);
      }
      await preferences.remove(_legacyKey);
    }
  }

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<String?> accessToken() => vault.read(key: _key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      vault.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => vault.delete(key: _key);
}
