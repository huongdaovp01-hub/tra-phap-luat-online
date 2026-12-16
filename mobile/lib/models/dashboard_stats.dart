import 'domain.dart';
import 'json_utils.dart';

/// Tổng hợp số liệu kho pháp điển & kiểm chứng từ GET /api/stats.
class CorpusTotals {
  final int documents;
  final int sections;
  final int articles;
  final int units;
  final int embeddedUnits;
  final int amendedDocs;
  final String? latestIssuedDate;
  final int qaTotal;
  final int qaAnswered;
  final int qaNoBasis;

  const CorpusTotals({
    this.documents = 0,
    this.sections = 0,
    this.articles = 0,
    this.units = 0,
    this.embeddedUnits = 0,
    this.amendedDocs = 0,
    this.latestIssuedDate,
    this.qaTotal = 0,
    this.qaAnswered = 0,
    this.qaNoBasis = 0,
  });

  factory CorpusTotals.fromJson(Map<String, dynamic> json) => CorpusTotals(
        documents: asInt(json['documents']),
        sections: asInt(json['sections']),
        articles: asInt(json['articles']),
        units: asInt(json['units']),
        embeddedUnits: asInt(json['embedded_units']),
        amendedDocs: asInt(json['amended_docs']),
        latestIssuedDate: asStringOrNull(json['latest_issued_date']),
        qaTotal: asInt(json['qa_total']),
        qaAnswered: asInt(json['qa_answered']),
        qaNoBasis: asInt(json['qa_no_basis']),
      );

  Map<String, dynamic> toJson() => {
        'documents': documents,
        'sections': sections,
        'articles': articles,
        'units': units,
        'embedded_units': embeddedUnits,
        'amended_docs': amendedDocs,
        'latest_issued_date': latestIssuedDate,
        'qa_total': qaTotal,
        'qa_answered': qaAnswered,
        'qa_no_basis': qaNoBasis,
      };

  /// Tỷ lệ đơn vị pháp lý đã được tạo vector ngữ nghĩa (0..1).
  double get embeddingCoverage =>
      units > 0 ? (embeddedUnits / units).clamp(0.0, 1.0) : 0.0;

  /// Tỷ lệ truy vấn trả lời có căn cứ nguyên văn (0..1).
  double get verifiedAnswerRate =>
      qaTotal > 0 ? (qaAnswered / qaTotal).clamp(0.0, 1.0) : 0.0;
}

/// Phân bổ số liệu từng lĩnh vực pháp luật trong GET /api/stats.
class DomainBreakdown {
  final String id;
  final String name;
  final String icon;
  final int documents;
  final int articles;
  final int units;

  const DomainBreakdown({
    required this.id,
    required this.name,
    this.icon = '',
    this.documents = 0,
    this.articles = 0,
    this.units = 0,
  });

