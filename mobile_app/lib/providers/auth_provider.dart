import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/api_client.dart';

class AuthProvider extends ChangeNotifier {
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  final ApiClient _api = ApiClient();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _isLoading = false;
  Map<String, dynamic>? _user;

  bool get isLoading => _isLoading;
  Map<String, dynamic>? get user => _user;
  bool get isAuthenticated => _user != null;

  String? get activeRole => _user?['role']?.toString();

  List<String> get authorizedRoles {
    final raw = _user?['roles'];
    if (raw is List && raw.isNotEmpty) {
      return raw.map((e) => e.toString()).toList();
    }
    final single = activeRole;
    return single != null ? [single] : [];
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String? role,
    List<String>? roles,
  }) async {
    _setLoading(true);
    try {
      final resolvedRoles = (roles != null && roles.isNotEmpty)
          ? roles
          : (role != null ? [role] : <String>[]);
      await _api.post('/auth/register', {
        'full_name': fullName,
        'email': email,
        'phone': phone,
        'password': password,
        'role': resolvedRoles.isNotEmpty ? resolvedRoles.first : role,
        'roles': resolvedRoles,
      });
    } finally {
      _setLoading(false);
    }
  }

  Future<void> addRole(String role) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      if (token == null) {
        throw ApiException(message: 'Not authenticated', statusCode: 401);
      }
      final data = await _api.post('/auth/roles', {'role': role}, token: token);
      await _storage.write(key: _accessKey, value: data['access_token']);
      await _storage.write(key: _refreshKey, value: data['refresh_token']);
      await fetchMe();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> switchRole(String role, {String? totpCode}) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      if (token == null) {
        throw ApiException(message: 'Not authenticated', statusCode: 401);
      }
      final currentRefresh = await _storage.read(key: _refreshKey);
      final data = await _api.post(
        '/auth/switch-role',
        {
          'role': role,
          if (currentRefresh != null) 'refresh_token': currentRefresh,
          if (totpCode != null && totpCode.isNotEmpty) 'totp_code': totpCode,
        },
        token: token,
      );
      await _storage.write(key: _accessKey, value: data['access_token']);
      await _storage.write(key: _refreshKey, value: data['refresh_token']);
      await fetchMe();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> verifyOtp({required String email, required String otp}) async {
    _setLoading(true);
    try {
      await _api.post('/auth/verify-otp', {'email': email, 'otp': otp});
    } finally {
      _setLoading(false);
    }
  }

  Future<void> resendOtp({required String email}) async {
    _setLoading(true);
    try {
      await _api.post('/auth/resend-otp', {'email': email});
    } finally {
      _setLoading(false);
    }
  }

  Future<void> login({
    required String email,
    required String password,
    String? totpCode,
  }) async {
    _setLoading(true);
    try {
      final data = await _api.post('/auth/login', {
        'email': email,
        'password': password,
        if (totpCode != null && totpCode.isNotEmpty) 'totp_code': totpCode,
      });
      await _storage.write(key: _accessKey, value: data['access_token']);
      await _storage.write(key: _refreshKey, value: data['refresh_token']);
      await fetchMe();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchMe() async {
    final token = await _storage.read(key: _accessKey);
    if (token == null) return;
    _user = await _api.get('/auth/me', token: token);
    notifyListeners();
  }

  Future<bool> tryRestoreSession() async {
    final token = await _storage.read(key: _accessKey);
    final refreshToken = await _storage.read(key: _refreshKey);
    if (token == null && refreshToken == null) return false;

    if (token != null) {
      try {
        _user = await _api.get('/auth/me', token: token);
        notifyListeners();
        return true;
      } on ApiException catch (e) {
        if (e.statusCode != 401) {
          await _clearSession();
          return false;
        }
        // Access token expired or rejected with 401; fall through to refresh.
      } catch (_) {
        // Do not clear stored tokens on transient network errors.
        return false;
      }
    }

    if (refreshToken == null || refreshToken.isEmpty) {
      await _clearSession();
      return false;
    }

    try {
      final refreshed = await _api.post(
        '/auth/refresh',
        {'refresh_token': refreshToken},
      );
      final newAccess = refreshed['access_token'];
      final newRefresh = refreshed['refresh_token'];
      if (newAccess is! String ||
          newAccess.isEmpty ||
          newRefresh is! String ||
          newRefresh.isEmpty) {
        await _clearSession();
        return false;
      }
      await _storage.write(key: _accessKey, value: newAccess);
      await _storage.write(key: _refreshKey, value: newRefresh);
      _user = await _api.get('/auth/me', token: newAccess);
      notifyListeners();
      return true;
    } catch (_) {
      await _clearSession();
      return false;
    }
  }

  Future<void> _clearSession() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    _user = null;
    notifyListeners();
  }

  Future<void> logout() async {
    final refreshToken = await _storage.read(key: _refreshKey);
    if (refreshToken != null) {
      try {
        await _api.post('/auth/logout', {'refresh_token': refreshToken});
      } catch (_) {}
    }
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    _user = null;
    notifyListeners();
  }

  Future<void> logoutAll() async {
    final token = await _storage.read(key: _accessKey);
    if (token != null) {
      try {
        await _api.post('/auth/logout-all', {}, token: token);
      } catch (_) {}
    }
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    _user = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
