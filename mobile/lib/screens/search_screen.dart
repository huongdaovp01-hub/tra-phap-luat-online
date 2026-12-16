import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/search_result.dart';
import '../services/api_client.dart';
import '../state/domains_provider.dart';
import '../widgets/domain_chips.dart';
import '../widgets/empty_error_views.dart';
import 'article_screen.dart';

/// Màn hình Tìm kiếm điều luật (GET /api/search?q=...&domain=...&limit=20).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const List<String> _quickKeywords = [
    'vượt đèn đỏ',
    'hợp đồng lao động',
    'ly hôn',
    'thuế thu nhập cá nhân',
    'đất đai',
    'an ninh mạng',
  ];

  final TextEditingController _queryController = TextEditingController();

  String? _selectedDomain;
  List<SearchResult> _results = const [];
  bool _isSearching = false;
  bool _hasSearched = false;
  String? _error;
  String _lastQuery = '';

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _performSearch([String? overrideQuery]) async {
    final query = (overrideQuery ?? _queryController.text).trim();
    if (overrideQuery != null) {
      _queryController.text = query;
      _queryController.selection = TextSelection.collapsed(offset: query.length);
    }
    if (query.isEmpty) {
      setState(() {
        _results = const [];
        _hasSearched = false;
        _error = null;
        _lastQuery = '';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _hasSearched = true;
      _error = null;
      _lastQuery = query;
    });

    try {
      final client = context.read<LegalApiClient>();
      final items = await client.search(
        query: query,
        domain: _selectedDomain,
        limit: 20,
      );
      if (!mounted) return;
      setState(() {
        _results = items;
        _isSearching = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSearching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tìm kiếm lúc này. Vui lòng thử lại.';
        _isSearching = false;
      });
    }
  }

  void _onDomainSelected(String? domainId) {
    setState(() {
      _selectedDomain = domainId;
    });
    if (_queryController.text.trim().isNotEmpty) {
      _performSearch();
    }
  }

  void _openArticle(SearchResult item) {
    if (item.articleId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleScreen(
          articleId: item.articleId,
          initialTitle: item.location.isNotEmpty ? item.location : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final domains = context.watch<DomainsProvider>().domains;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tìm kiếm điều luật'),
      ),
      body: Column(
        children: [
          Container(
            color: scheme.surfaceContainerLowest,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _queryController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _performSearch(),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Nhập từ khóa, hành vi hoặc số điều...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _queryController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Xóa từ khóa',
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _queryController.clear();
                                _performSearch('');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _isSearching || _queryController.text.trim().isEmpty
                      ? null
                      : () => _performSearch(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(56, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Tìm'),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border(
                bottom: BorderSide(color: scheme.outlineVariant),
              ),
            ),
            child: DomainFilterBar(
              domains: domains,
              selectedDomainId: _selectedDomain,
              onSelected: _onDomainSelected,
            ),
          ),
          Expanded(child: _buildResultsBody(context)),
        ],
      ),
    );
  }

  Widget _buildResultsBody(BuildContext context) {
    if (_isSearching) {
      return const LegalLoadingView(message: 'Đang tìm kiếm điều luật...');
    }
    if (_error != null) {
      return LegalErrorView(
        message: _error!,
        onRetry: () => _performSearch(_lastQuery),
      );
    }
    if (!_hasSearched) {
      return _buildInitialSuggestions(context);
    }
    if (_results.isEmpty) {
      return LegalEmptyView(
        icon: Icons.search_off_rounded,
        title: 'Không tìm thấy kết quả phù hợp',
        subtitle:
            'Không có điều luật nào khớp với "$_lastQuery". Hãy thử từ khóa ngắn gọn hơn hoặc chọn lĩnh vực "Tất cả".',
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: _results.length + 1,
      separatorBuilder: (_, idx) =>
          SizedBox(height: idx == 0 ? 8 : 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            'Tìm thấy ${_results.length} kết quả cho "$_lastQuery"',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          );
        }
        final item = _results[index - 1];
        return _SearchResultCard(
          result: item,
          onTap: () => _openArticle(item),
        );
      },
    );
  }

  Widget _buildInitialSuggestions(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
      children: [
        Icon(Icons.manage_search_rounded, size: 48, color: scheme.outline),
        const SizedBox(height: 12),
        Text(
          'Tìm nhanh trong toàn bộ điều luật',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tìm kiếm toàn văn theo từ khóa, cụm từ pháp lý hoặc lọc theo lĩnh vực để mở trực tiếp điều luật nguyên văn.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Từ khóa phổ biến',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final kw in _quickKeywords)
              ActionChip(
                avatar: Icon(
                  Icons.trending_up_rounded,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(kw),
                onPressed: () => _performSearch(kw),
              ),
          ],
        ),
      ],
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  final SearchResult result;
  final VoidCallback onTap;

  const _SearchResultCard({
    required this.result,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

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
                children: [
                  if (result.documentNumber.isNotEmpty) ...[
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
                        result.documentNumber,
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
                      result.location.isNotEmpty
                          ? result.location
                          : result.articleId,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (result.articleTitle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  result.articleTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ],
              if (result.documentTitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  result.documentTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (result.snippet.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    result.snippet.trim(),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface,
                      height: 1.45,
                    ),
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
