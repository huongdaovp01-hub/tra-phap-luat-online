import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tra_cuu_phap_luat/models/chat.dart';
import 'package:tra_cuu_phap_luat/theme/app_theme.dart';
import 'package:tra_cuu_phap_luat/widgets/answer_card.dart';
import 'package:tra_cuu_phap_luat/widgets/citation_card.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

void main() {
  const verifiedCitation = Citation(
    index: 1,
    articleId: 'nd-168-2024-d7',
    documentId: 'nd-168-2024',
    documentNumber: '168/2024/NĐ-CP',
    documentTitle:
        'Nghị định quy định xử phạt vi phạm hành chính về trật tự, an toàn giao thông',
    documentType: 'Nghị định',
    issuedDate: '2024-12-26',
    location: 'Điểm c Khoản 7 Điều 7',
    path: ['Chương II. HÀNH VI VI PHẠM', 'Mục 1', 'Điều 7'],
    quote: 'c) Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;',
    verified: true,
    sourceUrl: 'https://vanban.chinhphu.vn/?pageid=27160&docid=212345',
    pdfUrl: 'https://datafiles.chinhphu.vn/cpp/files/vbpq/2024/12/168-nd.pdf',
    effectNote: 'Còn hiệu lực theo danh mục ngày 2026-12-01',
  );

  const unverifiedCitation = Citation(
    index: 2,
    articleId: 'fake-article',
    documentNumber: '999/2099/NĐ-CP',
    documentType: 'Nghị định',
    location: 'Điều 99',
    quote: 'Nội dung bịa đặt chưa qua kiểm định nguyên văn',
    verified: false,
  );

  group('CitationCard widget tests', () {
    testWidgets('shows verified badge, exact verbatim quote, metadata and actions',
        (tester) async {
      var openedArticle = false;
      var openedSource = false;

      await tester.pumpWidget(
        _wrap(
          CitationCard(
            citation: verifiedCitation,
            onOpenArticle: () => openedArticle = true,
            onOpenSource: () => openedSource = true,
          ),
        ),
      );

      expect(find.text('[1]'), findsOneWidget);
      expect(find.text('Điểm c Khoản 7 Điều 7'), findsOneWidget);
      expect(find.text('✓ Đã đối chiếu nguyên văn'), findsOneWidget);
      expect(
        find.text('c) Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;'),
        findsOneWidget,
      );
      expect(find.text('Nghị định 168/2024/NĐ-CP'), findsOneWidget);
      expect(find.text('• Ban hành: 26/12/2024'), findsOneWidget);
      expect(
        find.text('Còn hiệu lực theo danh mục ngày 2026-12-01'),
        findsOneWidget,
      );

      await tester.tap(find.text('Xem toàn văn Điều'));
      await tester.pump();
      expect(openedArticle, isTrue);

      await tester.tap(find.text('Mở văn bản gốc'));
      await tester.pump();
      expect(openedSource, isTrue);
    });

    testWidgets('hides citation completely when verified is false',
        (tester) async {
      await tester.pumpWidget(
        _wrap(const CitationCard(citation: unverifiedCitation)),
      );

      expect(
        find.text('Nội dung bịa đặt chưa qua kiểm định nguyên văn'),
        findsNothing,
      );
      expect(find.text('✓ Đã đối chiếu nguyên văn'), findsNothing);
      expect(find.text('Điều 99'), findsNothing);
    });
  });

  group('AnswerCard widget tests', () {
    testWidgets(
      'displays AI disclaimer header, verified citations only, hides verified:false, and handles [1] tap',
      (tester) async {
        Citation? tappedCitation;
        String? openedArticleId;

        const response = ChatResponse(
          answerId: 'ans-1',
          status: AnswerStatus.answered,
          summary:
              'Người điều khiển xe mô tô vượt đèn đỏ bị xử phạt theo quy định [1] và không dùng [2].',
          citations: [verifiedCitation, unverifiedCitation],
          relatedArticles: [
            RelatedArticle(
              articleId: 'nd-168-2024-d6',
              documentNumber: '168/2024/NĐ-CP',
              location: 'Điều 6',
              title: 'Xử phạt người điều khiển ô tô',
            ),
          ],
          warnings: ['Văn bản có thể đã được sửa đổi bổ sung.'],
          disclaimer:
              'Thông tin chỉ mang tính tra cứu, không thay thế tư vấn pháp lý chính thức.',
        );

        await tester.pumpWidget(
          _wrap(
            AnswerCard(
              response: response,
              onCitationTap: (c) => tappedCitation = c,
              onOpenArticle: (id) => openedArticleId = id,
            ),
          ),
        );

        // Nhãn giải thích AI
        expect(
          find.text('Giải thích của AI – hãy đối chiếu nguyên văn bên dưới'),
          findsOneWidget,
        );

        // Trích dẫn verified == true phải hiển thị với nhãn xanh và nguyên văn
        expect(find.text('Căn cứ pháp lý nguyên văn (1)'), findsOneWidget);
        expect(find.text('✓ Đã đối chiếu nguyên văn'), findsOneWidget);
        expect(
          find.text('c) Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;'),
          findsOneWidget,
        );

        // Trích dẫn verified == false phải bị ẩn hoàn toàn
        expect(
          find.text('Nội dung bịa đặt chưa qua kiểm định nguyên văn'),
          findsNothing,
        );
        expect(find.text('Điều 99'), findsNothing);
        expect(find.byKey(const Key('citation_marker_2')), findsNothing);

        // Cảnh báo & miễn trừ trách nhiệm
        expect(find.text('Lưu ý hiệu lực văn bản'), findsOneWidget);
        expect(
          find.text('Văn bản có thể đã được sửa đổi bổ sung.'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Thông tin chỉ mang tính tra cứu, không thay thế tư vấn pháp lý chính thức.',
          ),
          findsOneWidget,
        );

        // Chạm marker [1] trong summary
        final marker1 = find.byKey(const Key('citation_marker_1'));
        expect(marker1, findsOneWidget);
        await tester.tap(marker1);
        await tester.pumpAndSettle();

        expect(tappedCitation, isNotNull);
        expect(tappedCitation!.index, 1);
        expect(find.text('Đang đối chiếu'), findsOneWidget);

        // Chạm điều luật liên quan
        await tester.tap(find.text('Điều 6 • 168/2024/NĐ-CP'));
        await tester.pump();
        expect(openedArticleId, 'nd-168-2024-d6');
      },
    );

    testWidgets(
      'no_basis status renders refusal notice and never displays made-up summary',
      (tester) async {
        const response = ChatResponse(
          answerId: 'ans-no-basis',
          status: AnswerStatus.noBasis,
          summary: 'Câu trả lời suy đoán tuyệt đối không được hiển thị',
          citations: [unverifiedCitation],
          warnings: ['Chưa có văn bản tương ứng trong CSDL.'],
          disclaimer:
              'Thông tin chỉ mang tính tra cứu, không thay thế tư vấn pháp lý chính thức.',
        );

        await tester.pumpWidget(_wrap(const AnswerCard(response: response)));

        expect(
          find.text(
            'Không tìm thấy căn cứ pháp lý phù hợp trong cơ sở dữ liệu',
          ),
          findsOneWidget,
        );
        expect(
          find.text('Câu trả lời suy đoán tuyệt đối không được hiển thị'),
          findsNothing,
        );
        expect(
          find.text('Giải thích của AI – hãy đối chiếu nguyên văn bên dưới'),
          findsNothing,
        );
        expect(
          find.text('Chưa có văn bản tương ứng trong CSDL.'),
          findsOneWidget,
        );
      },
    );

    test('AnswerCard.formatForCopy includes verified quotes and excludes unverified ones',
        () {
      const response = ChatResponse(
        answerId: 'ans-copy',
        status: AnswerStatus.answered,
        summary: 'Tóm tắt ngắn gọn [1].',
        citations: [verifiedCitation, unverifiedCitation],
      );

      final copied = AnswerCard.formatForCopy(response);
      expect(copied, contains('Tóm tắt ngắn gọn [1].'));
      expect(
        copied,
        contains('c) Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;'),
      );
      expect(
        copied,
        contains('https://vanban.chinhphu.vn/?pageid=27160&docid=212345'),
      );
      expect(
        copied,
        isNot(contains('Nội dung bịa đặt chưa qua kiểm định nguyên văn')),
      );
    });
  });
}
