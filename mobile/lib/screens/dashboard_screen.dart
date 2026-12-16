import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/dashboard_stats.dart';
import '../models/domain.dart';
import '../services/api_client.dart';
import '../state/domains_provider.dart';
import '../state/settings_provider.dart';
import '../theme/app_theme.dart';
import '../utils/url_helper.dart';
import 'document_list_screen.dart';

/// Ánh xạ biểu tượng Material đồng bộ cho 10 lĩnh vực pháp luật.
IconData domainIconFor(String domainId) {
  switch (domainId) {
    case 'giao_thong':
      return Icons.directions_car_outlined;
    case 'dat_dai_nha_o':
      return Icons.home_work_outlined;
    case 'hinh_su':
      return Icons.gavel_outlined;
    case 'dan_su':
      return Icons.description_outlined;
    case 'lao_dong':
      return Icons.work_outline;
    case 'hon_nhan_gia_dinh':
      return Icons.family_restroom_outlined;
    case 'thue_kinh_doanh':
      return Icons.receipt_long_outlined;
    case 'doanh_nghiep':
      return Icons.business_outlined;
    case 'xu_phat_hanh_chinh':
      return Icons.policy_outlined;
    case 'an_ninh_mang':
      return Icons.security_outlined;
    default:
      return Icons.balance_outlined;
  }
}

