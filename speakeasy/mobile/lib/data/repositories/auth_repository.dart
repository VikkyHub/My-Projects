import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/api_client.dart';
import 'progress_repository.dart';

class AuthUser {
  const AuthUser({required this.id, required this.name, required this.email});
  final String id;
  final String name;
  final String email;
}

/// Optional account: the app is fully usable as a guest; signing in adds
/// cloud backup of progress, AI features and push reminders.
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  Future<AuthUser> _auth(String path, Map<String, dynamic> body) async {
    final res = await _api.dio.post<Map<String, dynamic>>(path, data: body);
    final data = res.data!;
    await _api.saveToken(data['token'] as String);
    final u = data['user'] as Map<String, dynamic>;
    return AuthUser(id: u['id'] as String, name: u['name'] as String, email: u['email'] as String);
  }

  Future<AuthUser> register(String name, String email, String password) =>
      _auth('/api/auth/register', {'name': name, 'email': email, 'password': password});

  Future<AuthUser> login(String email, String password) =>
      _auth('/api/auth/login', {'email': email, 'password': password});

  Future<AuthUser?> me() async {
    try {
      if (!await _api.hasToken()) return null;
      final res = await _api.dio.get<Map<String, dynamic>>('/api/auth/me');
      final u = res.data!;
      return AuthUser(id: u['id'] as String, name: u['name'] as String, email: u['email'] as String);
    } catch (_) {
      return null;
    }
  }

  Future<void> logout() => _api.clearToken();

  /// Uploads local progress and returns the merged server copy.
  Future<UserProgress> syncProgress(UserProgress local) async {
    final res = await _api.dio.post<Map<String, dynamic>>('/api/progress/sync', data: local.toJson());
    return UserProgress.fromJson(res.data!);
  }

  Future<void> registerDevice(String fcmToken) =>
      _api.dio.post('/api/notifications/devices', data: {'token': fcmToken, 'platform': 'android'});
}

final authRepositoryProvider = Provider((ref) => AuthRepository(ref.watch(apiClientProvider)));

class AuthNotifier extends AsyncNotifier<AuthUser?> {
  @override
  Future<AuthUser?> build() => ref.read(authRepositoryProvider).me();

  Future<void> login(String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(authRepositoryProvider).login(email, password));
    await _sync();
  }

  Future<void> register(String name, String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(authRepositoryProvider).register(name, email, password));
    await _sync();
  }

  Future<void> _sync() async {
    if (state.value == null) return;
    try {
      final merged = await ref.read(authRepositoryProvider).syncProgress(ref.read(progressProvider));
      ref.read(progressProvider.notifier).mergeRemote(merged);
    } catch (_) {/* offline: try again next launch */}
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthUser?>(AuthNotifier.new);
