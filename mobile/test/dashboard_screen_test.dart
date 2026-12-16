import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tra_cuu_phap_luat/screens/dashboard_screen.dart';
import 'package:tra_cuu_phap_luat/services/api_client.dart';
import 'package:tra_cuu_phap_luat/state/domains_provider.dart';
import 'package:tra_cuu_phap_luat/state/settings_provider.dart';
import 'package:tra_cuu_phap_luat/theme/app_theme.dart';

Map<String, dynamic> _sampleStatsPayload() => {
      'totals': {
        'documents': 26,
        'sections': 142,
        'articles': 2345,
        'units': 12480,
        'embedded_units': 12480,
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
          'id': 'dat_dai_nha_o',
          'name': 'Luật đất đai, nhà ở',
          'icon': '🏠',
          'documents': 4,
          'articles': 420,
          'units': 2300,
        },
        {
          'id': 'hinh_su',
          'name': 'Luật hình sự',
          'icon': '⚖️',
          'documents': 2,
          'articles': 426,
          'units': 1980,
        },
        {
          'id': 'dan_su',
          'name': 'Luật dân sự',
          'icon': '📑',
          'documents': 2,
          'articles': 689,
          'units': 2800,
        },
        {
          'id': 'lao_dong',
          'name': 'Luật lao động',
          'icon': '💼',
          'documents': 3,
          'articles': 220,
          'units': 1100,
        },
        {
          'id': 'hon_nhan_gia_dinh',
          'name': 'Luật hôn nhân và gia đình',
          'icon': '👨‍👩‍👧',
          'documents': 2,
          'articles': 133,
          'units': 540,
        },
        {
          'id': 'thue_kinh_doanh',
          'name': 'Thuế và kinh doanh',
          'icon': '💰',
          'documents': 3,
          'articles': 155,
          'units': 720,
        },
        {
          'id': 'doanh_nghiep',
          'name': 'Luật doanh nghiệp',
          'icon': '🏢',
          'documents': 2,
          'articles': 218,
          'units': 920,
        },
        {
          'id': 'xu_phat_hanh_chinh',
          'name': 'Xử phạt vi phạm hành chính',
          'icon': '📋',
          'documents': 3,
          'articles': 143,
          'units': 490,
        },
        {
          'id': 'an_ninh_mang',
          'name': 'An ninh mạng và lừa đảo trực tuyến',
          'icon': '🔐',
          'documents': 2,
          'articles': 76,
          'units': 180,
        },
      ],
      'recent_qa': [
        {
          'answer_id': 'ans123456789',
          'created_at': '2026-12-15T10:30:00+00:00',
          'question': 'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu tiền?',
          'domain': 'giao_thong',
          'status': 'answered',
          'retrieved_count': 6,
          'rejected_count': 0,
        },
      ],
      'llm_provider': 'extractive',
      'source': 'congbao.chinhphu.vn',
    };

Map<String, dynamic> _sampleQaLogPayload() => {
      'answer_id': 'ans123456789',
      'created_at': '2026-12-15T10:30:00+00:00',
      'question': 'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu tiền?',
      'domain': 'giao_thong',
      'status': 'answered',
      'retrieved_count': 6,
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
      'rejected': [],
    };

Future<Widget> _buildTestHost({
  required LegalApiClient client,
  required ValueChanged<String> onAskQuestion,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsProvider(prefs: prefs);
  final domains = DomainsProvider(client);

  return MultiProvider(
    providers: [
      Provider<LegalApiClient>.value(value: client),
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ChangeNotifierProvider<DomainsProvider>.value(value: domains),
    ],
    child: Consumer<SettingsProvider>(
      builder: (_, s, _) => MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: s.themeMode,
        home: DashboardScreen(onAskQuestion: onAskQuestion),
      ),
    ),
  );
}

