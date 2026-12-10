import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/app_config.dart';

/// Thin HTTP client for the ASP.NET Core API with JWT handling.
class ApiClient {
  ApiClient({Dio? dio, FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(),
        dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConfig.apiBaseUrl,
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 45),
              contentType: 'application/json',
            )) {
    this.dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await _storage.read(key: _tokenKey);
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));
  }

  static const _tokenKey = 'jwt';
  final Dio dio;
  final FlutterSecureStorage _storage;

  Future<void> saveToken(String token) => _storage.write(key: _tokenKey, value: token);
  Future<void> clearToken() => _storage.delete(key: _tokenKey);
  Future<bool> hasToken() async => (await _storage.read(key: _tokenKey)) != null;
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

/// Converts Dio errors into short user-facing messages.
String friendlyError(Object e) {
  if (e is DioException) {
    if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
      return 'ఇంటర్నెట్ కనెక్షన్ లేదు. (No connection)';
    }
    final data = e.response?.data;
    if (data is Map && data['title'] is String) return data['title'] as String;
    if (data is Map && data['error'] is String) return data['error'] as String;
  }
  return 'ఏదో పొరపాటు జరిగింది. మళ్ళీ ప్రయత్నించండి.';
}
