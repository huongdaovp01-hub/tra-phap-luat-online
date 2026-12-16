import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/article.dart';
import '../models/chat.dart';
import '../models/dashboard_stats.dart';
import '../models/document.dart';
import '../models/domain.dart';
import '../models/health.dart';
import '../models/json_utils.dart';
import '../models/search_result.dart';

/// Lỗi trả về từ tầng gọi API với thông báo tiếng Việt thân thiện.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isTimeout;
  final bool isNetworkError;

  const ApiException(
    this.message, {
    this.statusCode,
    this.isTimeout = false,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

/// HTTP client giao tiếp với Backend "Tra cứu pháp luật".
class LegalApiClient {
  static const Duration defaultTimeout = Duration(seconds: 15);
  static const Duration chatTimeout = Duration(seconds: 30);

  String _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration _defaultTimeout;
  final Duration _chatTimeout;

  LegalApiClient({
    required String baseUrl,
    http.Client? httpClient,
    this._defaultTimeout = LegalApiClient.defaultTimeout,
    this._chatTimeout = LegalApiClient.chatTimeout,
  })  : _baseUrl = normalizeBaseUrl(baseUrl),
        _client = httpClient ?? http.Client(),
        _ownsClient = httpClient == null;

  String get baseUrl => _baseUrl;

  void updateBaseUrl(String baseUrl) {
    _baseUrl = normalizeBaseUrl(baseUrl);
  }

  /// Chuẩn hóa URL gốc: loại bỏ khoảng trắng và dấu `/` cuối.
  static String normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    if (_baseUrl.isEmpty) {
      throw const ApiException(
        'Chưa cấu hình địa chỉ máy chủ API. Vui lòng kiểm tra trong mục Cài đặt.',
        isNetworkError: true,
      );
    }
    final parsed = Uri.tryParse('$_baseUrl$path');
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      throw ApiException(
        'Địa chỉ máy chủ không hợp lệ: "$_baseUrl". Vui lòng kiểm tra lại trong Cài đặt.',
        isNetworkError: true,
      );
    }
    if (queryParameters == null || queryParameters.isEmpty) {
      return parsed;
    }
    return parsed.replace(queryParameters: queryParameters);
  }

  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    required Duration timeout,
  }) async {
    http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại sau ít phút.',
        isTimeout: true,
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối đến máy chủ. Vui lòng kiểm tra mạng và địa chỉ API trong mục Cài đặt.',
        isNetworkError: true,
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('socket') ||
          msg.contains('connection') ||
          msg.contains('host lookup') ||
          msg.contains('network')) {
        throw const ApiException(
          'Không thể kết nối đến máy chủ. Vui lòng kiểm tra mạng và địa chỉ API trong mục Cài đặt.',
          isNetworkError: true,
        );
      }
      throw const ApiException(
        'Đã xảy ra lỗi không xác định khi kết nối máy chủ. Vui lòng thử lại.',
      );
    }

    final decodedText = utf8.decode(response.bodyBytes, allowMalformed: true);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decodedText.trim().isEmpty) return null;
      try {
        return jsonDecode(decodedText);
      } on FormatException {
        throw ApiException(
          'Dữ liệu phản hồi từ máy chủ không đúng định dạng JSON.',
          statusCode: response.statusCode,
        );
      }
    }

    final serverDetail = _extractErrorDetail(decodedText);
    throw ApiException(
      _friendlyHttpError(response.statusCode, serverDetail),
      statusCode: response.statusCode,
    );
  }

  String? _extractErrorDetail(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first['msg'] != null) {
            return first['msg'].toString();
          }
        }
        final message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } catch (_) {
      // Không phải JSON, bỏ qua.
    }
    return null;
  }

  String _friendlyHttpError(int statusCode, String? serverDetail) {
    if (serverDetail != null && serverDetail.isNotEmpty) {
      return serverDetail;
    }
    switch (statusCode) {
      case 400:
        return 'Yêu cầu không hợp lệ (HTTP 400). Vui lòng kiểm tra lại nội dung.';
      case 404:
        return 'Không tìm thấy văn bản hoặc điều luật yêu cầu (HTTP 404).';
      case 422:
        return 'Dữ liệu gửi lên chưa đúng định dạng (HTTP 422).';
      case 429:
        return 'Bạn đang gửi yêu cầu quá nhanh. Vui lòng chờ một lát rồi thử lại.';
      case 500:
        return 'Máy chủ gặp lỗi nội bộ (HTTP 500). Vui lòng thử lại sau.';
      case 502:
      case 503:
      case 504:
        return 'Máy chủ tạm thời không khả dụng (HTTP $statusCode). Vui lòng thử lại sau.';
      default:
        return 'Máy chủ trả về lỗi (HTTP $statusCode). Vui lòng thử lại.';
    }
  }

  Map<String, String> get _jsonHeaders => const {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=utf-8',
      };

  /// GET /api/health
  Future<HealthStatus> getHealth() async {
    final uri = _buildUri('/api/health');
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return HealthStatus.fromJson(asMap(data));
  }

  /// GET /api/domains
  Future<List<LegalDomain>> getDomains() async {
    final uri = _buildUri('/api/domains');
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return asObjectList(data, LegalDomain.fromJson);
  }

  /// POST /api/chat
  Future<ChatResponse> chat({
    required String question,
    String? domain,
    List<HistoryTurn>? history,
  }) async {
    final uri = _buildUri('/api/chat');
    final body = <String, dynamic>{
      'question': question.trim(),
    };
    if (domain != null && domain.trim().isNotEmpty) {
      body['domain'] = domain.trim();
    }
    if (history != null && history.isNotEmpty) {
      body['history'] = history.map((h) => h.toJson()).toList();
    }

    final data = await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode(body),
      ),
      timeout: _chatTimeout,
    );
    return ChatResponse.fromJson(asMap(data));
  }

  /// GET /api/search?q=...&domain=...&limit=20
  Future<List<SearchResult>> search({
    required String query,
    String? domain,
    int limit = 20,
  }) async {
    final params = <String, String>{
      'q': query.trim(),
      'limit': limit.toString(),
    };
    if (domain != null && domain.trim().isNotEmpty) {
      params['domain'] = domain.trim();
    }
    final uri = _buildUri('/api/search', params);
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return asObjectList(data, SearchResult.fromJson);
  }

  /// GET /api/documents?domain=...
  Future<List<LegalDocument>> getDocuments({String? domain}) async {
    final params = <String, String>{};
    if (domain != null && domain.trim().isNotEmpty) {
      params['domain'] = domain.trim();
    }
    final uri = _buildUri('/api/documents', params.isEmpty ? null : params);
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return asObjectList(data, LegalDocument.fromJson);
  }

  /// GET /api/documents/{document_id}
  Future<LegalDocument> getDocumentDetail(String documentId) async {
    final encodedId = Uri.encodeComponent(documentId);
    final uri = _buildUri('/api/documents/$encodedId');
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return LegalDocument.fromJson(asMap(data));
  }

  /// GET /api/articles/{article_id}
  Future<Article> getArticle(String articleId) async {
    final encodedId = Uri.encodeComponent(articleId);
    final uri = _buildUri('/api/articles/$encodedId');
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return Article.fromJson(asMap(data));
  }

  /// GET /api/stats
  Future<DashboardStats> getStats() async {
    final uri = _buildUri('/api/stats');
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return DashboardStats.fromJson(asMap(data));
  }

  /// GET /api/qa-logs/{answer_id}
  Future<QaAuditLog> getQaLog(String answerId) async {
    final encodedId = Uri.encodeComponent(answerId);
    final uri = _buildUri('/api/qa-logs/$encodedId');
    final data = await _send(
      () => _client.get(uri, headers: const {'Accept': 'application/json'}),
      timeout: _defaultTimeout,
    );
    return QaAuditLog.fromJson(asMap(data));
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
