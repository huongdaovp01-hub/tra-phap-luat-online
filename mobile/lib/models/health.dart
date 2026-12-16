import 'json_utils.dart';

/// Trạng thái máy chủ (GET /api/health).
class HealthStatus {
  final String status;
  final int documents;
  final int articles;
  final String llmProvider;

  const HealthStatus({
    this.status = '',
    this.documents = 0,
    this.articles = 0,
    this.llmProvider = '',
  });

  factory HealthStatus.fromJson(Map<String, dynamic> json) => HealthStatus(
        status: asString(json['status']),
        documents: asInt(json['documents']),
        articles: asInt(json['articles']),
        llmProvider: asString(json['llm_provider']),
      );

  Map<String, dynamic> toJson() => {
        'status': status,
        'documents': documents,
        'articles': articles,
        'llm_provider': llmProvider,
      };

  bool get isOk => status.trim().toLowerCase() == 'ok';
}
