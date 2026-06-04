import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:get/get.dart' as getx;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../routes/app_routes.dart';
import 'storage_service.dart';
import '../../features/vpn/models/client_settings_model.dart';

class ApiService {
  late final Dio _dio;
  final StorageService _storage = getx.Get.find<StorageService>();
  bool _isRefreshing = false;

  ApiService() {
    final baseUrl =
        dotenv.env['API_BASE_URL'] ??
        const String.fromEnvironment(
          'API_BASE_URL',
          defaultValue: 'http://localhost:8080',
        );
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final path = options.path;
          // Skip token injection for public endpoints
          if (path.contains('/api/login') ||
              path.contains('/api/register') ||
              path.contains('/api/refresh_token') ||
              path.contains('/api/servers')) {
            return handler.next(options);
          }

          final token = await _storage.getAccessToken();
          if (token != null) {
            if (_storage.isTokenExpiringSoon() && !_isRefreshing) {
              _isRefreshing = true;
              try {
                final refreshResult = await refreshTokenFlow();
                final newToken = refreshResult['token']?.toString() ?? '';
                options.headers['Authorization'] = 'Bearer $newToken';
              } catch (e) {
                options.headers['Authorization'] = 'Bearer $token';
              } finally {
                _isRefreshing = false;
              }
            } else {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          if (error.response?.statusCode == 401) {
            final path = error.requestOptions.path;
            if (!path.contains('/api/login') &&
                !path.contains('/api/register') &&
                !path.contains('/api/refresh_token')) {
              try {
                final refreshResult = await refreshTokenFlow();
                final newToken = refreshResult['token']?.toString() ?? '';
                final opts = error.requestOptions;
                opts.headers['Authorization'] = 'Bearer $newToken';
                final response = await _dio.fetch(opts);
                return handler.resolve(response);
              } catch (e) {
                await _storage.clearAuthData();
                getx.Get.offAllNamed(AppRoutes.login);
                return handler.next(error);
              }
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  // ---- Auth ----

  Future<Map<String, dynamic>> register(String username, String password) async {
    try {
      final response = await _dio.post(
        '/api/register',
        data: {'username': username, 'password': password},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final response = await _dio.post(
        '/api/login',
        data: {'username': username, 'password': password},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> refreshTokenFlow() async {
    final rToken = await _storage.getRefreshToken();
    if (rToken == null || rToken.isEmpty) {
      throw Exception('No refresh token available');
    }
    try {
      final response = await _dio.post(
        '/api/refresh_token',
        data: {'refresh_token': rToken},
      );
      final data = response.data as Map<String, dynamic>;
      final newToken = data['token']?.toString() ?? '';
      final newRefreshToken = data['refresh_token']?.toString() ?? '';
      final expiresIn = int.tryParse(data['expires_in']?.toString() ?? '900') ?? 900;
      await _storage.saveAuthTokens(
        accessToken: newToken,
        refreshToken: newRefreshToken,
        expiresIn: expiresIn,
      );
      return data;
    } catch (e) {
      throw Exception('Refresh token API failed: $e');
    }
  }

  Future<Map<String, dynamic>> refreshToken(String refreshToken) async {
    try {
      final response = await _dio.post(
        '/api/refresh_token',
        data: {'refresh_token': refreshToken},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ---- VPN Session ----

  Future<Map<String, dynamic>> connect({String? deviceName, String? deviceId}) async {
    try {
      final response = await _dio.post(
        '/api/connect',
        data: {'device_name': deviceName, 'device_id': deviceId},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<List<dynamic>> getSessions() async {
    try {
      final response = await _dio.get('/api/sessions');
      final data = response.data as Map<String, dynamic>;
      return data['sessions'] as List<dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> disconnect({required String sessionId}) async {
    try {
      await _dio.post('/api/disconnect', data: {'session_id': sessionId});
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ---- Server List ----

  /// Fetches the server list (public endpoint — no auth required)
  Future<List<Map<String, dynamic>>> getServers() async {
    try {
      final response = await _dio.get('/api/servers');
      final data = response.data as Map<String, dynamic>;
      return (data['servers'] as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ---- Client Settings ----

  /// Fetches the current user's protection toggles from the server
  Future<ClientSettingsModel> getClientSettings() async {
    try {
      final response = await _dio.get('/api/client/settings');
      return ClientSettingsModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// Saves the user's protection toggles to the server
  Future<void> saveClientSettings(ClientSettingsModel settings) async {
    try {
      await _dio.post('/api/client/settings', data: settings.toJson());
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ---- Real Speed Test ----

  /// Downloads [sizeMb] MB from the server and returns actual throughput in Mbps
  Future<double> speedTestDownload({int sizeMb = 5}) async {
    final stopwatch = Stopwatch()..start();
    try {
      final response = await _dio.get<ResponseBody>(
        '/api/speedtest/download',
        queryParameters: {'size': sizeMb},
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
      final stream = response.data!.stream;
      int bytesReceived = 0;
      await for (final chunk in stream) {
        bytesReceived += chunk.length;
      }
      stopwatch.stop();
      final elapsedSec = stopwatch.elapsedMilliseconds / 1000.0;
      if (elapsedSec <= 0 || bytesReceived <= 0) return 0.0;
      return (bytesReceived * 8) / (elapsedSec * 1000000); // Mbps
    } on DioException catch (e) {
      stopwatch.stop();
      throw _handleError(e);
    }
  }

  /// Uploads [sizeMb] MB to the server and returns actual throughput in Mbps
  Future<double> speedTestUpload({int sizeMb = 2}) async {
    final totalBytes = sizeMb * 1024 * 1024;
    final payload = Uint8List(totalBytes);
    final stopwatch = Stopwatch()..start();
    try {
      await _dio.post(
        '/api/speedtest/upload',
        data: Stream.fromIterable([payload]),
        options: Options(
          headers: {
            'Content-Type': 'application/octet-stream',
            'Content-Length': totalBytes.toString(),
          },
          sendTimeout: const Duration(seconds: 60),
        ),
      );
      stopwatch.stop();
      final elapsedSec = stopwatch.elapsedMilliseconds / 1000.0;
      if (elapsedSec <= 0) return 0.0;
      return (totalBytes * 8) / (elapsedSec * 1000000); // Mbps
    } on DioException catch (e) {
      stopwatch.stop();
      throw _handleError(e);
    }
  }

  /// Measures round-trip latency in milliseconds by hitting GET /api/servers
  Future<double> pingServer() async {
    final stopwatch = Stopwatch()..start();
    try {
      await _dio.get(
        '/api/servers',
        options: Options(receiveTimeout: const Duration(seconds: 5)),
      );
      stopwatch.stop();
      return stopwatch.elapsedMilliseconds.toDouble();
    } on DioException catch (e) {
      stopwatch.stop();
      throw _handleError(e);
    }
  }

  String _handleError(DioException e) {
    if (e.response != null) {
      final data = e.response!.data;
      if (data is Map && data.containsKey('error')) {
        return data['error'].toString();
      }
      return 'Server error: ${e.response!.statusCode}';
    } else if (e.type == DioExceptionType.connectionTimeout) {
      return 'Connection timeout. Check server address.';
    } else if (e.type == DioExceptionType.receiveTimeout) {
      return 'Server not responding.';
    } else {
      return 'Network error: ${e.message}';
    }
  }
}
