import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 非公開リポジトリのリリースを読むための GitHub トークンの保存先。
/// 設定 JSON には入れず、OS の安全な保存領域だけに置く。
abstract class TokenStore {
  Future<String?> read();

  /// null か空文字なら削除する。
  Future<void> write(String? token);
}

class SecureTokenStore implements TokenStore {
  static const _key = 'stollmly.github_token';

  // 署名していない macOS ビルドでは data protection keychain が使えない
  static const _storage = FlutterSecureStorage(mOptions: MacOsOptions(usesDataProtectionKeychain: false));

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String? token) async {
    final value = token?.trim() ?? '';
    if (value.isEmpty) {
      await _storage.delete(key: _key);
    } else {
      await _storage.write(key: _key, value: value);
    }
  }
}

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token]);
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String? token) async => _token = (token?.trim().isEmpty ?? true) ? null : token!.trim();
}
