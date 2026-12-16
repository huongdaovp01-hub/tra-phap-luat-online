import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tra_cuu_phap_luat/main.dart';
import 'package:tra_cuu_phap_luat/services/api_client.dart';

void main() {
  testWidgets(
      'TraCuuPhapLuatApp renders 5 Vietnamese tabs, defaults to Tổng quan, and navigates',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    String? sentQuestion;

    final mockClient = LegalApiClient(
      baseUrl: 'http://localhost:8000',
      httpClient: MockClient((req) async {
        final headers = {'content-type': 'application/json; charset=utf-8'};
        if (req.url.path == '/api/stats') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'totals': {
                  'documents': 26,
                  'sections': 120,
                  'articles': 2345,
                  'units': 12480,
                  'embedded_units': 12480,
                  'amended_docs': 3,
                  'latest_issued_date': '2024-12-26',
                  'qa_total': 5,
                  'qa_answered': 5,
                  'qa_no_basis': 0,
                },
                'domains': [
                  {
                    'id': 'giao_thong',
                    'name': 'Luật giao thông',
                    'icon': '🚗',
                    'documents': 4,
                    'articles': 210,
                    'units': 1450,
                  },
                ],
                'recent_qa': [],
                'llm_provider': 'extractive',
                'source': 'congbao.chinhphu.vn',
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
                  'document_count': 4,
                },
              ]),
            ),
            200,
            headers: headers,
          );
        }
        if (req.url.path == '/api/chat') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          sentQuestion = body['question'] as String?;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'answer_id': 'ans-from-dash',
                'status': 'answered',
                'summary': 'Kết quả đối chiếu cho: ${body['question']} [1].',
                'citations': [
                  {
                    'index': 1,
                    'article_id': 'nd-168-2024-d7',
                    'document_number': '168/2024/NĐ-CP',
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
        return http.Response('{}', 200, headers: headers);
      }),
    );

    await tester.pumpWidget(
      TraCuuPhapLuatApp(prefs: prefs, apiClientOverride: mockClient),
    );
    await tester.pumpAndSettle();

    // 5 tab điều hướng chính (mặc định đang ở tab Tổng quan)
    expect(find.text('Tổng quan'), findsOneWidget);
    expect(find.text('Hỏi đáp'), findsOneWidget);
    expect(find.text('Tra cứu'), findsOneWidget);
    expect(find.text('Tìm kiếm'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Tra Pháp Luật'), findsOneWidget);
    expect(find.text('Văn bản chính thống'), findsOneWidget);

    // Chạm chip tình huống nhanh trên Tổng quan -> nhảy sang tab Hỏi đáp và gửi câu hỏi
    await tester.tap(find.text('Vượt đèn đỏ xe máy'));
    await tester.pumpAndSettle();
    expect(find.text('Tra Pháp Luật'), findsOneWidget);
    expect(sentQuestion, 'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu?');
    expect(
      find.text('c) Không chấp hành hiệu lệnh của đèn tín hiệu;'),
      findsOneWidget,
    );

    // Chuyển sang tab Tra cứu
    await tester.tap(find.text('Tra cứu'));
    await tester.pumpAndSettle();
    expect(find.text('Tra cứu văn bản'), findsOneWidget);
    expect(find.text('4 văn bản'), findsOneWidget);

    // Chuyển sang tab Tìm kiếm
    await tester.tap(find.text('Tìm kiếm'));
    await tester.pumpAndSettle();
    expect(find.text('Tìm kiếm điều luật'), findsOneWidget);

    // Chuyển sang tab Cài đặt
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    expect(find.text('Kiểm tra kết nối'), findsOneWidget);
    expect(find.text('Giới thiệu & Miễn trừ trách nhiệm'), findsOneWidget);

    // Quay lại tab Tổng quan
    await tester.tap(find.text('Tổng quan'));
    await tester.pumpAndSettle();
    expect(find.text('Tra Pháp Luật'), findsOneWidget);
  });
}
