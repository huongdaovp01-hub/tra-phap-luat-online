import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/chat.dart';
import '../screens/article_screen.dart';
import '../theme/app_theme.dart';
import '../utils/url_helper.dart';
import 'citation_card.dart';

/// Thẻ hiển thị câu trả lời pháp lý từ POST /api/chat.
/// Tuân thủ nguyên tắc chống bịa đặt:
/// - `no_basis`: từ chối rõ ràng, không hiển thị tóm tắt đoán.
/// - `answered`: tách biệt phần giải thích AI và các trích dẫn nguyên văn `verified == true`.
class AnswerCard extends StatefulWidget {
  final ChatResponse response;
  final void Function(String articleId)? onOpenArticle;
  final void Function(String url)? onOpenUrl;
  final void Function(Citation citation)? onCitationTap;
  final VoidCallback? onRetry;

  const AnswerCard({
    super.key,
    required this.response,
    this.onOpenArticle,
    this.onOpenUrl,
    this.onCitationTap,
    this.onRetry,
  });

  /// Tạo văn bản đầy đủ (tóm tắt + nguyên văn trích dẫn + nguồn) để sao chép.
  static String formatForCopy(ChatResponse response) {
    final buffer = StringBuffer();
    if (response.summary.trim().isNotEmpty) {
      buffer.writeln(
        'Giải thích của AI (đối chiếu nguyên văn bên dưới):',
      );
      buffer.writeln(response.summary.trim());
    }

    final verified = response.verifiedCitations;
    if (verified.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('--- CĂN CỨ PHÁP LÝ NGUYÊN VĂN ---');
      for (final c in verified) {
        final header = [
          '[${c.index}]',
          if (c.location.isNotEmpty) c.location,
          if (c.documentHeading.isNotEmpty) '– ${c.documentHeading}',
        ].join(' ');
        buffer.writeln(header);
        if (c.documentTitle.isNotEmpty) {
          buffer.writeln(c.documentTitle);
        }
        buffer.writeln('«${c.quote}»');
        if (c.preferredUrl != null) {
          buffer.writeln('Nguồn: ${c.preferredUrl}');
        }
        buffer.writeln();
      }
    }

    buffer.writeln(response.disclaimer);
    return buffer.toString().trim();
  }

  @override
  State<AnswerCard> createState() => _AnswerCardState();
}

class _AnswerCardState extends State<AnswerCard> {
  final Map<int, GlobalKey> _citationKeys = {};
  int? _highlightedCitationIndex;

  GlobalKey _keyForCitation(int index) {
    return _citationKeys.putIfAbsent(index, GlobalKey.new);
  }

