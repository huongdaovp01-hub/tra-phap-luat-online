import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/document.dart';
import '../models/domain.dart';
import '../services/api_client.dart';
import '../utils/url_helper.dart';
import '../widgets/empty_error_views.dart';
import 'document_detail_screen.dart';

/// Màn hình danh sách văn bản thuộc một lĩnh vực (GET /api/documents?domain=).
class DocumentListScreen extends StatefulWidget {
  final LegalDomain domain;

  const DocumentListScreen({super.key, required this.domain});

  @override
  State<DocumentListScreen> createState() => _DocumentListScreenState();
}

class _DocumentListScreenState extends State<DocumentListScreen> {
  final TextEditingController _filterController = TextEditingController();

  List<LegalDocument> _documents = const [];
  bool _isLoading = true;
  String? _error;
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  Future<void> _loadDocuments() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = context.read<LegalApiClient>();
      final docs = await client.getDocuments(domain: widget.domain.id);
      if (!mounted) return;
      setState(() {
        _documents = docs;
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
        _error = 'Không thể tải danh sách văn bản. Vui lòng thử lại.';
        _isLoading = false;
      });
    }
  }

  List<LegalDocument> get _filteredDocuments {
    final q = _filterQuery.trim().toLowerCase();
    if (q.isEmpty) return _documents;
    return _documents.where((d) {
      return d.number.toLowerCase().contains(q) ||
          d.title.toLowerCase().contains(q) ||
          d.type.toLowerCase().contains(q) ||
          d.issuer.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.domain.icon} ${widget.domain.name}'),
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const LegalLoadingView(
        message: 'Đang tải danh sách văn bản pháp luật...',
      );
    }
    if (_error != null) {
      return LegalErrorView(
        message: _error!,
        onRetry: _loadDocuments,
      );
    }
    if (_documents.isEmpty) {
      return LegalEmptyView(
        icon: Icons.folder_open_rounded,
        title: 'Chưa có văn bản nào trong lĩnh vực này',
        subtitle:
            'Cơ sở dữ liệu hiện chưa có văn bản cho mục "${widget.domain.name}".',
        action: OutlinedButton.icon(
          onPressed: _loadDocuments,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Tải lại'),
        ),
      );
    }

    final visible = _filteredDocuments;

    return RefreshIndicator(
      onRefresh: _loadDocuments,
      child: Column(
        children: [
          if (_documents.length > 3)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _filterController,
                onChanged: (v) => setState(() => _filterQuery = v),
                decoration: InputDecoration(
                  hintText: 'Lọc theo số hiệu hoặc tên văn bản...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _filterQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _filterController.clear();
                            setState(() => _filterQuery = '');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
              ),
            ),
          Expanded(
            child: visible.isEmpty
                ? const LegalEmptyView(
                    icon: Icons.search_off_rounded,
                    title: 'Không có văn bản phù hợp bộ lọc',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _DocumentCard(
                      document: visible[index],
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DocumentDetailScreen(
                              documentId: visible[index].id,
                              initialDocument: visible[index],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  final LegalDocument document;
  final VoidCallback onTap;

  const _DocumentCard({
    required this.document,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final issuedFormatted = formatVietnameseDate(document.issuedDate);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (document.type.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        document.type,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      document.number.isNotEmpty
                          ? document.number
                          : document.id,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (document.title.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  document.title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: scheme.onSurface,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (document.issuer.isNotEmpty)
                    Text(
                      document.issuer,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (issuedFormatted.isNotEmpty)
                    Text(
                      'Ban hành: $issuedFormatted',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (document.articleCount > 0)
                    Text(
                      '${document.articleCount} điều',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.secondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              if (document.effectNote != null &&
                  document.effectNote!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  document.effectNote!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