  factory DomainBreakdown.fromJson(Map<String, dynamic> json) {
    final id = asString(json['id']);
    final fallback = kFallbackDomains.where((d) => d.id == id).firstOrNull;
    return DomainBreakdown(
      id: id,
      name: asStringOrNull(json['name']) ?? fallback?.name ?? id,
      icon: asStringOrNull(json['icon']) ?? fallback?.icon ?? '',
      documents: asInt(json['documents']),
      articles: asInt(json['articles']),
      units: asInt(json['units']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'documents': documents,
        'articles': articles,
        'units': units,
      };

  LegalDomain toLegalDomain() => LegalDomain(
        id: id,
        name: name,
        icon: icon,
        documentCount: documents,
      );
}

/// Mục nhật ký hỏi đáp gần đây từ trường `recent_qa` của GET /api/stats.
class RecentQaItem {
  final String answerId;
  final String? createdAt;
  final String question;
  final String? domain;
  final String status;
  final int retrievedCount;
  final int rejectedCount;

  const RecentQaItem({
    required this.answerId,
    this.createdAt,
    this.question = '',
    this.domain,
    this.status = '',
    this.retrievedCount = 0,
    this.rejectedCount = 0,
  });

  factory RecentQaItem.fromJson(Map<String, dynamic> json) => RecentQaItem(
        answerId: asString(json['answer_id']),
        createdAt: asStringOrNull(json['created_at']),
        question: asString(json['question']),
        domain: asStringOrNull(json['domain']),
        status: asString(json['status']),
        retrievedCount: asInt(json['retrieved_count']),
        rejectedCount: asInt(json['rejected_count']),
      );

  Map<String, dynamic> toJson() => {
        'answer_id': answerId,
        'created_at': createdAt,
        'question': question,
        'domain': domain,
        'status': status,
        'retrieved_count': retrievedCount,
        'rejected_count': rejectedCount,
      };

  bool get isAnswered => status.trim().toLowerCase() == 'answered';
  bool get isNoBasis => status.trim().toLowerCase() == 'no_basis';
}

/// Phản hồi đầy đủ của GET /api/stats.
class DashboardStats {
  final CorpusTotals totals;
  final List<DomainBreakdown> domains;
  final List<RecentQaItem> recentQa;
  final String llmProvider;
  final String source;

  const DashboardStats({
    this.totals = const CorpusTotals(),
    this.domains = const [],
    this.recentQa = const [],
    this.llmProvider = '',
    this.source = 'congbao.chinhphu.vn',
  });

  factory DashboardStats.fromJson(Map<String, dynamic> json) => DashboardStats(
        totals: CorpusTotals.fromJson(asMap(json['totals'])),
        domains: asObjectList(json['domains'], DomainBreakdown.fromJson),
        recentQa: asObjectList(json['recent_qa'], RecentQaItem.fromJson),
        llmProvider: asString(json['llm_provider']),
        source: asStringOrNull(json['source']) ?? 'congbao.chinhphu.vn',
      );

  /// Dữ liệu dự phòng khi chưa thể kết nối máy chủ (giữ đủ 10 lĩnh vực).
  factory DashboardStats.fallback() => DashboardStats(
        totals: const CorpusTotals(),
        domains: kFallbackDomains
            .map(
              (d) => DomainBreakdown(
                id: d.id,
                name: d.name,
                icon: d.icon,
                documents: d.documentCount,
              ),
            )
            .toList(),
        recentQa: const [],
        llmProvider: '',
        source: 'congbao.chinhphu.vn',
      );

  Map<String, dynamic> toJson() => {
        'totals': totals.toJson(),
        'domains': domains.map((d) => d.toJson()).toList(),
        'recent_qa': recentQa.map((q) => q.toJson()).toList(),
        'llm_provider': llmProvider,
        'source': source,
      };
}

/// Nguồn gốc kiểm chứng SHA-256 của từng đơn vị điều khoản trong GET /api/qa-logs/{answer_id}.
class RetrievedUnitProvenance {
  final String unitId;
  final String location;
  final String documentNumber;
  final String? sourceName;
  final String? sourceUrl;
  final String? fileSha256;
  final String? fetchedAt;

  const RetrievedUnitProvenance({
    required this.unitId,
    this.location = '',
    this.documentNumber = '',
    this.sourceName,
    this.sourceUrl,
    this.fileSha256,
    this.fetchedAt,
  });

  factory RetrievedUnitProvenance.fromJson(Map<String, dynamic> json) =>
      RetrievedUnitProvenance(
        unitId: asString(json['unit_id']),
        location: asString(json['location']),
        documentNumber: asString(json['document_number']),
        sourceName: asStringOrNull(json['source_name']),
        sourceUrl: asStringOrNull(json['source_url']),
        fileSha256: asStringOrNull(json['file_sha256']),
        fetchedAt: asStringOrNull(json['fetched_at']),
      );

  Map<String, dynamic> toJson() => {
        'unit_id': unitId,
        'location': location,
        'document_number': documentNumber,
        'source_name': sourceName,
        'source_url': sourceUrl,
        'file_sha256': fileSha256,
        'fetched_at': fetchedAt,
      };

  /// Rút gọn mã băm SHA-256 để hiển thị gọn trên thiết bị di động.
  String get shortSha256 {
    final hash = fileSha256?.trim() ?? '';
    if (hash.length <= 16) return hash;
    return '${hash.substring(0, 12)}…${hash.substring(hash.length - 6)}';
  }
}

/// Nhật ký kiểm chứng chi tiết cho một câu trả lời (GET /api/qa-logs/{answer_id}).
class QaAuditLog {
  final String answerId;
  final String? createdAt;
  final String question;
  final String? domain;
  final String status;
  final int retrievedCount;
  final List<RetrievedUnitProvenance> retrievedUnits;
  final List<Map<String, dynamic>> rejected;

  const QaAuditLog({
    required this.answerId,
    this.createdAt,
    this.question = '',
    this.domain,
    this.status = '',
    this.retrievedCount = 0,
    this.retrievedUnits = const [],
    this.rejected = const [],
  });

  factory QaAuditLog.fromJson(Map<String, dynamic> json) {
    final rawRejected = json['rejected'];
    final rejectedList = <Map<String, dynamic>>[];
    if (rawRejected is List) {
      for (final item in rawRejected) {
        if (item is Map) {
          rejectedList.add(asMap(item));
        } else if (item != null) {
          rejectedList.add({'reason': item.toString()});
        }
      }
    }

    final units = asObjectList(
      json['retrieved_units'],
      RetrievedUnitProvenance.fromJson,
    );
    final count = asIntOrNull(json['retrieved_count']) ?? units.length;

    return QaAuditLog(
      answerId: asString(json['answer_id']),
      createdAt: asStringOrNull(json['created_at']),
      question: asString(json['question']),
      domain: asStringOrNull(json['domain']),
      status: asString(json['status']),
      retrievedCount: count,
      retrievedUnits: units,
      rejected: rejectedList,
    );
  }

  Map<String, dynamic> toJson() => {
        'answer_id': answerId,
        'created_at': createdAt,
        'question': question,
        'domain': domain,
        'status': status,
        'retrieved_count': retrievedCount,
        'retrieved_units': retrievedUnits.map((u) => u.toJson()).toList(),
        'rejected': rejected,
      };

  int get rejectedCount => rejected.length;
  bool get isAnswered => status.trim().toLowerCase() == 'answered';
  bool get isNoBasis => status.trim().toLowerCase() == 'no_basis';
}
