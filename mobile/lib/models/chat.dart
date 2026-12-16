import 'json_utils.dart';

/// Trạng thái câu trả lời từ POST /api/chat.
enum AnswerStatus { answered, noBasis, error }

AnswerStatus parseAnswerStatus(dynamic v) {
  switch (asString(v).trim().toLowerCase()) {
    case 'answered':
      return AnswerStatus.answered;
    case 'no_basis':
      return AnswerStatus.noBasis;
    default:
      return AnswerStatus.error;
  }
}

String answerStatusToJson(AnswerStatus s) {
  switch (s) {
    case AnswerStatus.answered:
      return 'answered';
    case AnswerStatus.noBasis:
      return 'no_basis';
    case AnswerStatus.error:
      return 'error';
  }
}

/// Một trích dẫn nguyên văn.
class Citation {
  final int index;
  final String articleId;
  final String documentId;
  final String documentNumber;
  final String documentTitle;
  final String documentType;
  final String? issuedDate;
  final String location;
  final List<String> path;
  final String quote;
  final bool verified;
  final String? sourceUrl;
  final String? pdfUrl;
  final String? effectNote;

  const Citation({
    required this.index,
    required this.articleId,
    this.documentId = '',
    this.documentNumber = '',
    this.documentTitle = '',
    this.documentType = '',
    this.issuedDate,
    this.location = '',
    this.path = const [],
    this.quote = '',
    this.verified = false,
    this.sourceUrl,
    this.pdfUrl,
    this.effectNote,
  });

  factory Citation.fromJson(Map<String, dynamic> json) => Citation(
        index: asInt(json['index']),
        articleId: asString(json['article_id']),
        documentId: asString(json['document_id']),
        documentNumber: asString(json['document_number']),
        documentTitle: asString(json['document_title']),
        documentType: asString(json['document_type']),
        issuedDate: asStringOrNull(json['issued_date']),
        location: asString(json['location']),
        path: asStringList(json['path']),
        quote: asString(json['quote']),
        // Mặc định false: chỉ hiển thị khi backend xác nhận rõ ràng.
        verified: asBool(json['verified'], false),
        sourceUrl: asStringOrNull(json['source_url']),
        pdfUrl: asStringOrNull(json['pdf_url']),
        effectNote: asStringOrNull(json['effect_note']),
      );

  Map<String, dynamic> toJson() => {
        'index': index,
        'article_id': articleId,
        'document_id': documentId,
        'document_number': documentNumber,
        'document_title': documentTitle,
        'document_type': documentType,
        'issued_date': issuedDate,
        'location': location,
        'path': path,
        'quote': quote,
        'verified': verified,
        'source_url': sourceUrl,
        'pdf_url': pdfUrl,
        'effect_note': effectNote,
      };

  /// Chỉ hiển thị trích dẫn đã xác minh và có nội dung nguyên văn.
  bool get isDisplayable => verified && quote.trim().isNotEmpty;

  /// URL ưu tiên để mở văn bản gốc (nguồn trang web hoặc PDF).
  String? get preferredUrl => sourceUrl ?? pdfUrl;

  /// Nhãn ngắn kết hợp loại và số hiệu văn bản (vd: "Nghị định 168/2024/NĐ-CP").
  String get documentHeading {
    final parts = [documentType, documentNumber]
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.join(' ');
  }
}

class RelatedArticle {
  final String articleId;
  final String documentNumber;
  final String location;
  final String title;

  const RelatedArticle({
    required this.articleId,
    this.documentNumber = '',
    this.location = '',
    this.title = '',
  });

  factory RelatedArticle.fromJson(Map<String, dynamic> json) => RelatedArticle(
        articleId: asString(json['article_id']),
        documentNumber: asString(json['document_number']),
        location: asString(json['location']),
        title: asString(json['title']),
      );

  Map<String, dynamic> toJson() => {
        'article_id': articleId,
        'document_number': documentNumber,
        'location': location,
        'title': title,
      };
}

class ChatResponse {
  final String answerId;
  final AnswerStatus status;
  final String summary;
  final List<Citation> citations;
  final List<RelatedArticle> relatedArticles;
  final List<String> warnings;
  final String disclaimer;

  static const String defaultDisclaimer =
      'Thông tin chỉ mang tính tra cứu, không thay thế tư vấn pháp lý chính thức.';

  const ChatResponse({
    this.answerId = '',
    required this.status,
    this.summary = '',
    this.citations = const [],
    this.relatedArticles = const [],
    this.warnings = const [],
    this.disclaimer = defaultDisclaimer,
  });

  factory ChatResponse.fromJson(Map<String, dynamic> json) => ChatResponse(
        answerId: asString(json['answer_id']),
        status: parseAnswerStatus(json['status']),
        summary: asString(json['summary']),
        citations: asObjectList(json['citations'], Citation.fromJson),
        relatedArticles:
            asObjectList(json['related_articles'], RelatedArticle.fromJson),
        warnings: asStringList(json['warnings']),
        disclaimer: asStringOrNull(json['disclaimer']) ?? defaultDisclaimer,
      );

  Map<String, dynamic> toJson() => {
        'answer_id': answerId,
        'status': answerStatusToJson(status),
        'summary': summary,
        'citations': citations.map((c) => c.toJson()).toList(),
        'related_articles': relatedArticles.map((r) => r.toJson()).toList(),
        'warnings': warnings,
        'disclaimer': disclaimer,
      };

  /// Trích dẫn được phép hiển thị (verified == true), sắp theo index.
  List<Citation> get verifiedCitations {
    final list = citations.where((c) => c.isDisplayable).toList();
    list.sort((a, b) => a.index.compareTo(b.index));
    return list;
  }

  Citation? citationByIndex(int n) {
    for (final c in citations) {
      if (c.index == n && c.isDisplayable) return c;
    }
    return null;
  }
}

/// Một lượt hội thoại gửi lên làm ngữ cảnh.
class HistoryTurn {
  final String role; // 'user' | 'assistant'
  final String content;

  const HistoryTurn({required this.role, required this.content});

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}