void main() {
  group('DashboardScreen widget tests', () {
    testWidgets(
      'renders brand crest, live status pill, hero quick-ask, 2x2 KPI grid, 10 Material-icon domains, and audit bottom sheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final askedQuestions = <String>[];
        final mockClient = LegalApiClient(
          baseUrl: 'http://localhost:8000',
          httpClient: MockClient((req) async {
            final headers = {
              'content-type': 'application/json; charset=utf-8',
            };
            if (req.url.path == '/api/stats') {
              return http.Response.bytes(
                utf8.encode(jsonEncode(_sampleStatsPayload())),
                200,
                headers: headers,
              );
            }
            if (req.url.path == '/api/qa-logs/ans123456789') {
              return http.Response.bytes(
                utf8.encode(jsonEncode(_sampleQaLogPayload())),
                200,
                headers: headers,
              );
            }
            if (req.url.path == '/api/documents') {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode([
                    {
                      'id': 'nd-168-2024',
                      'number': '168/2024/NĐ-CP',
                      'title': 'Nghị định xử phạt vi phạm hành chính giao thông',
                      'type': 'Nghị định',
                      'issuer': 'Chính phủ',
                      'issued_date': '2024-12-26',
                      'domains': ['giao_thong'],
                      'article_count': 54,
                    },
                  ]),
                ),
                200,
                headers: headers,
              );
            }
            return http.Response('{}', 200, headers: headers);
          }),
        );

        await tester.pumpWidget(
          await _buildTestHost(
            client: mockClient,
            onAskQuestion: askedQuestions.add,
          ),
        );
        await tester.pumpAndSettle();

        // Compact top bar: brand crest + live status pill
        expect(find.text('Tra Pháp Luật'), findsOneWidget);
        expect(find.text('Nguyên Văn Từ Công Báo Chính Phủ'), findsOneWidget);
        expect(find.text('Trực tuyến'), findsOneWidget);

        // Hero Quick-Ask card
        expect(
          find.text('Hỏi luật như hỏi một người bạn hiểu luật.'),
          findsOneWidget,
        );
        expect(find.text('Vượt đèn đỏ xe máy'), findsOneWidget);
        expect(find.text('Chậm trả lương'), findsOneWidget);
        expect(find.text('Điều kiện cấp sổ đỏ'), findsOneWidget);

        // 2x2 KPI Metric Grid
        expect(find.text('Văn bản chính thống'), findsOneWidget);
        expect(find.text('26'), findsOneWidget);
        expect(find.text('Điều luật nguyên văn'), findsOneWidget);
        expect(find.text('2.345'), findsOneWidget);
        expect(find.text('Khoản/Điểm đối chiếu'), findsOneWidget);
        expect(find.text('12.480'), findsOneWidget);
        expect(find.text('Truy vấn đã kiểm chứng'), findsOneWidget);
        expect(find.text('14'), findsOneWidget);
        expect(find.text('Xác thực'), findsOneWidget);

        // Submit via Quick-Ask bar
        await tester.enterText(
          find.byKey(const Key('dashboard_quick_ask_input')),
          'Không đội mũ bảo hiểm bị phạt bao nhiêu?',
        );
        await tester.tap(find.byKey(const Key('dashboard_quick_ask_submit')));
        await tester.pump();
        expect(
          askedQuestions.last,
          'Không đội mũ bảo hiểm bị phạt bao nhiêu?',
        );

        // Tap quick situation chip
        await tester.tap(find.text('Chậm trả lương'));
        await tester.pump();
        expect(
          askedQuestions.last,
          'Công ty chậm trả lương thì người lao động có quyền gì?',
        );

        // Scroll to 10 Lĩnh vực Pháp luật & verify Material Icons
        await tester.scrollUntilVisible(
          find.byKey(const Key('dashboard_domain_an_ninh_mang')),
          260,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byIcon(Icons.security_outlined), findsOneWidget);
        expect(find.byIcon(Icons.policy_outlined), findsOneWidget);
        expect(find.byIcon(Icons.business_outlined), findsOneWidget);
        expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);

        // Scroll to recent QA feed and tap row to open real GET /api/qa-logs/{answerId} bottom sheet
        final qaCard = find.byKey(const Key('recent_qa_ans123456789'));
        await tester.scrollUntilVisible(
          qaCard,
          260,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(qaCard);
        await tester.pumpAndSettle();
        expect(
          find.text('Đi xe máy vượt đèn đỏ bị phạt bao nhiêu tiền?'),
          findsOneWidget,
        );

        await tester.tap(qaCard);
        await tester.pumpAndSettle();

        expect(find.text('Hồ sơ kiểm chứng nguyên văn'), findsOneWidget);
        expect(find.text('6 đơn vị'), findsWidgets);
        expect(find.text('0 mục'), findsOneWidget);
        expect(find.text('unit_id: nd-168-2024-d7-k7-dc'), findsOneWidget);
        expect(
          find.text(
            '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08',
          ),
          findsOneWidget,
        );
        expect(find.text('Công báo gốc'), findsOneWidget);

        // Dismiss bottom sheet, scroll back to domain and tap to open DocumentListScreen
        Navigator.of(tester.element(find.text('Hồ sơ kiểm chứng nguyên văn')))
            .pop();
        await tester.pumpAndSettle();

        final trafficCard = find.byKey(const Key('dashboard_domain_giao_thong'));
        await tester.scrollUntilVisible(
          trafficCard,
          -260,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(trafficCard);
        await tester.pumpAndSettle();
        expect(find.text('3 VB · 210 điều'), findsOneWidget);
        expect(find.text('1.450 khoản/điểm'), findsOneWidget);

        await tester.tap(trafficCard);
        await tester.pumpAndSettle();
        expect(find.text('168/2024/NĐ-CP'), findsOneWidget);
      },
    );

    testWidgets(
      'renders graceful offline fallback state when GET /api/stats fails',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = LegalApiClient(
          baseUrl: 'http://localhost:8000',
          httpClient: MockClient((req) async {
            return http.Response(
              jsonEncode({'detail': 'Máy chủ đang bảo trì'}),
              503,
            );
          }),
        );

        await tester.pumpWidget(
          await _buildTestHost(
            client: mockClient,
            onAskQuestion: (_) {},
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ngoại tuyến'), findsOneWidget);
        expect(
          find.text('Chế độ ngoại tuyến · Chưa đồng bộ máy chủ'),
          findsOneWidget,
        );
        expect(find.text('Thử lại'), findsOneWidget);
        expect(find.text('Hỏi luật như hỏi một người bạn hiểu luật.'), findsOneWidget);

        // Fallback 10 domains still accessible
        await tester.scrollUntilVisible(
          find.byKey(const Key('dashboard_domain_giao_thong')),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byIcon(Icons.directions_car_outlined), findsWidgets);
      },
    );
  });
}
