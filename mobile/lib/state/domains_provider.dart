import 'package:flutter/foundation.dart';

import '../models/domain.dart';
import '../services/api_client.dart';

/// Quản lý danh sách 10 lĩnh vực pháp luật (có dự phòng tĩnh khi mất kết nối).
class DomainsProvider extends ChangeNotifier {
  final LegalApiClient _apiClient;

  List<LegalDomain> _domains = List<LegalDomain>.from(kFallbackDomains);
  bool _isLoading = false;
  bool _loadedFromServer = false;
  String? _error;

  DomainsProvider(this._apiClient);

  List<LegalDomain> get domains => List.unmodifiable(_domains);
  bool get isLoading => _isLoading;
  bool get loadedFromServer => _loadedFromServer;
  String? get error => _error;

  LegalDomain? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final d in _domains) {
      if (d.id == id) return d;
    }
    return null;
  }

  Future<void> loadDomains({bool force = false}) async {
    if (_isLoading) return;
    if (_loadedFromServer && !force) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fetched = await _apiClient.getDomains();
      if (fetched.isNotEmpty) {
        _domains = fetched;
        _loadedFromServer = true;
      } else {
        _domains = List<LegalDomain>.from(kFallbackDomains);
        _loadedFromServer = false;
      }
    } on ApiException catch (e) {
      _error = e.message;
      if (_domains.isEmpty) {
        _domains = List<LegalDomain>.from(kFallbackDomains);
      }
    } catch (_) {
      _error = 'Không thể tải danh sách lĩnh vực từ máy chủ.';
      if (_domains.isEmpty) {
        _domains = List<LegalDomain>.from(kFallbackDomains);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
