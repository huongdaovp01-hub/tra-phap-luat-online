import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tra_cuu_phap_luat/models/chat.dart';
import 'package:tra_cuu_phap_luat/services/api_client.dart';
import 'package:tra_cuu_phap_luat/state/chat_provider.dart';
import 'package:tra_cuu_phap_luat/state/settings_provider.dart';

void main() {
  group('LegalApiClient', () {
    test('calls all 7 endpoints with UTF-8 decoding and query params', () async {
      final requestedPaths = <String>[];
      final mockHttp = MockClient((req) async {
        requestedPaths.add('${req.method} ${req.url.path}?${req.url.query}');
        final headers = {'content-type': 'application/json; charset=utf-8'};

        if (req.url.path == '/api/health') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'status': 'ok',
                'documents': 15,
                'articles': 900,
                'llm_provider': 'gemini',
              }),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/domains') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {
                  'id': 'giao_thong',
                  'name': 'Luật giao thông',
                  'icon': '🚗',
                  'document_count': 3,
                },
              ]),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/chat') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['question'], 'Vượt đèn đỏ phạt bao nhiêu?');
          expect(body['domain'], 'giao_thong');
          expect((body['history'] as List).length, 1);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'answer_id': 'ans-1',
                'status': 'answered',
                'summary': 'Phạt tiền theo [1].',
                'citations': [
                  {
                    'index': 1,
                    'article_id': 'nd-168-2024-d7',
                    'location': 'Điểm c Khoản 7 Điều 7',
                    'quote': 'c) Không chấp hành hiệu lệnh của đèn tín hiệu;',
                    'verified': true,
                  },
                ],
              }),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/search') {
          expect(req.url.queryParameters['q'], 'đèn đỏ');
          expect(req.url.queryParameters['domain'], 'giao_thong');
          expect(req.url.queryParameters['limit'], '20');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {
                  'article_id': 'nd-168-2024-d7',
                  'document_number': '168/2024/NĐ-CP',
                  'location': 'Điều 7',
                  'snippet': 'Không chấp hành hiệu lệnh đèn đỏ',
                  'score': 0.91,
                },
              ]),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/documents') {
          expect(req.url.queryParameters['domain'], 'giao_thong');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {
                  'id': 'nd-168-2024',
                  'number': '168/2024/NĐ-CP',
                  'title': 'Nghị định giao thông',
                },
              ]),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/documents/nd-168-2024') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'id': 'nd-168-2024',
                'number': '168/2024/NĐ-CP',
                'toc': [
                  {
                    'type': 'dieu',
                    'article_id': 'nd-168-2024-d7',
                    'label': 'Điều 7',
                    'title': 'Xử phạt xe mô tô',
                  },
                ],
              }),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/articles/nd-168-2024-d7') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'id': 'nd-168-2024-d7',
                'number': '7',
                'title': 'Xử phạt người điều khiển xe mô tô',
                'content': 'Điều 7. Nội dung tiếng Việt có dấu.',
              }),
            ),
            200,
            headers: headers,
          );
        }

        return http.Response('Not found', 404);
      });

      final client = LegalApiClient(
        baseUrl: 'http://localhost:8000///',
        httpClient: mockHttp,
      );
      expect(client.baseUrl, 'http://localhost:8000');

      final health = await client.getHealth();
      expect(health.documents, 15);

      final domains = await client.getDomains();
      expect(domains.single.name, 'Luật giao thông');

      final chat = await client.chat(
        question: 'Vượt đèn đỏ phạt bao nhiêu?',
        domain: 'giao_thong',
        history: const [HistoryTurn(role: 'user', content: 'Xin chào')],
      );
      expect(chat.status, AnswerStatus.answered);
      expect(chat.verifiedCitations.single.articleId, 'nd-168-2024-d7');

      final search = await client.search(query: 'đèn đỏ', domain: 'giao_thong');
      expect(search.single.documentNumber, '168/2024/NĐ-CP');

      final docs = await client.getDocuments(domain: 'giao_thong');
      expect(docs.single.id, 'nd-168-2024');

      final detail = await client.getDocumentDetail('nd-168-2024');
      expect(detail.toc.single.isArticle, isTrue);

      final article = await client.getArticle('nd-168-2024-d7');
      expect(article.content, contains('tiếng Việt có dấu'));
      expect(requestedPaths.length, 7);
    });

    test('maps server detail and HTTP errors to Vietnamese ApiException', () async {
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/health') {
          return http.Response.bytes(
            utf8.encode(jsonEncode({'detail': 'Cơ sở dữ liệu đang bảo trì'})),
            503,
          );
        }
        return http.Response('', 404);
      });

      final client = LegalApiClient(
        baseUrl: 'http://localhost:8000',
        httpClient: mockHttp,
      );

      await expectLater(
        client.getHealth(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 503)
              .having((e) => e.message, 'message', 'Cơ sở dữ liệu đang bảo trì'),
        ),
      );

      await expectLater(
        client.getArticle('khong-ton-tai'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', contains('Không tìm thấy')),
        ),
      );
    });

    test('calls GET /api/stats and GET /api/qa-logs/{answer_id} with UTF-8 decoding',
        () async {
      final mockHttp = MockClient((req) async {
        final headers = {'content-type': 'application/json; charset=utf-8'};
        if (req.url.path == '/api/stats') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'totals': {
                  'documents': 26,
                  'sections': 110,
                  'articles': 2345,
                  'units': 12480,
                  'embedded_units': 12480,
                  'amended_docs': 3,
                  'latest_issued_date': '2024-12-26',
                  'qa_total': 10,
                  'qa_answered': 9,
                  'qa_no_basis': 1,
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
                ],
                'recent_qa': [
                  {
                    'answer_id': 'ans-001',
                    'created_at': '2026-12-15T10:30:00+00:00',
                    'question': 'Vượt đèn đỏ phạt bao nhiêu?',
                    'domain': 'giao_thong',
                    'status': 'answered',
                    'retrieved_count': 4,
                    'rejected_count': 0,
                  },
                ],
                'llm_provider': 'extractive',
                'source': 'congbao.chinhphu.vn',
              }),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/qa-logs/ans-001') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'answer_id': 'ans-001',
                'created_at': '2026-12-15T10:30:00+00:00',
                'question': 'Vượt đèn đỏ phạt bao nhiêu?',
                'domain': 'giao_thong',
                'status': 'answered',
                'retrieved_count': 1,
                'retrieved_units': [
                  {
                    'unit_id': 'nd-168-2024-d7-k7-dc',
                    'location': 'Điểm c Khoản 7 Điều 7',
                    'document_number': '168/2024/NĐ-CP',
                    'source_name': 'Công báo Chính phủ',
                    'source_url': 'https://congbao.chinhphu.vn/doc-168',
                    'file_sha256': 'abcdef1234567890abcdef1234567890',
                    'fetched_at': '2026-12-01T08:00:00+00:00',
                  },
                ],
                'rejected': [],
              }),
            ),
            200,
            headers: headers,
          );
        }
        return http.Response(
          jsonEncode({'detail': 'Không tìm thấy vết kiểm chứng'}),
          404,
          headers: headers,
        );
      });

      final client = LegalApiClient(
        baseUrl: 'http://localhost:8000',
        httpClient: mockHttp,
      );

      final stats = await client.getStats();
      expect(stats.totals.documents, 26);
      expect(stats.totals.articles, 2345);
      expect(stats.totals.qaAnswered, 9);
      expect(stats.domains.single.id, 'giao_thong');
      expect(stats.recentQa.single.answerId, 'ans-001');

      final audit = await client.getQaLog('ans-001');
      expect(audit.answerId, 'ans-001');
      expect(audit.isAnswered, isTrue);
      expect(audit.retrievedUnits.single.unitId, 'nd-168-2024-d7-k7-dc');
      expect(
        audit.retrievedUnits.single.fileSha256,
        'abcdef1234567890abcdef1234567890',
      );

      await expectLater(
        client.getQaLog('missing-id'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', contains('vết kiểm chứng')),
        ),
      );
    });
  });

  group('SettingsProvider.resolveDefaultBaseUrl', () {
    test('prefers API_BASE_URL env, then Android 10.0.2.2, else localhost', () {
      expect(
        SettingsProvider.resolveDefaultBaseUrl(
          envOverride: 'https://law.example.vn/',
          isWebOverride: false,
          platformOverride: TargetPlatform.android,
        ),
        'https://law.example.vn',
      );
      expect(
        SettingsProvider.resolveDefaultBaseUrl(
          envOverride: '',
          isWebOverride: false,
          platformOverride: TargetPlatform.android,
        ),
        'http://10.0.2.2:8000',
      );
      expect(
        SettingsProvider.resolveDefaultBaseUrl(
          envOverride: '',
          isWebOverride: false,
          platformOverride: TargetPlatform.iOS,
        ),
        'http://localhost:8000',
      );
      expect(
        SettingsProvider.resolveDefaultBaseUrl(
          envOverride: '',
          isWebOverride: true,
          platformOverride: TargetPlatform.android,
        ),
        'http://localhost:8000',
      );
    });
  });

  group('ChatProvider', () {
    test('persists messages and sends at most 6 recent history turns', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final sentHistoryLengths = <int>[];
      final mockHttp = MockClient((req) async {
        final payload = jsonDecode(req.body) as Map<String, dynamic>;
        final history = payload['history'] as List<dynamic>? ?? [];
        sentHistoryLengths.add(history.length);
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'answer_id': 'a-${sentHistoryLengths.length}',
              'status': 'answered',
              'summary': 'Trả lời cho: ${payload['question']} [1]',
              'citations': [
                {
                  'index': 1,
                  'article_id': 'art-1',
                  'location': 'Điều 1',
                  'quote': 'Nguyên văn điều 1',
                  'verified': true,
                },
              ],
            }),
          ),
          200,
        );
      });

      final client = LegalApiClient(
        baseUrl: 'http://localhost:8000',
        httpClient: mockHttp,
      );
      final provider = ChatProvider(client, prefs: prefs);

      // Gửi 5 câu hỏi liên tiếp -> 10 tin nhắn tổng cộng, history tối đa 6 lượt.
      for (var i = 1; i <= 5; i++) {
        await provider.sendQuestion('Câu hỏi $i');
      }

      expect(provider.messages.length, 10);
      expect(sentHistoryLengths, [0, 2, 4, 6, 6]);

      // Khởi tạo provider mới từ cùng SharedPreferences để kiểm tra khôi phục lịch sử.
      final restored = ChatProvider(client, prefs: prefs);
      expect(restored.messages.length, 10);
      expect(restored.messages.first.text, 'Câu hỏi 1');

      await restored.clearHistory();
      expect(restored.messages, isEmpty);
    });
  });
}