  void _handleCitationMarkerTap(Citation citation) {
    setState(() {
      _highlightedCitationIndex = citation.index;
    });
    widget.onCitationTap?.call(citation);

    final targetContext = _citationKeys[citation.index]?.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: 0.15,
      );
    }
  }

  void _openArticle(String articleId, {String? title}) {
    if (articleId.trim().isEmpty) return;
    if (widget.onOpenArticle != null) {
      widget.onOpenArticle!(articleId);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleScreen(
          articleId: articleId,
          initialTitle: title,
        ),
      ),
    );
  }

  void _openUrl(String? url) {
    if (url == null || url.trim().isEmpty) return;
    if (widget.onOpenUrl != null) {
      widget.onOpenUrl!(url);
      return;
    }
    openExternalUrl(context, url);
  }

  Future<void> _copyAnswer() async {
    final text = AnswerCard.formatForCopy(widget.response);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã sao chép câu trả lời và trích dẫn nguyên văn'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.response.status) {
      case AnswerStatus.noBasis:
        return _buildNoBasisCard(context);
      case AnswerStatus.error:
        return _buildErrorCard(context);
      case AnswerStatus.answered:
        return _buildAnsweredCard(context);
    }
  }

  Widget _buildNoBasisCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final resp = widget.response;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: legal.warningBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: legal.warningBorder, width: 1.3),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.gavel_rounded,
                    color: legal.warningForeground,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Không tìm thấy căn cứ pháp lý phù hợp trong cơ sở dữ liệu',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: legal.warningForeground,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Để đảm bảo chính xác tuyệt đối, hệ thống không đưa ra câu trả lời suy đoán khi chưa có điều luật nguyên văn xác thực. Bạn có thể diễn đạt lại câu hỏi cụ thể hơn, đổi lĩnh vực lọc hoặc tra cứu trực tiếp trong mục Tra cứu / Tìm kiếm.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.85),
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        if (resp.warnings.isNotEmpty) ...[
          const SizedBox(height: 10),
          _buildWarningsBanner(context, resp.warnings),
        ],
        if (resp.relatedArticles.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildRelatedArticles(context, resp.relatedArticles),
        ],
        const SizedBox(height: 10),
        _buildDisclaimerFooter(context, resp.disclaimer),
      ],
    );
  }

  Widget _buildErrorCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final resp = widget.response;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: scheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đã xảy ra lỗi khi xử lý câu hỏi',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (resp.warnings.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final w in resp.warnings)
                  Text(
                    '• $w',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  ),
              ],
              if (widget.onRetry != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Thử lại'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        _buildDisclaimerFooter(context, resp.disclaimer),
      ],
    );
  }

  Widget _buildAnsweredCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final resp = widget.response;
    // Lọc nghiêm ngặt: chỉ hiển thị trích dẫn verified == true.
    final verifiedCitations = resp.verifiedCitations;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cảnh báo hiệu lực / sửa đổi (nếu có)
        if (resp.warnings.isNotEmpty) ...[
          _buildWarningsBanner(context, resp.warnings),
          const SizedBox(height: 10),
        ],

        // Khung giải thích của AI
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: legal.aiHeaderBackground,
                  border: Border(
                    bottom: BorderSide(color: scheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: legal.aiHeaderForeground,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Giải thích của AI – hãy đối chiếu nguyên văn bên dưới',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: legal.aiHeaderForeground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: _buildSummaryWithMarkers(context, resp),
              ),
              Divider(height: 1, color: scheme.outlineVariant),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: _copyAnswer,
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Sao chép câu trả lời'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Danh sách trích dẫn nguyên văn đã xác minh
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(
              Icons.verified_user_outlined,
              size: 18,
              color: legal.verifiedForeground,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Căn cứ pháp lý nguyên văn (${verifiedCitations.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (verifiedCitations.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Text(
              'Không có trích dẫn nào đạt kiểm định nguyên văn để hiển thị.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (var i = 0; i < verifiedCitations.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            KeyedSubtree(
              key: _keyForCitation(verifiedCitations[i].index),
              child: CitationCard(
                citation: verifiedCitations[i],
                highlighted:
                    _highlightedCitationIndex == verifiedCitations[i].index,
                onOpenArticle: verifiedCitations[i].articleId.isNotEmpty
                    ? () => _openArticle(
                          verifiedCitations[i].articleId,
                          title: verifiedCitations[i].location,
                        )
                    : null,
                onOpenSource: verifiedCitations[i].preferredUrl != null
                    ? () => _openUrl(verifiedCitations[i].preferredUrl)
                    : null,
                onOpenPdf: verifiedCitations[i].pdfUrl != null
                    ? () => _openUrl(verifiedCitations[i].pdfUrl)
                    : null,
              ),
            ),
          ],

        // Điều luật liên quan
        if (resp.relatedArticles.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildRelatedArticles(context, resp.relatedArticles),
        ],

        // Miễn trừ trách nhiệm
        const SizedBox(height: 12),
        _buildDisclaimerFooter(context, resp.disclaimer),
      ],
    );
  }

  /// Phân tích chuỗi tóm tắt và biến các ký hiệu `[n]` có trích dẫn xác minh thành nút chạm được.
  Widget _buildSummaryWithMarkers(BuildContext context, ChatResponse resp) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = resp.summary;
    final markerPattern = RegExp(r'\[(\d+)\]');
    final spans = <InlineSpan>[];

    var cursor = 0;
    for (final match in markerPattern.allMatches(summary)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: summary.substring(cursor, match.start)));
      }

      final idx = int.tryParse(match.group(1) ?? '');
      final citation = idx != null ? resp.citationByIndex(idx) : null;

      if (citation != null) {
        final isActive = _highlightedCitationIndex == citation.index;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: isActive ? scheme.primary : scheme.primaryContainer,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  key: Key('citation_marker_${citation.index}'),
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _handleCitationMarkerTap(citation),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    child: Text(
                      '[${citation.index}]',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isActive
                            ? scheme.onPrimary
                            : scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      } else {
        // Không gắn hành động cho số trích dẫn không tồn tại hoặc không qua kiểm định.
        spans.add(
          TextSpan(
            text: match.group(0),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        );
      }

      cursor = match.end;
    }

    if (cursor < summary.length) {
      spans.add(TextSpan(text: summary.substring(cursor)));
    }

    return Text.rich(
      TextSpan(
        style: theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface,
          height: 1.58,
        ),
        children: spans,
      ),
    );
  }

  Widget _buildWarningsBanner(BuildContext context, List<String> warnings) {
    final theme = Theme.of(context);
    final legal = context.legalColors;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: legal.warningBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: legal.warningBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.warning_amber_rounded,
              color: legal.warningForeground,
              size: 20,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lưu ý hiệu lực văn bản',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: legal.warningForeground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                for (final w in warnings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      warnings.length > 1 ? '• $w' : w,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: legal.warningForeground,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelatedArticles(
    BuildContext context,
    List<RelatedArticle> articles,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Điều luật liên quan',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final item in articles)
              ActionChip(
                avatar: Icon(
                  Icons.article_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(
                  _relatedChipLabel(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                tooltip: item.title.isNotEmpty ? item.title : null,
                onPressed: item.articleId.isNotEmpty
                    ? () => _openArticle(
                          item.articleId,
                          title: item.location,
                        )
                    : null,
              ),
          ],
        ),
      ],
    );
  }

  String _relatedChipLabel(RelatedArticle item) {
    final parts = <String>[
      if (item.location.trim().isNotEmpty) item.location.trim(),
      if (item.documentNumber.trim().isNotEmpty) item.documentNumber.trim(),
    ];
    if (parts.isNotEmpty) return parts.join(' • ');
    return item.title.isNotEmpty ? item.title : item.articleId;
  }

  Widget _buildDisclaimerFooter(BuildContext context, String disclaimer) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            Icons.balance_outlined,
            size: 14,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            disclaimer,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
