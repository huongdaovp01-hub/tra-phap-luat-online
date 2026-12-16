import 'json_utils.dart';

/// Điều luật (GET /api/articles/{id}).
class Article {
  final String id;
  final String documentId;
  final String documentNumber;
  final String documentTitle;
  final List<String> path;
  final String number;
  final String title;
  final String content;
  final List<Clause> clauses;
  final String? sourceUrl;
  final String? pdfUrl;
  final String? effectNote;
  final String? prevArticleId;
  final String? nextArticleId;

  const Article({
    required this.id,
    this.documentId = '',
    this.documentNumber = '',
    this.documentTitle = '',
    this.path = const [],
    this.number = '',
    this.title = '',
    this.content = '',
    this.clauses = const [],
    this.sourceUrl,
    this.pdfUrl,
    this.effectNote,
    this.prevArticleId,
    this.nextArticleId,
  });

  factory Article.fromJson(Map<String, dynamic> json) => Article(
        id: asString(json['id']),
        documentId: asString(json['document_id']),
        documentNumber: asString(json['document_number']),
        documentTitle: asString(json['document_title']),
        path: asStringList(json['path']),
        number: asString(json['number']),
        title: asString(json['title']),
        content: asString(json['content']),
        clauses: asObjectList(json['clauses'], Clause.fromJson),
        sourceUrl: asStringOrNull(json['source_url']),
        pdfUrl: asStringOrNull(json['pdf_url']),
        effectNote: asStringOrNull(json['effect_note']),
        prevArticleId: asStringOrNull(json['prev_article_id']),
        nextArticleId: asStringOrNull(json['next_article_id']),
      );

  /// "Điều 7. Xử phạt ..." – không lặp lại nếu title đã có tiền tố "Điều".
  String get heading {
    final t = title.trim();
    if (t.toLowerCase().startsWith('điều')) return t;
    if (number.isEmpty) return t;
    return t.isEmpty ? 'Điều $number' : 'Điều $number. $t';
  }

  /// Văn bản nguyên văn để sao chép. Ưu tiên `content` (nguyên văn từ CSDL).
  String get verbatimText {
    if (content.trim().isNotEmpty) return content;
    final b = StringBuffer(heading);
    for (final c in clauses) {
      b.write('\n${c.number}. ${c.text}');
      for (final p in c.points) {
        b.write('\n${p.letter}) ${p.text}');
      }
    }
    return b.toString();
  }

  /// URL ưu tiên để mở văn bản gốc.
  String? get preferredUrl => sourceUrl ?? pdfUrl;
}

class Clause {
  final String number;
  final String text;
  final List<LegalPoint> points;

  const Clause({this.number = '', this.text = '', this.points = const []});

  factory Clause.fromJson(Map<String, dynamic> json) => Clause(
        number: asString(json['number']),
        text: asString(json['text']),
        points: asObjectList(json['points'], LegalPoint.fromJson),
      );
}

class LegalPoint {
  final String letter;
  final String text;

  const LegalPoint({this.letter = '', this.text = ''});

  factory LegalPoint.fromJson(Map<String, dynamic> json) => LegalPoint(
        letter: asString(json['letter']),
        text: asString(json['text']),
      );
}
