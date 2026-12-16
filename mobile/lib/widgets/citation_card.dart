import 'package:material_ui/material_ui.dart';

import '../models/chat.dart';
import '../theme/app_theme.dart';
import '../utils/url_helper.dart';

/// Thẻ hiển thị một trích dẫn nguyên văn đã được đối chiếu từ CSDL chính thức.
class CitationCard extends StatelessWidget {
  final Citation citation;
  final bool highlighted;
  final VoidCallback? onOpenArticle;
  final VoidCallback? onOpenSource;
  final VoidCallback? onOpenPdf;

  const CitationCard({
    super.key,
    required this.citation,
    this.highlighted = false,
    this.onOpenArticle,
    this.onOpenSource,
    this.onOpenPdf,
  });

  @override
  Widget build(BuildContext context) {
    // Tuyệt đối không hiển thị trích dẫn chưa xác minh nguyên văn.
    if (!citation.isDisplayable) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final issuedFormatted = formatVietnameseDate(citation.issuedDate);
    final hasSeparatePdf = citation.sourceUrl != null &&
        citation.pdfUrl != null &&
        citation.sourceUrl != citation.pdfUrl;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: highlighted
            ? scheme.secondaryContainer.withValues(alpha: 0.35)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted ? legal.goldAccent : scheme.outlineVariant,
          width: highlighted ? 1.8 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hàng đầu: [n] + Vị trí điều khoản + Nhãn đã đối chiếu nguyên văn
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '[${citation.index}]',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    citation.location.isNotEmpty
                        ? citation.location
                        : 'Trích dẫn ${citation.index}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Nhãn xanh xác minh nguyên văn
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: legal.verifiedBackground,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: legal.verifiedBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: legal.verifiedForeground,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '✓ Đã đối chiếu nguyên văn',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: legal.verifiedForeground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (highlighted)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Đang đối chiếu',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Thông tin văn bản: loại + số hiệu + ngày ban hành + tên văn bản
            if (citation.documentHeading.isNotEmpty ||
                issuedFormatted.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (citation.documentHeading.isNotEmpty)
                    Text(
                      citation.documentHeading,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  if (issuedFormatted.isNotEmpty)
                    Text(
                      '• Ban hành: $issuedFormatted',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            if (citation.documentTitle.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                citation.documentTitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.85),
                  height: 1.4,
                ),
              ),
            ],

            // Đường dẫn phân cấp (breadcrumb)
            if (citation.path.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.account_tree_outlined,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      citation.path.join(' › '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 10),

            // Khối trích dẫn nguyên văn có viền trái nổi bật
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: legal.quoteBackground,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(10),
                  bottomRight: Radius.circular(10),
                ),
                border: Border(
                  left: BorderSide(color: legal.quoteBorder, width: 3.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Trích dẫn nguyên văn',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    citation.quote,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),

            // Ghi chú tình trạng hiệu lực
            if (citation.effectNote != null &&
                citation.effectNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: legal.goldAccent,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      citation.effectNote!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),

            // Nút thao tác: Xem toàn văn Điều / Mở văn bản gốc
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (citation.articleId.isNotEmpty)
                  FilledButton.tonalIcon(
                    onPressed: onOpenArticle,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.article_outlined, size: 17),
                    label: const Text('Xem toàn văn Điều'),
                  ),
                if (citation.preferredUrl != null)
                  OutlinedButton.icon(
                    onPressed: onOpenSource ??
                        () => openExternalUrl(context, citation.preferredUrl),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Mở văn bản gốc'),
                  ),
                if (hasSeparatePdf)
                  TextButton.icon(
                    onPressed: onOpenPdf ??
                        () => openExternalUrl(context, citation.pdfUrl),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text('PDF gốc'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
