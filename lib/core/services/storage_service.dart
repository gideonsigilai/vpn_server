import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService extends GetxService {
  final GetStorage _storage = GetStorage();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  // Storage keys
  static const String keyUsername = 'username';
  static const String keyUserId = 'user_id';
  static const String keyAccessToken = 'access_token';
  static const String keyRefreshToken = 'refresh_token';
  static const String keyTokenExpiry = 'token_expiry';
  static const String keyIsAuthenticated = 'is_authenticated';
  static const String keyCurrentSessionId = 'current_session_id';

  Future<StorageService> init() async {
    await GetStorage.init();
    return this;
  }

  // Trivial data
  void write(String key, dynamic value) => _storage.write(key, value);
  dynamic read(String key) => _storage.read(key);
  void remove(String key) => _storage.remove(key);

  // Sensitive data
  Future<void> writeSecure(String key, String value) async {
    await _secureStorage.write(key: key, value: value);
  }

  Future<String?> readSecure(String key) async {
    return await _secureStorage.read(key: key);
  }

  Future<void> deleteSecure(String key) async {
    await _secureStorage.delete(key: key);
  }

  // Authentication helpers
  bool get isAuthenticated => read(keyIsAuthenticated) ?? false;

  Future<void> saveAuthData({
    required String username,
    required int userId,
    required String accessToken,
    required String refreshToken,
    int? expiresIn,
  }) async {
    write(keyUsername, username);
    write(keyUserId, userId);
    write(keyIsAuthenticated, true);
    if (expiresIn != null) {
      write(
        keyTokenExpiry,
        DateTime.now().add(Duration(seconds: expiresIn)).millisecondsSinceEpoch,
      );
    } else {
      write(
        keyTokenExpiry,
        DateTime.now().add(const Duration(minutes: 15)).millisecondsSinceEpoch,
      );
    }
    await writeSecure(keyAccessToken, accessToken);
    await writeSecure(keyRefreshToken, refreshToken);
  }

  Future<void> saveAuthTokens({
    required String accessToken,
    required String refreshToken,
    required int expiresIn,
  }) async {
    write(
      keyTokenExpiry,
      DateTime.now().add(Duration(seconds: expiresIn)).millisecondsSinceEpoch,
    );
    await writeSecure(keyAccessToken, accessToken);
    await writeSecure(keyRefreshToken, refreshToken);
  }

  bool isTokenExpired() {
    final expiry = read(keyTokenExpiry);
    if (expiry == null) return true;
    return DateTime.now().millisecondsSinceEpoch >= expiry;
  }

  bool isTokenExpiringSoon() {
    final expiry = read(keyTokenExpiry);
    if (expiry == null) return true;
    // Check if token expires in less than 3 minutes
    return DateTime.now()
            .add(const Duration(minutes: 3))
            .millisecondsSinceEpoch >=
        expiry;
  }

  Future<String?> getAccessToken() async {
    return await readSecure(keyAccessToken);
  }

  Future<String?> getRefreshToken() async {
    return await readSecure(keyRefreshToken);
  }

  Future<void> updateTokens(String accessToken, String refreshToken) async {
    await writeSecure(keyAccessToken, accessToken);
    await writeSecure(keyRefreshToken, refreshToken);
  }

  void saveCurrentSessionId(String sessionId) {
    write(keyCurrentSessionId, sessionId);
  }

  String? getCurrentSessionId() {
    return read(keyCurrentSessionId);
  }

  Future<void> clearAuthData() async {
    remove(keyUsername);
    remove(keyUserId);
    remove(keyTokenExpiry);
    remove(keyIsAuthenticated);
    remove(keyCurrentSessionId);
    await deleteSecure(keyAccessToken);
    await deleteSecure(keyRefreshToken);
  }
}
