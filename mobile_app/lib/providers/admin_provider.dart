import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/api_client.dart';

class AdminProvider extends ChangeNotifier {
  static const _accessKey = 'access_token';
  final ApiClient _api = ApiClient();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _isLoading = false;
  Map<String, dynamic>? _dashboard;
  Map<String, dynamic>? _analytics;
  Map<String, dynamic>? _userSummary;
  List<dynamic> _organizations = [];
  List<dynamic> _history = [];
  List<dynamic> _auditLogs = [];
  List<dynamic> _users = [];
  List<dynamic> _deliveries = [];

  bool get isLoading => _isLoading;
  Map<String, dynamic>? get dashboard => _dashboard;
  Map<String, dynamic>? get analytics => _analytics;
  Map<String, dynamic>? get userSummary => _userSummary;
  List<dynamic> get organizations => _organizations;
  List<dynamic> get history => _history;
  List<dynamic> get auditLogs => _auditLogs;
  List<dynamic> get users => _users;
  List<dynamic> get deliveries => _deliveries;

  Future<void> fetchDashboard() async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      final results = await Future.wait([
        _api.get('/admin/dashboard', token: token),
        _api.get('/analytics/summary', token: token),
      ]);
      _dashboard = results[0];
      _analytics = results[1];
    } catch (_) {
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchUsers({
    String? search,
    String? role,
    bool? isVerified,
    String? accountStatus,
    bool? isFlagged,
  }) async {
    final token = await _storage.read(key: _accessKey);
    if (token == null) return;
    final params = <String, String>{};
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
    if (role != null && role.isNotEmpty) params['role'] = role;
    if (isVerified != null) params['is_verified'] = isVerified.toString();
    if (accountStatus != null && accountStatus.isNotEmpty) params['account_status'] = accountStatus;
    if (isFlagged != null) params['is_flagged'] = isFlagged.toString();
    final query = params.isEmpty
        ? ''
        : '?${params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
    _users = await _api.getList('/admin/users$query', token: token);
    notifyListeners();
  }

  Future<void> fetchUserSummary() async {
    final token = await _storage.read(key: _accessKey);
    if (token == null) return;
    _userSummary = await _api.get('/admin/users/summary', token: token);
    notifyListeners();
  }

  Future<Map<String, dynamic>> fetchUserDetail(int userId) async {
    final token = await _storage.read(key: _accessKey);
    return _api.get('/admin/users/$userId', token: token);
  }

  Future<void> flagUser(int userId, String reason) async {
    final token = await _storage.read(key: _accessKey);
    await _api.post('/admin/users/$userId/flag', {'reason': reason}, token: token);
    await fetchUserSummary();
    await fetchUsers();
  }

  Future<void> suspendUser(int userId, String reason) async {
    final token = await _storage.read(key: _accessKey);
    await _api.post('/admin/users/$userId/suspend', {'reason': reason}, token: token);
    await fetchUserSummary();
    await fetchUsers();
  }

  Future<void> restoreUser(int userId, String reason) async {
    final token = await _storage.read(key: _accessKey);
    await _api.post('/admin/users/$userId/restore', {'reason': reason}, token: token);
    await fetchUserSummary();
    await fetchUsers();
  }

  Future<void> deleteUserPermanently(
    int userId, {
    required String reason,
    required String totpCode,
  }) async {
    final token = await _storage.read(key: _accessKey);
    await _api.post(
      '/admin/users/$userId/delete',
      {'reason': reason, 'totp_code': totpCode, 'confirm': true},
      token: token,
    );
    await fetchUserSummary();
    await fetchUsers();
  }

  Future<void> fetchAuditLogs() async {
    final token = await _storage.read(key: _accessKey);
    if (token == null) return;
    _auditLogs = await _api.getList('/admin/audit-logs', token: token);
    notifyListeners();
  }

  Future<void> fetchDeliveries() async {
    final token = await _storage.read(key: _accessKey);
    if (token == null) return;
    _deliveries = await _api.getList('/deliveries/available', token: token);
    notifyListeners();
  }

  Future<void> fetchOrganizations({String? status, String? orgType}) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      final params = <String, String>{};
      if (status != null && status.isNotEmpty) params['verification_status'] = status;
      if (orgType != null && orgType.isNotEmpty) params['org_type'] = orgType;
      final query = params.isEmpty
          ? ''
          : '?${params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
      _organizations = await _api.getList('/admin/organizations$query', token: token);
    } finally {
      _setLoading(false);
    }
  }

  Future<Map<String, dynamic>> fetchOrganizationDetails(int orgId) async {
    final token = await _storage.read(key: _accessKey);
    return _api.get('/admin/organizations/$orgId', token: token);
  }

  Future<Uint8List> fetchDocumentPreview(int orgId, int docId) async {
    final token = await _storage.read(key: _accessKey);
    return _api.getBytes(
      '/admin/organizations/$orgId/documents/$docId/preview',
      token: token,
    );
  }

  Future<void> approveOrganization(int orgId) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      await _api.post('/admin/organizations/$orgId/approve', {}, token: token);
      await fetchDashboard();
      await fetchOrganizations();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> rejectOrganization(int orgId, String reason) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      await _api.post(
        '/admin/organizations/$orgId/reject',
        {'reason': reason},
        token: token,
      );
      await fetchDashboard();
      await fetchOrganizations();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchVerificationHistory() async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      _history = await _api.getList('/admin/verification-history', token: token);
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
