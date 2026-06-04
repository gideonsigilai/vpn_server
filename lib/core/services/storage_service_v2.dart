import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageServiceV2 extends GetxService {
  final GetStorage _storage = GetStorage();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  // Storage keys
  static const String keyUsername = 'username';
  static const String keyUserID = 'user_id';
  static const String keyAccessToken = 'access_token';
  static const String keyRefreshToken = 'refresh_token';
  static const String keyTokenExpiry = 'token_expiry';
  static const String keyIsAuthenticated = 'is_authenticated';

  Future<StorageServiceV2> init() async {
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

  Future<void> saveAuthTokens({
    required String username,
    required int userID,
    required String accessToken,
    required String refreshToken,
    required int expiresIn,
  }) async {
    write(keyUsername, username);
    write(keyUserID, userID);
    write(keyIsAuthenticated, true);
    write(
      keyTokenExpiry,
      DateTime.now().add(Duration(seconds: expiresIn)).millisecondsSinceEpoch,
    );

    // Store tokens in secure storage
    await writeSecure(keyAccessToken, accessToken);
    await writeSecure(keyRefreshToken, refreshToken);
  }

  Future<String?> getAccessToken() async {
    return await readSecure(keyAccessToken);
  }

  Future<String?> getRefreshToken() async {
    return await readSecure(keyRefreshToken);
  }

  Future<void> updateAccessToken(String accessToken, int expiresIn) async {
    await writeSecure(keyAccessToken, accessToken);
    write(
      keyTokenExpiry,
      DateTime.now().add(Duration(seconds: expiresIn)).millisecondsSinceEpoch,
    );
  }

  bool isTokenExpired() {
    final expiry = read(keyTokenExpiry);
    if (expiry == null) return true;
    return DateTime.now().millisecondsSinceEpoch >= expiry;
  }

  bool isTokenExpiringSoon() {
    final expiry = read(keyTokenExpiry);
    if (expiry == null) return true;
    // Check if token expires in less than 5 minutes
    return DateTime.now()
            .add(const Duration(minutes: 5))
            .millisecondsSinceEpoch >=
        expiry;
  }

  Future<Map<String, dynamic>> getAuthData() async {
    return {
      'username': read(keyUsername),
      'user_id': read(keyUserID),
      'access_token': await readSecure(keyAccessToken),
      'refresh_token': await readSecure(keyRefreshToken),
    };
  }

  Future<void> clearAuthData() async {
    remove(keyUsername);
    remove(keyUserID);
    remove(keyTokenExpiry);
    remove(keyIsAuthenticated);
    await deleteSecure(keyAccessToken);
    await deleteSecure(keyRefreshToken);
  }

  String? get username => read(keyUsername);
  int? get userID => read(keyUserID);
}
