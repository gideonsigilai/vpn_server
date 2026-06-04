import 'package:dio/dio.dart';
import 'package:get/get.dart' as getx;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'storage_service_v2.dart';

class ApiServiceV2 {
  late final Dio _dio;
  final StorageServiceV2 _storage = getx.Get.find<StorageServiceV2>();

  ApiServiceV2() {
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
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    // Add interceptor for token refresh
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Add access token to requests
          final token = await _storage.getAccessToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          // Handle 401 errors by refreshing token
          if (error.response?.statusCode == 401) {
            try {
              await refreshToken();
              // Retry the request
              final opts = error.requestOptions;
              final token = await _storage.getAccessToken();
              opts.headers['Authorization'] = 'Bearer $token';
              final response = await _dio.fetch(opts);
              handler.resolve(response);
              return;
            } catch (e) {
              // Refresh failed, pass through the error
              handler.next(error);
              return;
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  Future<Map<String, dynamic>> register(
    String username,
    String password,
  ) async {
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

  Future<Map<String, dynamic>> refreshToken() async {
    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken == null) {
        throw 'No refresh token available';
      }

      final response = await _dio.post(
        '/api/refresh_token',
        data: {'refresh_token': refreshToken},
      );

      final data = response.data as Map<String, dynamic>;

      // Update stored tokens
      await _storage.updateAccessToken(data['token'], data['expires_in']);
      await _storage.writeSecure(
        StorageServiceV2.keyRefreshToken,
        data['refresh_token'],
      );

      return data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> connect({
    String? deviceName,
    String? deviceID,
  }) async {
    try {
      // Check if token needs refresh
      if (_storage.isTokenExpiringSoon()) {
        await refreshToken();
      }

      final response = await _dio.post(
        '/api/connect',
        data: {'device_name': ?deviceName, 'device_id': ?deviceID},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> getSessions() async {
    try {
      // Check if token needs refresh
      if (_storage.isTokenExpiringSoon()) {
        await refreshToken();
      }

      final response = await _dio.get('/api/sessions');
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> disconnect(String sessionID) async {
    try {
      await _dio.post('/api/disconnect', data: {'session_id': sessionID});
    } on DioException catch (e) {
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
