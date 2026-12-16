import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/document.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../utils/url_helper.dart';
import '../widgets/empty_error_views.dart';
import 'article_screen.dart';

/// Màn hình chi tiết văn bản pháp luật và cây mục lục (GET /api/documents/{id}).
class DocumentDetailScreen extends StatefulWidget {
  final String documentId;
  final LegalDocument? initialDocument;

  const DocumentDetailScreen({
    super.key,
    required this.documentId,
    this.initialDocument,
  });

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  final TextEditingController _filterController = TextEditingController();

  LegalDocument? _document;
  bool _isLoading = true;
  String? _error;
  String _tocFilter = '';

  @override
  void initState() {
    super.initState();
    _document = widget.initialDocument;
    _loadDetail();
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = context.read<LegalApiClient>();
      final loaded = await client.getDocumentDetail(widget.documentId);
      if (!mounted) return;
      setState(() {
        _document = loaded;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải chi tiết văn bản. Vui lòng thử lại.';
        _isLoading = false;
      });
    }
  }

  void _openArticle(TocNode node) {
    final articleId = node.articleId;
    if (articleId == null || articleId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleScreen(
          articleId: articleId,
          initialTitle: node.label.isNotEmpty ? node.label : null,
        ),
      ),
    );
  }

  List<TocNode> _filterNodes(List<TocNode> nodes, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return nodes;
    final out = <TocNode>[];
    for (final node in nodes) {
      final selfMatches = node.displayText.toLowerCase().contains(q) ||
          node.label.toLowerCase().contains(q) ||
          node.title.toLowerCase().contains(q);
      if (node.isArticle) {
        if (selfMatches) out.add(node);
      } else {
        final filteredChildren = _filterNodes(node.children, q);
        if (selfMatches) {
          out.add(node);
        } else if (filteredChildren.isNotEmpty) {
          out.add(
            TocNode(
              type: node.type,
              label: node.label,
              title: node.title,
              articleId: node.articleId,
              children: filteredChildren,
            ),
          );
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final doc = _document;
    final appBarTitle = doc != null && doc.number.isNotEmpty
        ? doc.number
        : 'Chi tiết văn bản';

    return Scaffold(
      appBar: AppBar(
        title: Text(appBarTitle),
        actions: [
          if (doc?.preferredUrl != null)
            IconButton(
              tooltip: 'Mở nguồn chính thức',
              icon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => openExternalUrl(context, doc!.preferredUrl),
            ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading && _document == null) {
      return const LegalLoadingView(
        message: 'Đang tải thông tin và mục lục văn bản...',
      );
    }
    if (_error != null && _document == null) {
      return LegalErrorView(
        message: _error!,
        onRetry: _loadDetail,
      );
    }

    final doc = _document;
    if (doc == null) {
      return const LegalEmptyView(
        icon: Icons.description_outlined,
        title: 'Không tìm thấy văn bản',
      );
    }

    final filteredToc = _filterNodes(doc.toc, _tocFilter);

    return RefreshIndicator(
      onRefresh: _loadDetail,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          _buildMetadataCard(context, doc),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color:
                              Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _loadDetail,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Icon(
                Icons.toc_rounded,
                size: 20,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Mục lục văn bản',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const Spacer(),
              if (doc.articleCount > 0)
                Text(
                  '${doc.articleCount} điều',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isLoading && doc.toc.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: LegalLoadingView(message: 'Đang tải mục lục...'),
            )
          else if (doc.toc.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: LegalEmptyView(
                icon: Icons.list_alt_outlined,
                title: 'Văn bản chưa có mục lục chi tiết',
                subtitle: 'Bạn có thể mở nguồn chính thức để xem toàn văn.',
              ),
            )
          else ...[
            TextField(
              controller: _filterController,
              onChanged: (v) => setState(() => _tocFilter = v),
              decoration: InputDecoration(
                hintText: 'Lọc nhanh theo tên chương, mục hoặc số điều...',
                prefixIcon: const Icon(Icons.filter_list_rounded, size: 20),
                suffixIcon: _tocFilter.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _filterController.clear();
                          setState(() => _tocFilter = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (filteredToc.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: LegalEmptyView(
                  icon: Icons.search_off_rounded,
                  title: 'Không khớp mục lục nào',
                  subtitle: 'Hãy thử từ khóa ngắn hơn như "Điều 7" hoặc "Chương II".',
                ),
              )
            else
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < filteredToc.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _TocNodeWidget(
                        node: filteredToc[i],
                        depth: 0,
                        initiallyExpanded:
                            _tocFilter.trim().isNotEmpty || filteredToc.length == 1,
                        onOpenArticle: _openArticle,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetadataCard(BuildContext context, LegalDocument doc) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final issuedFormatted = formatVietnameseDate(doc.issuedDate);
    final hasSeparatePdf = doc.sourceUrl != null &&
        doc.pdfUrl != null &&
        doc.sourceUrl != doc.pdfUrl;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (doc.type.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      doc.type,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (doc.number.isNotEmpty)
                  Text(
                    doc.number,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            if (doc.title.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                doc.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                if (doc.issuer.isNotEmpty)
                  _MetaItem(
                    icon: Icons.account_balance_outlined,
                    label: 'Cơ quan ban hành',
                    value: doc.issuer,
                  ),
                if (issuedFormatted.isNotEmpty)
                  _MetaItem(
                    icon: Icons.calendar_today_outlined,
                    label: 'Ngày ban hành',
                    value: issuedFormatted,
                  ),
                if (doc.articleCount > 0)
                  _MetaItem(
                    icon: Icons.format_list_numbered_rounded,
                    label: 'Quy mô',
                    value: '${doc.articleCount} điều',
                  ),
              ],
            ),
            if (doc.effectNote != null && doc.effectNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: legal.verifiedBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: legal.verifiedBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.verified_outlined,
                        size: 16,
                        color: legal.verifiedForeground,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        doc.effectNote!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: legal.verifiedForeground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (doc.preferredUrl != null) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => openExternalUrl(context, doc.preferredUrl),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Mở nguồn chính thức'),
                  ),
                  if (hasSeparatePdf)
                    OutlinedButton.icon(
                      onPressed: () => openExternalUrl(context, doc.pdfUrl),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('Tải bản PDF'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetaItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: scheme.onSurfaceVariant),
        const SizedBox(width: 5),
        Text(
          '$label: ',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _TocNodeWidget extends StatelessWidget {
  final TocNode node;
  final int depth;
  final bool initiallyExpanded;
  final ValueChanged<TocNode> onOpenArticle;

  const _TocNodeWidget({
    required this.node,
    required this.depth,
    required this.initiallyExpanded,
    required this.onOpenArticle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final leftIndent = 14.0 + (depth * 14.0);

    if (node.isArticle) {
      return InkWell(
        onTap: () => onOpenArticle(node),
        child: Padding(
          padding: EdgeInsets.fromLTRB(leftIndent, 11, 14, 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.article_outlined,
                  size: 17,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      node.label.isNotEmpty ? node.label : 'Điều luật',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (node.title.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        node.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      );
    }

    final isTopBranch =
        node.type == TocType.phan || node.type == TocType.chuong;
    final count = node.articleCount;

    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: EdgeInsets.fromLTRB(leftIndent, 4, 14, 4),
        childrenPadding: EdgeInsets.zero,
        title: Text(
          node.displayText,
          style: isTopBranch
              ? theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                )
              : theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
        ),
        subtitle: count > 0
            ? Text(
                '$count điều',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            : null,
        children: [
          for (final child in node.children) ...[
            const Divider(height: 1),
            _TocNodeWidget(
              node: child,
              depth: depth + 1,
              initiallyExpanded: initiallyExpanded,
              onOpenArticle: onOpenArticle,
            ),
          ],
        ],
      ),
    );
  }
}
