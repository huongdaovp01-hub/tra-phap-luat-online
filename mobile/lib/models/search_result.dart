import 'json_utils.dart';

/// Kết quả tìm kiếm (GET /api/search).
class SearchResult {
  final String articleId;
  final String documentId;
  final String documentNumber;
  final String documentTitle;
  final String location;
  final String articleTitle;
  final String snippet;
  final double score;

  const SearchResult({
    required this.articleId,
    this.documentId = '',
    this.documentNumber = '',
    this.documentTitle = '',
    this.location = '',
    this.articleTitle = '',
    this.snippet = '',
    this.score = 0,
  });

  factory SearchResult.fromJson(Map<String, dynamic> json) => SearchResult(
        articleId: asString(json['article_id']),
        documentId: asString(json['document_id']),
        documentNumber: asString(json['document_number']),
        documentTitle: asString(json['document_title']),
        location: asString(json['location']),
        articleTitle: asString(json['article_title']),
        snippet: asString(json['snippet']),
        score: asDouble(json['score']),
      );
}
