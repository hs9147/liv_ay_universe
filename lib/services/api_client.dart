import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// 백엔드 API 클라이언트 — 모든 데이터 접근은 backend(app-api/studio-api) 경유.
/// Supabase 직접 접근 금지 (결정 15-4 — 필요성은 G6 모니터링).
/// frontend와 공유 패키지로 추출 예정(Auth·지갑·API 공통화) — 그 전까지 동일 패턴 유지.
class ApiClient {
  ApiClient({required String baseUrl})
      : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
        )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          final token = await user.getIdToken();
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ));
  }

  final Dio _dio;

  Future<Map<String, dynamic>> getJson(String path,
      {Map<String, dynamic>? query}) async {
    final res = await _dio.get<Map<String, dynamic>>(path, queryParameters: query);
    return res.data ?? const {};
  }

  Future<List<dynamic>> getList(String path, {Map<String, dynamic>? query}) async {
    final res = await _dio.get<List<dynamic>>(path, queryParameters: query);
    return res.data ?? const [];
  }

  Future<Map<String, dynamic>> postJson(String path, Object body) async {
    final res = await _dio.post<Map<String, dynamic>>(path, data: body);
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> putJson(String path, Object body) async {
    final res = await _dio.put<Map<String, dynamic>>(path, data: body);
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> patchJson(String path, Object body) async {
    final res = await _dio.patch<Map<String, dynamic>>(path, data: body);
    return res.data ?? const {};
  }

  Future<void> delete(String path) => _dio.delete<void>(path);
}
