import 'json_utils.dart';

/// Văn bản pháp luật (GET /api/documents, /api/documents/{id}).
class LegalDocument {
  final String id;
  final String number;
  final String title;
  final String type;
  final String issuer;
  final String? issuedDate;
  final List<String> domains;
  final int articleCount;
  final String? sourceUrl;
  final String? pdfUrl;
  final String? effectNote;
  final List<TocNode> toc;

  const LegalDocument({
    required this.id,
    this.number = '',
    this.title = '',
    this.type = '',
    this.issuer = '',
    this.issuedDate,
    this.domains = const [],
    this.articleCount = 0,
    this.sourceUrl,
    this.pdfUrl,
    this.effectNote,
    this.toc = const [],
  });

  factory LegalDocument.fromJson(Map<String, dynamic> json) => LegalDocument(
        id: asString(json['id']),
        number: asString(json['number']),
        title: asString(json['title']),
        type: asString(json['type']),
        issuer: asString(json['issuer']),
        issuedDate: asStringOrNull(json['issued_date']),
        domains: asStringList(json['domains']),
        articleCount: asInt(json['article_count']),
        sourceUrl: asStringOrNull(json['source_url']),
        pdfUrl: asStringOrNull(json['pdf_url']),
        effectNote: asStringOrNull(json['effect_note']),
        toc: asObjectList(json['toc'], TocNode.fromJson),
      );

  /// Tiêu đề hiển thị: "Nghị định 168/2024/NĐ-CP".
  String get heading {
    final h = [type, number].where((s) => s.trim().isNotEmpty).join(' ');
    return h.isNotEmpty ? h : title;
  }

  /// URL ưu tiên để mở nguồn chính thức.
  String? get preferredUrl => sourceUrl ?? pdfUrl;
}

/// Loại nút mục lục.
enum TocType { phan, chuong, muc, tieuMuc, dieu, unknown }

TocType parseTocType(dynamic v) {
  switch (asString(v).trim().toLowerCase()) {
    case 'phan':
      return TocType.phan;
    case 'chuong':
      return TocType.chuong;
    case 'muc':
      return TocType.muc;
    case 'tieu_muc':
      return TocType.tieuMuc;
    case 'dieu':
      return TocType.dieu;
    default:
      return TocType.unknown;
  }
}

class TocNode {
  final TocType type;
  final String label;
  final String title;
  final String? articleId;
  final List<TocNode> children;

  const TocNode({
    required this.type,
    this.label = '',
    this.title = '',
    this.articleId,
    this.children = const [],
  });

  factory TocNode.fromJson(Map<String, dynamic> json) => TocNode(
        type: parseTocType(json['type']),
        label: asString(json['label']),
        title: asString(json['title']),
        articleId: asStringOrNull(json['article_id']),
        children: asObjectList(json['children'], TocNode.fromJson),
      );

  bool get isArticle => type == TocType.dieu && articleId != null;

  String get displayText {
    if (label.isEmpty) return title;
    if (title.isEmpty) return label;
    return '$label. $title';
  }

  /// Đếm số Điều trong cây con.
  int get articleCount {
    if (isArticle) return 1;
    var n = 0;
    for (final c in children) {
      n += c.articleCount;
    }
    return n;
  }
}
