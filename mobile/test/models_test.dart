import 'package:flutter_test/flutter_test.dart';

import 'package:tra_cuu_phap_luat/models/article.dart';
import 'package:tra_cuu_phap_luat/models/chat.dart';
import 'package:tra_cuu_phap_luat/models/chat_message.dart';
import 'package:tra_cuu_phap_luat/models/dashboard_stats.dart';
import 'package:tra_cuu_phap_luat/models/document.dart';
import 'package:tra_cuu_phap_luat/models/domain.dart';
import 'package:tra_cuu_phap_luat/models/health.dart';
import 'package:tra_cuu_phap_luat/models/search_result.dart';

void main() {
  group('HealthStatus.fromJson', () {
    test('parses valid health payload', () {
      final health = HealthStatus.fromJson({
        'status': 'ok',
        'documents': 123,
        'articles': 4567,
        'llm_provider': 'gemini',
      });

      expect(health.isOk, isTrue);
      expect(health.documents, 123);
      expect(health.articles, 4567);
      expect(health.llmProvider, 'gemini');
    });

    test('handles null and malformed fields gracefully', () {
      final health = HealthStatus.fromJson({
        'status': null,
        'documents': '42',
        'articles': null,
        'llm_provider': null,
      });

      expect(health.isOk, isFalse);
      expect(health.documents, 42);
      expect(health.articles, 0);
      expect(health.llmProvider, '');
    });
  });

  group('LegalDomain.fromJson', () {
    test('parses API payload and falls back to static metadata when missing', () {
      final full = LegalDomain.fromJson({
        'id': 'giao_thong',
        'name': 'Luật giao thông',
        'icon': '🚗',
        'document_count': 3,
      });
      expect(full.id, 'giao_thong');
      expect(full.name, 'Luật giao thông');
      expect(full.icon, '🚗');
      expect(full.documentCount, 3);

      final sparse = LegalDomain.fromJson({
        'id': 'an_ninh_mang',
        'name': null,
        'icon': '',
        'document_count': null,
      });
      expect(sparse.id, 'an_ninh_mang');
      expect(sparse.name, 'An ninh mạng');
      expect(sparse.icon, '🛡️');
      expect(sparse.documentCount, 0);
    });

    test('kFallbackDomains contains all 10 required domain ids', () {
      expect(kFallbackDomains.length, 10);
      final ids = kFallbackDomains.map((d) => d.id).toSet();
      expect(
        ids,
        containsAll({
          'giao_thong',
          'dat_dai_nha_o',
          'hinh_su',
          'dan_su',
          'lao_dong',
          'hon_nhan_gia_dinh',
          'thue_kinh_doanh',
          'doanh_nghiep',
          'xu_phat_hanh_chinh',
          'an_ninh_mang',
        }),
      );
    });
  });

  group('Citation & ChatResponse.fromJson', () {
    test('parses complete chat response and filters out verified: false', () {
      final resp = ChatResponse.fromJson({
        'answer_id': 'a1b2c3',
        'status': 'answered',
        'summary':
            'Theo điểm c khoản 7 Điều 7 Nghị định 168/2024/NĐ-CP ... [1] và [2].',
        'citations': [
          {
            'index': 2,
            'article_id': 'nd-168-2024-d8',
            'document_id': 'nd-168-2024',
            'document_number': '168/2024/NĐ-CP',
            'document_title': 'Nghị định xử phạt giao thông',
            'document_type': 'Nghị định',
            'issued_date': '2024-12-26',
            'location': 'Điều 8',
            'path': ['Chương II', 'Điều 8'],
            'quote': 'Trích dẫn giả mạo không nên hiện',
            'verified': false,
            'source_url': 'https://vanban.chinhphu.vn/?docid=212345',
          },
          {
            'index': 1,
            'article_id': 'nd-168-2024-d7',
            'document_id': 'nd-168-2024',
            'document_number': '168/2024/NĐ-CP',
            'document_title':
                'Nghị định quy định xử phạt vi phạm hành chính về trật tự, an toàn giao thông',
            'document_type': 'Nghị định',
            'issued_date': '2024-12-26',
            'location': 'Điểm c Khoản 7 Điều 7',
            'path': [
              'Chương II. HÀNH VI VI PHẠM',
              'Mục 1',
              'Điều 7. Xử phạt người điều khiển xe mô tô',
            ],
            'quote': 'c) Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;',
            'verified': true,
            'source_url': 'https://vanban.chinhphu.vn/?pageid=27160&docid=212345',
            'pdf_url':
                'https://datafiles.chinhphu.vn/cpp/files/vbpq/2024/12/168-nd.signed.pdf',
            'effect_note': 'Còn hiệu lực theo danh mục ngày 2026-12-01',
          },
        ],
        'related_articles': [
          {
            'article_id': 'nd-168-2024-d6',
            'document_number': '168/2024/NĐ-CP',
            'location': 'Điều 6',
            'title': 'Xử phạt người điều khiển xe ô tô',
          },
        ],
        'warnings': ['Văn bản đang được rà soát hiệu lực.'],
        'disclaimer': 'Thông tin chỉ mang tính tra cứu.',
      });

      expect(resp.answerId, 'a1b2c3');
      expect(resp.status, AnswerStatus.answered);
      expect(resp.citations.length, 2);
      expect(resp.verifiedCitations.length, 1);
      expect(resp.verifiedCitations.first.index, 1);
      expect(
        resp.verifiedCitations.first.documentHeading,
        'Nghị định 168/2024/NĐ-CP',
      );
      expect(resp.citationByIndex(1), isNotNull);
      expect(resp.citationByIndex(2), isNull);
      expect(resp.relatedArticles.length, 1);
      expect(resp.warnings, ['Văn bản đang được rà soát hiệu lực.']);
    });

    test('defaults verified to false when missing or null', () {
      final c1 = Citation.fromJson({
        'index': 1,
        'article_id': 'a1',
        'quote': 'Nội dung trích dẫn',
      });
      final c2 = Citation.fromJson({
        'index': 2,
        'article_id': 'a2',
        'quote': '   ',
        'verified': true,
      });

      expect(c1.verified, isFalse);
      expect(c1.isDisplayable, isFalse);
      expect(c2.verified, isTrue);
      expect(c2.isDisplayable, isFalse);
    });

    test('parses no_basis and error statuses and default disclaimer', () {
      final noBasis = ChatResponse.fromJson({
        'status': 'no_basis',
        'summary': null,
        'citations': null,
        'disclaimer': '',
      });
      expect(noBasis.status, AnswerStatus.noBasis);
      expect(noBasis.verifiedCitations, isEmpty);
      expect(noBasis.disclaimer, ChatResponse.defaultDisclaimer);

      final unknown = ChatResponse.fromJson({'status': 'unexpected'});
      expect(unknown.status, AnswerStatus.error);
    });

    test('ChatResponse round-trips through toJson/fromJson', () {
      const original = ChatResponse(
        answerId: 'id-1',
        status: AnswerStatus.answered,
        summary: 'Tóm tắt [1]',
        citations: [
          Citation(
            index: 1,
            articleId: 'art-1',
            documentNumber: '168/2024/NĐ-CP',
            location: 'Điều 7',
            quote: 'Nguyên văn điều 7',
            verified: true,
          ),
        ],
      );
      final roundTrip = ChatResponse.fromJson(original.toJson());
      expect(roundTrip.answerId, original.answerId);
      expect(roundTrip.status, AnswerStatus.answered);
      expect(roundTrip.verifiedCitations.length, 1);
      expect(roundTrip.verifiedCitations.first.quote, 'Nguyên văn điều 7');
    });
  });

  group('LegalDocument & TocNode.fromJson', () {
    test('parses document metadata and nested hierarchical TOC', () {
      final doc = LegalDocument.fromJson({
        'id': 'nd-168-2024',
        'number': '168/2024/NĐ-CP',
        'title': 'Nghị định xử phạt vi phạm giao thông',
        'type': 'Nghị định',
        'issuer': 'Chính phủ',
        'issued_date': '2024-12-26',
        'domains': ['giao_thong'],
        'article_count': 54,
        'source_url': 'https://vanban.chinhphu.vn/?docid=212345',
        'pdf_url': 'https://datafiles.chinhphu.vn/168.pdf',
        'effect_note': 'Còn hiệu lực',
        'toc': [
          {
            'type': 'phan',
            'label': 'Phần I',
            'title': 'QUY ĐỊNH CHUNG',
            'children': [
              {
                'type': 'chuong',
                'label': 'Chương I',
                'title': 'ĐIỀU KHOẢN CHUNG',
                'children': [
                  {
                    'type': 'muc',
                    'label': 'Mục 1',
                    'title': 'Phạm vi',
                    'children': [
                      {
                        'type': 'tieu_muc',
                        'label': 'Tiểu mục 1',
                        'title': 'Chi tiết',
                        'children': [
                          {
                            'type': 'dieu',
                            'article_id': 'nd-168-2024-d1',
                            'label': 'Điều 1',
                            'title': 'Phạm vi điều chỉnh',
                          },
                        ],
                      },
                    ],
                  },
                ],
              },
            ],
          },
          {
            'type': 'dieu',
            'article_id': 'nd-168-2024-d2',
            'label': 'Điều 2',
            'title': 'Đối tượng áp dụng',
          },
        ],
      });

      expect(doc.heading, 'Nghị định 168/2024/NĐ-CP');
      expect(doc.preferredUrl, 'https://vanban.chinhphu.vn/?docid=212345');
      expect(doc.toc.length, 2);
      expect(doc.toc[0].type, TocType.phan);
      expect(doc.toc[0].articleCount, 1);
      expect(doc.toc[1].isArticle, isTrue);
      expect(doc.toc[1].articleId, 'nd-168-2024-d2');
    });

    test('handles empty/null document fields safely', () {
      final doc = LegalDocument.fromJson({
        'id': 'doc-empty',
        'title': 'Văn bản không có số hiệu',
        'domains': null,
        'toc': null,
      });

      expect(doc.id, 'doc-empty');
      expect(doc.heading, 'Văn bản không có số hiệu');
      expect(doc.domains, isEmpty);
      expect(doc.toc, isEmpty);
      expect(doc.preferredUrl, isNull);
    });
  });

  group('Article, Clause & LegalPoint.fromJson', () {
    test('parses article with clauses, points, prev/next links', () {
      final article = Article.fromJson({
        'id': 'nd-168-2024-d7',
        'document_id': 'nd-168-2024',
        'document_number': '168/2024/NĐ-CP',
        'document_title': 'Nghị định xử phạt giao thông',
        'path': ['Chương II', 'Mục 1'],
        'number': '7',
        'title': 'Xử phạt người điều khiển xe mô tô',
        'content':
            'Điều 7. Xử phạt người điều khiển xe mô tô\n1. Phạt tiền...\na) Không chấp hành...',
        'clauses': [
          {
            'number': '1',
            'text': 'Phạt tiền từ 4.000.000 đồng đến 6.000.000 đồng:',
            'points': [
              {
                'letter': 'a',
                'text': 'Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;',
              },
            ],
          },
        ],
        'source_url': null,
        'pdf_url': 'https://datafiles.chinhphu.vn/168.pdf',
        'prev_article_id': 'nd-168-2024-d6',
        'next_article_id': 'nd-168-2024-d8',
      });

      expect(article.heading, 'Điều 7. Xử phạt người điều khiển xe mô tô');
      expect(article.clauses.length, 1);
      expect(article.clauses.first.points.length, 1);
      expect(article.clauses.first.points.first.letter, 'a');
      expect(article.preferredUrl, 'https://datafiles.chinhphu.vn/168.pdf');
      expect(article.prevArticleId, 'nd-168-2024-d6');
      expect(article.nextArticleId, 'nd-168-2024-d8');
    });

    test('does not duplicate Điều prefix and builds fallback verbatimText', () {
      final article = Article.fromJson({
        'id': 'art-2',
        'number': '2',
        'title': 'Điều 2. Đối tượng áp dụng',
        'content': '',
        'clauses': [
          {
            'number': '1',
            'text': 'Áp dụng đối với mọi tổ chức, cá nhân.',
            'points': [
              {'letter': 'a', 'text': 'Công dân Việt Nam;'},
            ],
          },
        ],
      });

      expect(article.heading, 'Điều 2. Đối tượng áp dụng');
      expect(article.verbatimText, contains('1. Áp dụng đối với mọi tổ chức'));
      expect(article.verbatimText, contains('a) Công dân Việt Nam;'));
    });
  });

  group('SearchResult & ChatMessage.fromJson', () {
    test('parses search result including numeric string score', () {
      final r = SearchResult.fromJson({
        'article_id': 'nd-168-2024-d7',
        'document_id': 'nd-168-2024',
        'document_number': '168/2024/NĐ-CP',
        'document_title': 'Nghị định giao thông',
        'location': 'Điều 7',
        'article_title': 'Điều 7. Xử phạt xe mô tô',
        'snippet': '...vượt đèn đỏ bị phạt tiền...',
        'score': '0.83',
      });

      expect(r.articleId, 'nd-168-2024-d7');
      expect(r.score, closeTo(0.83, 0.001));
    });

    test('parses ChatMessage and omits no_basis from historyContent', () {
      final msg = ChatMessage.fromJson({
        'id': 'm1',
        'role': 'assistant',
        'text': '',
        'created_at': '2026-12-15T07:00:00Z',
        'response': {
          'status': 'no_basis',
          'summary': 'Không nên đưa vào history',
        },
      });

      expect(msg.isUser, isFalse);
      expect(msg.historyContent, '');
    });
  });

  group('DashboardStats & QaAuditLog.fromJson', () {
    test('parses complete GET /api/stats payload accurately', () {
      final stats = DashboardStats.fromJson({
        'totals': {
          'documents': 26,
          'sections': 142,
          'articles': 2345,
          'units': 12480,
          'embedded_units': 12000,
          'amended_docs': 4,
          'latest_issued_date': '2024-12-26',
          'qa_total': 16,
          'qa_answered': 14,
          'qa_no_basis': 2,
        },
        'domains': [
          {
            'id': 'giao_thong',
            'name': 'Luật giao thông',
            'icon': '🚗',
            'documents': 3,
            'articles': 210,
            'units': 1450,
          },
          {
            'id': 'an_ninh_mang',
            'name': null,
            'icon': '',
            'documents': '2',
            'articles': 85,
            'units': 410,
          },
        ],
        'recent_qa': [
          {
            'answer_id': 'qa0011223344',
            'created_at': '2026-12-15T10:30:00+00:00',
            'question': 'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu?',
            'domain': 'giao_thong',
            'status': 'answered',
            'retrieved_count': 6,
            'rejected_count': 0,
          },
          {
            'answer_id': 'qa9988776655',
            'created_at': null,
            'question': 'Quy định về tàu vũ trụ cá nhân?',
            'domain': null,
            'status': 'no_basis',
            'retrieved_count': 0,
            'rejected_count': 1,
          },
        ],
        'llm_provider': 'extractive',
        'source': 'congbao.chinhphu.vn',
      });

      expect(stats.totals.documents, 26);
      expect(stats.totals.sections, 142);
      expect(stats.totals.articles, 2345);
      expect(stats.totals.units, 12480);
      expect(stats.totals.embeddedUnits, 12000);
      expect(stats.totals.amendedDocs, 4);
      expect(stats.totals.latestIssuedDate, '2024-12-26');
      expect(stats.totals.qaTotal, 16);
      expect(stats.totals.qaAnswered, 14);
      expect(stats.totals.qaNoBasis, 2);
      expect(stats.totals.embeddingCoverage, closeTo(12000 / 12480, 0.0001));
      expect(stats.totals.verifiedAnswerRate, closeTo(14 / 16, 0.0001));

      expect(stats.domains.length, 2);
      expect(stats.domains[0].id, 'giao_thong');
      expect(stats.domains[0].toLegalDomain().documentCount, 3);
      expect(stats.domains[1].name, 'An ninh mạng');
      expect(stats.domains[1].documents, 2);

      expect(stats.recentQa.length, 2);
      expect(stats.recentQa[0].answerId, 'qa0011223344');
      expect(stats.recentQa[0].isAnswered, isTrue);
      expect(stats.recentQa[0].retrievedCount, 6);
      expect(stats.recentQa[1].isNoBasis, isTrue);
      expect(stats.recentQa[1].rejectedCount, 1);

      expect(stats.llmProvider, 'extractive');
      expect(stats.source, 'congbao.chinhphu.vn');

      final roundTrip = DashboardStats.fromJson(stats.toJson());
      expect(roundTrip.totals.articles, 2345);
      expect(roundTrip.recentQa.first.answerId, 'qa0011223344');
    });

    test('handles empty/null stats fields and builds 10-domain fallback', () {
      final empty = DashboardStats.fromJson({
        'totals': null,
        'domains': null,
        'recent_qa': null,
        'llm_provider': null,
        'source': '',
      });

      expect(empty.totals.documents, 0);
      expect(empty.totals.embeddingCoverage, 0.0);
      expect(empty.domains, isEmpty);
      expect(empty.recentQa, isEmpty);
      expect(empty.source, 'congbao.chinhphu.vn');

      final fallback = DashboardStats.fallback();
      expect(fallback.domains.length, 10);
      expect(fallback.totals.documents, 0);
    });

    test('parses QaAuditLog & RetrievedUnitProvenance safely', () {
      final log = QaAuditLog.fromJson({
        'answer_id': 'qa0011223344',
        'created_at': '2026-12-15T10:30:00+00:00',
        'question': 'Vượt đèn đỏ bị phạt bao nhiêu?',
        'domain': 'giao_thong',
        'status': 'answered',
        'retrieved_count': 2,
        'retrieved_units': [
          {
            'unit_id': 'nd-168-2024-d7-k7-dc',
            'location': 'Điểm c Khoản 7 Điều 7',
            'document_number': '168/2024/NĐ-CP',
            'source_name': 'Công báo Chính phủ',
            'source_url': 'https://congbao.chinhphu.vn/noi-dung-van-ban-so-168',
            'file_sha256':
                '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
            'fetched_at': '2026-12-01T08:00:00+00:00',
          },
        ],
        'rejected': [
          {'reason': 'unverified_number', 'unit_id': 'bad-unit'},
        ],
      });

      expect(log.answerId, 'qa0011223344');
      expect(log.isAnswered, isTrue);
      expect(log.retrievedCount, 2);
      expect(log.rejectedCount, 1);
      expect(log.retrievedUnits.length, 1);
      final unit = log.retrievedUnits.first;
      expect(unit.unitId, 'nd-168-2024-d7-k7-dc');
      expect(unit.documentNumber, '168/2024/NĐ-CP');
      expect(unit.shortSha256, '9f86d081884c…f00a08');
      expect(unit.sourceUrl, contains('congbao.chinhphu.vn'));

      final sparse = QaAuditLog.fromJson({
        'answer_id': 'empty-log',
        'status': 'no_basis',
        'retrieved_units': null,
        'rejected': ['no_retrieval_hit'],
      });
      expect(sparse.isNoBasis, isTrue);
      expect(sparse.retrievedCount, 0);
      expect(sparse.rejectedCount, 1);
      expect(sparse.rejected.first['reason'], 'no_retrieval_hit');
    });
  });
}