/// Định dạng số nguyên theo chuẩn dấu chấm phân tách hàng nghìn tiếng Việt.
String formatVietnameseNumber(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    if (i > 0 && posFromRight % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return negative ? '-${buffer.toString()}' : buffer.toString();
}

/// Định dạng mốc thời gian ISO thành chuỗi ngắn gọn dễ đọc bằng tiếng Việt.
String formatAuditTimestamp(String? rawIso) {
  if (rawIso == null || rawIso.trim().isEmpty) return '';
  final parsed = DateTime.tryParse(rawIso.trim());
  if (parsed == null) return formatVietnameseDate(rawIso);
  final local = parsed.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  final dd = local.day.toString().padLeft(2, '0');
  final mo = local.month.toString().padLeft(2, '0');
  return '$hh:$mm · $dd/$mo/${local.year}';
}

class _QuickSituation {
  final String label;
  final String question;
  final IconData icon;

  const _QuickSituation({
    required this.label,
    required this.question,
    required this.icon,
  });
}

const List<_QuickSituation> _kQuickSituations = [
  _QuickSituation(
    label: 'Vượt đèn đỏ xe máy',
    question: 'Đi xe máy vượt đèn đỏ bị phạt bao nhiêu?',
    icon: Icons.directions_car_outlined,
  ),
  _QuickSituation(
    label: 'Chậm trả lương',
    question: 'Công ty chậm trả lương thì người lao động có quyền gì?',
    icon: Icons.work_outline,
  ),
  _QuickSituation(
    label: 'Điều kiện cấp sổ đỏ',
    question: 'Điều kiện để được cấp Giấy chứng nhận quyền sử dụng đất là gì?',
    icon: Icons.home_work_outlined,
  ),
];

/// Màn hình Tổng quan (Mobile Dashboard) kết nối trực tiếp GET /api/stats.
class DashboardScreen extends StatefulWidget {
  final ValueChanged<String> onAskQuestion;
  final VoidCallback? onOpenBrowse;
  final VoidCallback? onOpenSettings;

  const DashboardScreen({
    super.key,
    required this.onAskQuestion,
    this.onOpenBrowse,
    this.onOpenSettings,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _askController = TextEditingController();
  final FocusNode _askFocusNode = FocusNode();

  DashboardStats? _stats;
  bool _isLoading = true;
  bool _isLive = false;
  String? _errorMessage;
  String? _lastKnownBaseUrl;
  SettingsProvider? _settingsProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _settingsProvider = context.read<SettingsProvider>();
      _lastKnownBaseUrl = _settingsProvider?.apiBaseUrl;
      _settingsProvider?.addListener(_onSettingsChanged);
      _loadStats();
    });
  }

  @override
  void dispose() {
    _settingsProvider?.removeListener(_onSettingsChanged);
    _askController.dispose();
    _askFocusNode.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    final currentUrl = _settingsProvider?.apiBaseUrl;
    if (currentUrl != null && currentUrl != _lastKnownBaseUrl) {
      _lastKnownBaseUrl = currentUrl;
      _loadStats();
    }
  }

  Future<void> _loadStats({bool showLoading = false}) async {
    if (!mounted) return;
    setState(() {
      if (showLoading || _stats == null) {
        _isLoading = true;
      }
      _errorMessage = null;
    });

    try {
      final client = context.read<LegalApiClient>();
      final fetched = await client.getStats();
      if (!mounted) return;
      setState(() {
        _stats = fetched;
        _isLive = true;
        _isLoading = false;
        _errorMessage = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stats ??= DashboardStats.fallback();
        _isLive = false;
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stats ??= DashboardStats.fallback();
        _isLive = false;
        _isLoading = false;
        _errorMessage =
            'Không thể kết nối máy chủ thống kê. Đang hiển thị danh mục ngoại tuyến.';
      });
    }
  }

  void _submitQuickAsk([String? overrideQuestion]) {
    final text = (overrideQuestion ?? _askController.text).trim();
    if (text.isEmpty) {
      _askFocusNode.requestFocus();
      return;
    }
    if (overrideQuestion == null) {
      _askController.clear();
    }
    _askFocusNode.unfocus();
    widget.onAskQuestion(text);
  }

  void _openDomain(DomainBreakdown domain) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DocumentListScreen(domain: domain.toLegalDomain()),
      ),
    );
  }

  void _toggleTheme() {
    final settings = context.read<SettingsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    settings.setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  void _showQaAuditSheet(RecentQaItem item) {
    final domainsProvider = context.read<DomainsProvider>();
    final domainName = domainsProvider.byId(item.domain)?.name ??
        kFallbackDomains
            .where((d) => d.id == item.domain)
            .firstOrNull
            ?.name;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _QaAuditBottomSheet(
        item: item,
        domainName: domainName,
      ),
    );
  }

  String _resolveDomainLabel(String? domainId, List<DomainBreakdown> domains) {
    if (domainId == null || domainId.trim().isEmpty) return '';
    for (final d in domains) {
      if (d.id == domainId) return d.name;
    }
    for (final d in kFallbackDomains) {
      if (d.id == domainId) return d.name;
    }
    return domainId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final stats = _stats ?? DashboardStats.fallback();
    final domains =
        stats.domains.isNotEmpty ? stats.domains : DashboardStats.fallback().domains;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 14,
        title: Row(
          children: [
            _BrandCrest(isDark: isDark),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Tra Pháp Luật',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      height: 1.1,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Nguyên Văn Từ Công Báo Chính Phủ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: isDark
                          ? AppColors.brandGoldDark
                          : AppColors.brandGold,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          _LiveStatusPill(
            isLoading: _isLoading && !_isLive,
            isLive: _isLive,
            documentCount: stats.totals.documents,
            source: stats.source,
          ),
          IconButton(
            key: const Key('dashboard_theme_toggle'),
            tooltip: isDark ? 'Chuyển sang giao diện Sáng' : 'Chuyển sang giao diện Tối',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
            ),
            onPressed: _toggleTheme,
          ),
          IconButton(
            key: const Key('dashboard_refresh_button'),
            tooltip: 'Đồng bộ số liệu',
            visualDensity: VisualDensity.compact,
            icon: _isLoading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _isLoading ? null : () => _loadStats(showLoading: true),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadStats(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (_errorMessage != null) ...[
              _OfflineFallbackBanner(
                message: _errorMessage!,
                onRetry: () => _loadStats(showLoading: true),
                onOpenSettings: widget.onOpenSettings,
              ),
              const SizedBox(height: 12),
            ],

            // 1. Hero Quick-Ask card
            _HeroQuickAskCard(
              controller: _askController,
              focusNode: _askFocusNode,
              onSubmit: () => _submitQuickAsk(),
              onSelectSituation: (q) => _submitQuickAsk(q),
            ),

            const SizedBox(height: 20),

            // 2. 2×2 KPI Metric Grid
            _SectionHeader(
              title: 'Số liệu kho pháp điển',
              trailing: _isLive && stats.totals.latestIssuedDate != null
                  ? _SubtleBadge(
                      label:
                          'Mới nhất ${formatVietnameseDate(stats.totals.latestIssuedDate)}',
                    )
                  : _isLive && stats.llmProvider.isNotEmpty
                      ? _SubtleBadge(label: _formatProviderLabel(stats.llmProvider))
                      : null,
            ),
            const SizedBox(height: 10),
            _KpiMetricGrid(
              totals: stats.totals,
              isLive: _isLive,
              isLoading: _isLoading && _stats == null,
            ),

            const SizedBox(height: 22),

            // 3. 10 Lĩnh vực Pháp luật (2-column grid)
            _SectionHeader(
              title: '10 Lĩnh vực Pháp luật',
              subtitle: 'Chạm để tra cứu văn bản gốc theo chuyên ngành',
              trailing: widget.onOpenBrowse != null
                  ? TextButton(
                      onPressed: widget.onOpenBrowse,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                      child: const Text('Xem tất cả'),
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            _DomainBreakdownGrid(
              domains: domains,
              isLive: _isLive,
              onTapDomain: _openDomain,
            ),

            const SizedBox(height: 22),

            // 4. Recent verified lookup feed
            _SectionHeader(
              title: 'Nhật ký kiểm chứng gần đây',
              subtitle: 'Nhấn từng truy vấn để xem SHA-256 & nguồn Công báo',
              trailing: _isLive
                  ? _SubtleBadge(
                      label: '${stats.recentQa.length} lượt',
                      tabular: true,
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            if (_isLoading && _stats == null)
              const _SectionLoadingCard(
                message: 'Đang đồng bộ nhật ký kiểm chứng từ máy chủ...',
              )
            else if (stats.recentQa.isEmpty)
              _EmptyRecentQaCard(
                isLive: _isLive,
                onAskNow: () => widget.onAskQuestion(''),
              )
            else
              Column(
                children: [
                  for (var i = 0; i < stats.recentQa.length; i++) ...[
                    _RecentQaCard(
                      item: stats.recentQa[i],
                      domainLabel: _resolveDomainLabel(
                        stats.recentQa[i].domain,
                        domains,
                      ),
                      onTap: () => _showQaAuditSheet(stats.recentQa[i]),
                    ),
                    if (i != stats.recentQa.length - 1)
                      const SizedBox(height: 10),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _formatProviderLabel(String provider) {
    final normalized = provider.trim().toLowerCase();
    if (normalized == 'extractive') return 'Chế độ nguyên văn';
    return 'AI · $provider';
  }
}

class _BrandCrest extends StatelessWidget {
  final bool isDark;

  const _BrandCrest({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.brandRed,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.brandRedEdge, width: 2),
      ),
      child: const Icon(
        Icons.balance_rounded,
        color: AppColors.brandCream,
        size: 26,
      ),
    );
  }
}

class _LiveStatusPill extends StatelessWidget {
  final bool isLoading;
  final bool isLive;
  final int documentCount;
  final String source;

  const _LiveStatusPill({
    required this.isLoading,
    required this.isLive,
    required this.documentCount,
    required this.source,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;

    final Color bg;
    final Color border;
    final Color fg;
    final Color dotColor;
    final String label;

    if (isLoading) {
      bg = scheme.surfaceContainer;
      border = scheme.outlineVariant;
      fg = scheme.onSurfaceVariant;
      dotColor = scheme.outline;
      label = 'Đồng bộ';
    } else if (isLive) {
      bg = legal.verifiedBackground;
      border = legal.verifiedBorder;
      fg = legal.verifiedForeground;
      dotColor = legal.verifiedForeground;
      label = 'Trực tuyến';
    } else {
      bg = legal.warningBackground;
      border = legal.warningBorder;
      fg = legal.warningForeground;
      dotColor = legal.warningForeground;
      label = 'Ngoại tuyến';
    }

    final tooltip = isLive
        ? 'Kết nối CSDL trực tiếp · $documentCount văn bản ($source)'
        : isLoading
            ? 'Đang kết nối máy chủ cơ sở dữ liệu...'
            : 'Chưa kết nối được máy chủ API';

    return Tooltip(
      message: tooltip,
      child: Container(
        margin: const EdgeInsets.only(right: 2),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineFallbackBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onOpenSettings;

  const _OfflineFallbackBanner({
    required this.message,
    required this.onRetry,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final legal = context.legalColors;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: legal.warningBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: legal.warningBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: legal.warningForeground,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chế độ ngoại tuyến · Chưa đồng bộ máy chủ',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: legal.warningForeground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: legal.warningForeground,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: legal.warningForeground,
                  side: BorderSide(color: legal.warningBorder),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('Thử lại'),
              ),
              if (onOpenSettings != null)
                TextButton.icon(
                  onPressed: onOpenSettings,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: legal.warningForeground,
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 15),
                  label: const Text('Cấu hình API'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroQuickAskCard extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmit;
  final ValueChanged<String> onSelectSituation;

  const _HeroQuickAskCard({
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.onSelectSituation,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cobaltDark : AppColors.cobalt,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hỏi luật như hỏi một người bạn hiểu luật.',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 16),

          // Quick-Ask bar
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(29),
            ),
            padding: const EdgeInsets.fromLTRB(16, 5, 5, 5),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppColors.cobalt,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('dashboard_quick_ask_input'),
                    controller: controller,
                    focusNode: focusNode,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSubmit(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Mô tả tình huống của bạn…',
                      hintStyle: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF5E6587),
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  key: const Key('dashboard_quick_ask_submit'),
                  onPressed: onSubmit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.coral,
                    foregroundColor: AppColors.ink,
                    minimumSize: const Size(46, 46),
                    fixedSize: const Size(46, 46),
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                    semanticLabel: 'Hỏi',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 3 quick-tap situation chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sit in _kQuickSituations)
                Material(
                  color: AppColors.cobaltSoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelectSituation(sit.question),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(sit.icon, size: 15, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            sit.label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const _SectionHeader({
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

class _SubtleBadge extends StatelessWidget {
  final String label;
  final bool tabular;

  const _SubtleBadge({required this.label, this.tabular = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
        ),
      ),
    );
  }
}

class _KpiMetricGrid extends StatelessWidget {
  final CorpusTotals totals;
  final bool isLive;
  final bool isLoading;

  const _KpiMetricGrid({
    required this.totals,
    required this.isLive,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final legal = context.legalColors;

    final embeddingPct = (totals.embeddingCoverage * 100).round();

    final docCard = _KpiCard(
      icon: Icons.account_balance_outlined,
      iconColor: scheme.primary,
      iconBg: scheme.primaryContainer.withValues(alpha: 0.65),
      label: 'Văn bản chính thống',
      value: isLoading
          ? '…'
          : isLive
              ? formatVietnameseNumber(totals.documents)
              : '—',
      caption: isLive
          ? '${formatVietnameseNumber(totals.sections)} mục · ${totals.amendedDocs} sửa đổi'
          : 'Đang chờ đồng bộ',
    );

    final articleCard = _KpiCard(
      icon: Icons.article_outlined,
      iconColor: legal.goldAccent,
      iconBg: scheme.secondaryContainer.withValues(alpha: 0.7),
      label: 'Điều luật nguyên văn',
      value: isLoading
          ? '…'
          : isLive
              ? formatVietnameseNumber(totals.articles)
              : '—',
      caption: isLive ? 'Chuẩn hóa từ Công báo' : 'Đang chờ đồng bộ',
    );

    final unitCard = _KpiCard(
      icon: Icons.format_list_numbered_rounded,
      iconColor: scheme.tertiary,
      iconBg: scheme.tertiaryContainer.withValues(alpha: 0.65),
      label: 'Khoản/Điểm đối chiếu',
      value: isLoading
          ? '…'
          : isLive
              ? formatVietnameseNumber(totals.units)
              : '—',
      caption: isLive
          ? (totals.units > 0
              ? '$embeddingPct% chỉ mục ngữ nghĩa'
              : 'Đơn vị trích dẫn')
          : 'Đang chờ đồng bộ',
    );

    final verifiedCard = _KpiCard(
      icon: Icons.verified_outlined,
      iconColor: legal.verifiedForeground,
      iconBg: legal.verifiedBackground,
      label: 'Truy vấn đã kiểm chứng',
      value: isLoading
          ? '…'
          : isLive
              ? formatVietnameseNumber(totals.qaAnswered)
              : '—',
      caption: isLive
          ? 'Tổng ${formatVietnameseNumber(totals.qaTotal)} · ${totals.qaNoBasis} từ chối đoán'
          : 'Nhật ký đối chiếu',
      verifiedBadge: true,
    );

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: docCard),
              const SizedBox(width: 10),
              Expanded(child: articleCard),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: unitCard),
              const SizedBox(width: 10),
              Expanded(child: verifiedCard),
            ],
          ),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final String value;
  final String caption;
  final bool verifiedBadge;

  const _KpiCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.value,
    required this.caption,
    this.verifiedBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 17, color: iconColor),
                ),
                if (verifiedBadge) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: legal.verifiedBackground,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: legal.verifiedBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              size: 11,
                              color: legal.verifiedForeground,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                'Xác thực',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: legal.verifiedForeground,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DomainBreakdownGrid extends StatelessWidget {
  final List<DomainBreakdown> domains;
  final bool isLive;
  final ValueChanged<DomainBreakdown> onTapDomain;

  const _DomainBreakdownGrid({
    required this.domains,
    required this.isLive,
    required this.onTapDomain,
  });

  int _metricFor(DomainBreakdown d) {
    if (d.units > 0) return d.units;
    if (d.articles > 0) return d.articles;
    return d.documents;
  }

  @override
  Widget build(BuildContext context) {
    var maxMetric = 0;
    for (final d in domains) {
      final m = _metricFor(d);
      if (m > maxMetric) maxMetric = m;
    }

    final rows = <Widget>[];
    for (var i = 0; i < domains.length; i += 2) {
      final left = domains[i];
      final right = (i + 1 < domains.length) ? domains[i + 1] : null;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _DomainBreakdownCard(
                  domain: left,
                  isLive: isLive,
                  progress: maxMetric > 0
                      ? (_metricFor(left) / maxMetric).clamp(0.0, 1.0)
                      : 0.0,
                  onTap: () => onTapDomain(left),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: right != null
                    ? _DomainBreakdownCard(
                        domain: right,
                        isLive: isLive,
                        progress: maxMetric > 0
                            ? (_metricFor(right) / maxMetric).clamp(0.0, 1.0)
                            : 0.0,
                        onTap: () => onTapDomain(right),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      if (i + 2 < domains.length) {
        rows.add(const SizedBox(height: 10));
      }
    }

    return Column(children: rows);
  }
}

class _DomainBreakdownCard extends StatelessWidget {
  final DomainBreakdown domain;
  final bool isLive;
  final double progress;
  final VoidCallback onTap;

  const _DomainBreakdownCard({
    required this.domain,
    required this.isLive,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final effectiveBar =
        isLive && progress > 0 ? progress.clamp(0.08, 1.0) : 0.0;

    return Card(
      key: Key('dashboard_domain_${domain.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      domainIconFor(domain.id),
                      size: 19,
                      color: scheme.primary,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                domain.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              const Spacer(),
              const SizedBox(height: 8),
              if (isLive) ...[
                Text(
                  '${domain.documents} VB · ${formatVietnameseNumber(domain.articles)} điều',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatVietnameseNumber(domain.units)} khoản/điểm',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ] else
                Text(
                  'Xem danh mục văn bản',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: effectiveBar,
                  minHeight: 4,
                  backgroundColor: scheme.surfaceContainerHigh,
                  valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentQaCard extends StatelessWidget {
  final RecentQaItem item;
  final String domainLabel;
  final VoidCallback onTap;

  const _RecentQaCard({
    required this.item,
    required this.domainLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;

    final isVerified = item.isAnswered;
    final statusBg =
        isVerified ? legal.verifiedBackground : legal.warningBackground;
    final statusBorder =
        isVerified ? legal.verifiedBorder : legal.warningBorder;
    final statusFg =
        isVerified ? legal.verifiedForeground : legal.warningForeground;
    final statusLabel = isVerified
        ? 'Đã kiểm chứng'
        : item.isNoBasis
            ? 'Không đủ căn cứ'
            : (item.status.isNotEmpty ? item.status : 'Đã ghi nhận');
    final statusIcon =
        isVerified ? Icons.verified_rounded : Icons.shield_outlined;

    final formattedTime = formatAuditTimestamp(item.createdAt);

    return Card(
      key: Key('recent_qa_${item.answerId}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 13, color: statusFg),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: statusFg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (domainLabel.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Text(
                        domainLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (formattedTime.isNotEmpty)
                    Text(
                      formattedTime,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                item.question.isNotEmpty
                    ? item.question
                    : '(Không có nội dung câu hỏi)',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#${item.answerId}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Text(
                          '${item.retrievedCount} đơn vị',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          '${item.rejectedCount} loại bỏ',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: item.rejectedCount > 0
                                ? legal.warningForeground
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Kiểm chứng',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: scheme.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLoadingCard extends StatelessWidget {
  final String message;

  const _SectionLoadingCard({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRecentQaCard extends StatelessWidget {
  final bool isLive;
  final VoidCallback onAskNow;

  const _EmptyRecentQaCard({
    required this.isLive,
    required this.onAskNow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Icon(
              Icons.fact_check_outlined,
              size: 32,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              isLive
                  ? 'Chưa có truy vấn nào được ghi nhận'
                  : 'Chưa thể tải nhật ký kiểm chứng',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isLive
                  ? 'Hãy đặt câu hỏi đầu tiên để hệ thống đối chiếu nguyên văn và lưu hồ sơ SHA-256.'
                  : 'Kết nối lại với máy chủ backend để xem các truy vấn đã được kiểm chứng.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAskNow,
              icon: const Icon(Icons.forum_outlined, size: 16),
              label: const Text('Mở trợ lý Hỏi đáp'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet hiển thị hồ sơ kiểm chứng thật từ GET /api/qa-logs/{answer_id}.
class _QaAuditBottomSheet extends StatefulWidget {
  final RecentQaItem item;
  final String? domainName;

  const _QaAuditBottomSheet({
    required this.item,
    this.domainName,
  });

  @override
  State<_QaAuditBottomSheet> createState() => _QaAuditBottomSheetState();
}

class _QaAuditBottomSheetState extends State<_QaAuditBottomSheet> {
  QaAuditLog? _audit;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchAudit();
  }

  Future<void> _fetchAudit() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = context.read<LegalApiClient>();
      final log = await client.getQaLog(widget.item.answerId);
      if (!mounted) return;
      setState(() {
        _audit = log;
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
        _error = 'Không thể tải hồ sơ kiểm chứng từ máy chủ.';
        _isLoading = false;
      });
    }
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã sao chép $label')),
    );
  }

  String _formatRejectedEntry(Map<String, dynamic> entry) {
    final reason = entry['reason']?.toString().trim();
    final error = entry['error']?.toString().trim();
    final unitId = entry['unit_id']?.toString().trim();
    final parts = <String>[];
    if (reason != null && reason.isNotEmpty) parts.add(reason);
    if (unitId != null && unitId.isNotEmpty) parts.add('unit: $unitId');
    if (error != null && error.isNotEmpty) parts.add(error);
    if (parts.isNotEmpty) return parts.join(' · ');
    return entry.entries.map((e) => '${e.key}: ${e.value}').join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
          children: [
            // Header
            Row(
              children: [
                Icon(
                  Icons.verified_user_rounded,
                  size: 20,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Hồ sơ kiểm chứng nguyên văn',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () =>
                      _copyText(widget.item.answerId, 'mã câu trả lời'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '#${widget.item.answerId}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.copy_rounded,
                          size: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Question summary card
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _audit?.question.isNotEmpty == true
                        ? _audit!.question
                        : widget.item.question,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (widget.domainName != null &&
                          widget.domainName!.isNotEmpty)
                        _SubtleBadge(label: widget.domainName!),
                      if (formatAuditTimestamp(
                              _audit?.createdAt ?? widget.item.createdAt)
                          .isNotEmpty)
                        _SubtleBadge(
                          label: formatAuditTimestamp(
                              _audit?.createdAt ?? widget.item.createdAt),
                          tabular: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Đang đối chiếu vết kiểm chứng từ cơ sở dữ liệu...'),
                  ],
                ),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Không thể tải hồ sơ kiểm chứng',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _fetchAudit,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              )
            else if (_audit != null) ...[
              // Audit KPI strip
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _AuditStatTile(
                        label: 'Trạng thái',
                        value: _audit!.isAnswered
                            ? 'Đã kiểm chứng'
                            : _audit!.isNoBasis
                                ? 'Không đủ căn cứ'
                                : _audit!.status,
                        highlightColor: _audit!.isAnswered
                            ? legal.verifiedForeground
                            : legal.warningForeground,
                        backgroundColor: _audit!.isAnswered
                            ? legal.verifiedBackground
                            : legal.warningBackground,
                        borderColor: _audit!.isAnswered
                            ? legal.verifiedBorder
                            : legal.warningBorder,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _AuditStatTile(
                        label: 'Đã truy xuất',
                        value: '${_audit!.retrievedCount} đơn vị',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _AuditStatTile(
                        label: 'Bị loại bỏ',
                        value: '${_audit!.rejectedCount} mục',
                        highlightColor: _audit!.rejectedCount > 0
                            ? legal.warningForeground
                            : null,
                      ),
                    ),
                  ],
                ),
              ),

              if (_audit!.rejected.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Ghi nhận bộ lọc kiểm chứng (${_audit!.rejected.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: legal.warningForeground,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: legal.warningBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: legal.warningBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < _audit!.rejected.length; i++) ...[
                        Text(
                          '• ${_formatRejectedEntry(_audit!.rejected[i])}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: legal.warningForeground,
                            fontFamily: 'monospace',
                            height: 1.4,
                          ),
                        ),
                        if (i != _audit!.rejected.length - 1)
                          const SizedBox(height: 4),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),
              Text(
                'Đơn vị điều khoản đã đối chiếu (${_audit!.retrievedUnits.length})',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),

              if (_audit!.retrievedUnits.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Text(
                    'Không có đơn vị điều khoản nào được ghép khớp cho truy vấn này.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                for (var i = 0; i < _audit!.retrievedUnits.length; i++) ...[
                  _ProvenanceUnitCard(
                    unit: _audit!.retrievedUnits[i],
                    onCopySha: (sha) => _copyText(sha, 'mã SHA-256'),
                    onOpenSource: (url) => openExternalUrl(context, url),
                  ),
                  if (i != _audit!.retrievedUnits.length - 1)
                    const SizedBox(height: 10),
                ],
            ],
          ],
        );
      },
    );
  }
}

class _AuditStatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;
  final Color? backgroundColor;
  final Color? borderColor;

  const _AuditStatTile({
    required this.label,
    required this.value,
    this.highlightColor,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: backgroundColor ?? scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor ?? scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: highlightColor ?? scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProvenanceUnitCard extends StatelessWidget {
  final RetrievedUnitProvenance unit;
  final ValueChanged<String> onCopySha;
  final ValueChanged<String> onOpenSource;

  const _ProvenanceUnitCard({
    required this.unit,
    required this.onCopySha,
    required this.onOpenSource,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final sha = unit.fileSha256?.trim() ?? '';
    final fetched = formatAuditTimestamp(unit.fetchedAt);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  unit.location.isNotEmpty ? unit.location : unit.unitId,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              if (unit.documentNumber.isNotEmpty) ...[
                const SizedBox(width: 8),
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
                    unit.documentNumber,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'unit_id: ${unit.unitId}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: 'monospace',
                fontSize: 11,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (sha.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
              decoration: BoxDecoration(
                color: legal.verifiedBackground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: legal.verifiedBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.fingerprint_rounded,
                    size: 16,
                    color: legal.verifiedForeground,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SHA-256 tệp Công báo',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: legal.verifiedForeground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          sha,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: legal.verifiedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sao chép SHA-256',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: legal.verifiedForeground,
                    ),
                    onPressed: () => onCopySha(sha),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit.sourceName?.isNotEmpty == true
                          ? unit.sourceName!
                          : 'Công báo Chính phủ',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (fetched.isNotEmpty)
                      Text(
                        'Đồng bộ: $fetched',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
              if (unit.sourceUrl != null && unit.sourceUrl!.trim().isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => onOpenSource(unit.sourceUrl!),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: const Text(
                    'Công báo gốc',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
