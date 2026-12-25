import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/api_client.dart';

class OrganizationProvider extends ChangeNotifier {
  static const _accessKey = 'access_token';
  final ApiClient _api = ApiClient();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _isLoading = false;
  Map<String, dynamic>? _organization;

  bool get isLoading => _isLoading;
  Map<String, dynamic>? get organization => _organization;

  Future<void> fetchMyOrganization() async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      if (token == null) return;
      _organization = await _api.get('/organizations/me', token: token);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _organization = null;
      } else {
        rethrow;
      }
    } finally {
      _setLoading(false);
    }
  }

  Future<void> createOrganization(Map<String, dynamic> payload) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      _organization = await _api.post('/organizations/me', payload, token: token);
    } finally {
      _setLoading(false);
    }
  }

  Future<void> updateOrganization(Map<String, dynamic> payload) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      _organization = await _api.put('/organizations/me', payload, token: token);
    } finally {
      _setLoading(false);
    }
  }

  Future<void> uploadDocument({
    required String documentType,
    required List<int> fileBytes,
    required String filename,
  }) async {
    _setLoading(true);
    try {
      final token = await _storage.read(key: _accessKey);
      if (token == null) throw ApiException(message: 'Not authenticated', statusCode: 401);
      await _api.multipartPost(
        '/organizations/me/documents',
        token: token,
        fields: {'document_type': documentType},
        fileField: 'file',
        fileBytes: fileBytes,
        filename: filename,
      );
      await fetchMyOrganization();
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
