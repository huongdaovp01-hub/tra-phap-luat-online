import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/article.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../utils/url_helper.dart';
import '../widgets/empty_error_views.dart';
import 'document_detail_screen.dart';

/// Màn hình xem toàn văn một Điều luật (GET /api/articles/{id}).
class ArticleScreen extends StatefulWidget {
  final String articleId;
  final String? initialTitle;

  const ArticleScreen({
    super.key,
    required this.articleId,
    this.initialTitle,
  });

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  final ScrollController _scrollController = ScrollController();

  late String _currentArticleId;
  Article? _article;
  bool _isLoading = true;
  String? _error;
  bool _showRawBlock = false;

  @override
  void initState() {
    super.initState();
    _currentArticleId = widget.articleId;
    _loadArticle(_currentArticleId);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadArticle(String id) async {
    setState(() {
      _currentArticleId = id;
      _isLoading = true;
      _error = null;
      _showRawBlock = false;
    });

    try {
      final client = context.read<LegalApiClient>();
      final loaded = await client.getArticle(id);
      if (!mounted) return;
      setState(() {
        _article = loaded;
        _isLoading = false;
      });
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải nội dung điều luật. Vui lòng thử lại.';
        _isLoading = false;
      });
    }
  }

  Future<void> _copyArticle(Article article) async {
    final buffer = StringBuffer();
    if (article.documentNumber.isNotEmpty) {
      buffer.writeln(article.documentNumber);
    }
    if (article.documentTitle.isNotEmpty) {
      buffer.writeln(article.documentTitle);
    }
    if (article.path.isNotEmpty) {
      buffer.writeln(article.path.join(' › '));
    }
    buffer.writeln();
    buffer.writeln(article.verbatimText);
    if (article.preferredUrl != null) {
      buffer.writeln();
      buffer.writeln('Nguồn chính thức: ${article.preferredUrl}');
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép toàn văn điều luật')),
    );
  }

  void _openDocument(Article article) {
    if (article.documentId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DocumentDetailScreen(documentId: article.documentId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = _article;
    final appBarTitle = article != null
        ? (article.number.isNotEmpty ? 'Điều ${article.number}' : 'Chi tiết điều luật')
        : (widget.initialTitle ?? 'Chi tiết điều luật');

    return Scaffold(
      appBar: AppBar(
        title: Text(appBarTitle),
        actions: [
          if (article != null) ...[
            IconButton(
              tooltip: 'Sao chép toàn văn',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => _copyArticle(article),
            ),
            if (article.preferredUrl != null)
              IconButton(
                tooltip: 'Mở văn bản gốc',
                icon: const Icon(Icons.open_in_new_rounded),
                onPressed: () => openExternalUrl(context, article.preferredUrl),
              ),
          ],
        ],
      ),
      body: _buildBody(context),
      bottomNavigationBar: article != null && !_isLoading
          ? _buildPrevNextBar(context, article)
          : null,
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const LegalLoadingView(
        message: 'Đang tải nguyên văn điều luật...',
      );
    }
    if (_error != null) {
      return LegalErrorView(
        message: _error!,
        onRetry: () => _loadArticle(_currentArticleId),
      );
    }
    final article = _article;
    if (article == null) {
      return const LegalEmptyView(
        icon: Icons.article_outlined,
        title: 'Không tìm thấy nội dung điều luật',
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final hasClauses = article.clauses.isNotEmpty;
    final hasSeparatePdf = article.sourceUrl != null &&
        article.pdfUrl != null &&
        article.sourceUrl != article.pdfUrl;

    return RefreshIndicator(
      onRefresh: () => _loadArticle(_currentArticleId),
      child: SingleChildScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thẻ nguồn văn bản (có thể chạm để xem mục lục văn bản)
            if (article.documentNumber.isNotEmpty ||
                article.documentTitle.isNotEmpty)
              InkWell(
                onTap: article.documentId.isNotEmpty
                    ? () => _openDocument(article)
                    : null,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.menu_book_rounded,
                          size: 20,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (article.documentNumber.isNotEmpty)
                              Text(
                                article.documentNumber,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            if (article.documentTitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                article.documentTitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (article.documentId.isNotEmpty)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                ),
              ),

            // Đường dẫn breadcrumb (Phần / Chương / Mục)
            if (article.path.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.account_tree_outlined,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        article.path.join(' › '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Ghi chú tình trạng hiệu lực
            if (article.effectNote != null &&
                article.effectNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: legal.warningBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: legal.warningBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: legal.warningForeground,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        article.effectNote!,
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

            const SizedBox(height: 16),

            // Nhãn nguyên văn + tiêu đề điều luật
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                  const SizedBox(width: 5),
                  Text(
                    'Nguyên văn từ cơ sở dữ liệu chính thức',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: legal.verifiedForeground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              article.heading,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.35,
                color: scheme.onSurface,
              ),
            ),

            // Nút chuyển chế độ xem Cấu trúc khoản/điểm vs Nguyên văn liền mạch (khi có cả hai)
            if (hasClauses && article.content.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Cấu trúc khoản / điểm'),
                    selected: !_showRawBlock,
                    onSelected: (_) => setState(() => _showRawBlock = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Toàn văn gốc'),
                    selected: _showRawBlock,
                    onSelected: (_) => setState(() => _showRawBlock = true),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 14),

            // Nội dung toàn văn điều luật
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: (hasClauses && !_showRawBlock)
                  ? _buildStructuredClauses(context, article.clauses)
                  : SelectableText(
                      article.verbatimText,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        height: 1.7,
                        color: scheme.onSurface,
                      ),
                    ),
            ),

            const SizedBox(height: 16),

            // Hàng nút thao tác nhanh
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _copyArticle(article),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Sao chép toàn văn'),
                ),
                if (article.preferredUrl != null)
                  OutlinedButton.icon(
                    onPressed: () =>
                        openExternalUrl(context, article.preferredUrl),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Mở văn bản gốc'),
                  ),
                if (hasSeparatePdf)
                  OutlinedButton.icon(
                    onPressed: () => openExternalUrl(context, article.pdfUrl),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Xem bản PDF'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStructuredClauses(BuildContext context, List<Clause> clauses) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < clauses.length; i++) ...[
            if (i > 0) const Divider(height: 24),
            _buildClauseBlock(context, clauses[i], theme, scheme),
          ],
        ],
      ),
    );
  }

  Widget _buildClauseBlock(
    BuildContext context,
    Clause clause,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final prefix =
        clause.number.trim().isNotEmpty ? '${clause.number.trim()}. ' : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              if (prefix.isNotEmpty)
                TextSpan(
                  text: prefix,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                    height: 1.65,
                  ),
                ),
              TextSpan(
                text: clause.text,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurface,
                  height: 1.65,
                ),
              ),
            ],
          ),
        ),
        if (clause.points.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final point in clause.points)
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 6),
              child: Text.rich(
                TextSpan(
                  children: [
                    if (point.letter.trim().isNotEmpty)
                      TextSpan(
                        text: '${point.letter.trim()}) ',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.secondary,
                          height: 1.6,
                        ),
                      ),
                    TextSpan(
                      text: point.text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildPrevNextBar(BuildContext context, Article article) {
    final scheme = Theme.of(context).colorScheme;
    final hasPrev = article.prevArticleId != null;
    final hasNext = article.nextArticleId != null;
    if (!hasPrev && !hasNext) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: hasPrev
                      ? () => _loadArticle(article.prevArticleId!)
                      : null,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Điều trước'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: hasNext
                      ? () => _loadArticle(article.nextArticleId!)
                      : null,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('Điều tiếp theo'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
