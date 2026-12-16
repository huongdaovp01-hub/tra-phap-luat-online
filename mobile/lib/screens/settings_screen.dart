import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/health.dart';
import '../services/api_client.dart';
import '../state/chat_provider.dart';
import '../state/domains_provider.dart';
import '../state/settings_provider.dart';
import '../theme/app_theme.dart';
import 'about_screen.dart';

/// Màn hình Cài đặt: cấu hình Backend API, kiểm tra kết nối, giao diện, xóa lịch sử và giới thiệu.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _urlController = TextEditingController();

  bool _isCheckingHealth = false;
  HealthStatus? _healthStatus;
  String? _healthError;

  @override
  void initState() {
    super.initState();
    _urlController.text = context.read<SettingsProvider>().apiBaseUrl;
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _saveUrl() async {
    final settings = context.read<SettingsProvider>();
    final raw = _urlController.text.trim();
    if (raw.isNotEmpty) {
      final parsed = Uri.tryParse(raw);
      if (parsed == null ||
          (parsed.scheme != 'http' && parsed.scheme != 'https') ||
          parsed.host.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Địa chỉ URL không hợp lệ. Ví dụ: http://10.0.2.2:8000 hoặc https://api.example.com',
            ),
          ),
        );
        return;
      }
    }

    await settings.setApiBaseUrl(raw);
    _urlController.text = settings.apiBaseUrl;
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã lưu địa chỉ máy chủ: ${settings.apiBaseUrl}')),
    );
  }

  Future<void> _resetDefaultUrl() async {
    final settings = context.read<SettingsProvider>();
    await settings.resetApiBaseUrl();
    _urlController.text = settings.apiBaseUrl;
    setState(() {
      _healthStatus = null;
      _healthError = null;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã khôi phục mặc định: ${settings.apiBaseUrl}')),
    );
  }

  Future<void> _checkHealth() async {
    final settings = context.read<SettingsProvider>();
    final inputUrl = _urlController.text.trim();
    if (inputUrl.isNotEmpty && inputUrl != settings.apiBaseUrl) {
      final parsed = Uri.tryParse(inputUrl);
      if (parsed == null ||
          (parsed.scheme != 'http' && parsed.scheme != 'https') ||
          parsed.host.isEmpty) {
        setState(() {
          _healthStatus = null;
          _healthError =
              'Địa chỉ URL chưa hợp lệ. Cần bắt đầu bằng http:// hoặc https://.';
        });
        return;
      }
      await settings.setApiBaseUrl(inputUrl);
    }

    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isCheckingHealth = true;
      _healthStatus = null;
      _healthError = null;
    });

    try {
      final client = context.read<LegalApiClient>();
      final domainsProvider = context.read<DomainsProvider>();
      final health = await client.getHealth();
      if (!mounted) return;
      setState(() {
        _healthStatus = health;
        _isCheckingHealth = false;
      });
      // Đồng bộ lại danh sách lĩnh vực khi kết nối thành công.
      domainsProvider.loadDomains(force: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _healthError = e.message;
        _isCheckingHealth = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _healthError = 'Không thể kết nối đến máy chủ API.';
        _isCheckingHealth = false;
      });
    }
  }

  Future<void> _confirmClearChatHistory() async {
    final chat = context.read<ChatProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa lịch sử trò chuyện'),
        content: const Text(
          'Toàn bộ câu hỏi và câu trả lời đã lưu trên thiết bị sẽ bị xóa. Bạn có chắc muốn tiếp tục?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa lịch sử'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await chat.clearHistory();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa lịch sử trò chuyện')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final settings = context.watch<SettingsProvider>();
    final chatCount = context.watch<ChatProvider>().messages.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          // 1. Kết nối máy chủ API
          Text(
            'Kết nối máy chủ (Backend API)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Địa chỉ API gốc',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: settings.defaultApiBaseUrl,
                      prefixIcon: const Icon(Icons.link_rounded),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Mặc định: ${settings.defaultApiBaseUrl} (Android Emulator: 10.0.2.2:8000, iOS Simulator: localhost:8000)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _isCheckingHealth ? null : _checkHealth,
                        icon: _isCheckingHealth
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: scheme.onPrimary,
                                ),
                              )
                            : const Icon(Icons.network_check_rounded, size: 18),
                        label: const Text('Kiểm tra kết nối'),
                      ),
                      OutlinedButton(
                        onPressed: _saveUrl,
                        child: const Text('Lưu địa chỉ'),
                      ),
                      TextButton(
                        onPressed: _resetDefaultUrl,
                        child: const Text('Mặc định'),
                      ),
                    ],
                  ),
                  if (_healthStatus != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: legal.verifiedBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: legal.verifiedBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: legal.verifiedForeground,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _healthStatus!.isOk
                                    ? 'Kết nối máy chủ thành công'
                                    : 'Trạng thái máy chủ: ${_healthStatus!.status}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: legal.verifiedForeground,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Văn bản pháp luật: ${_healthStatus!.documents} • '
                            'Điều luật: ${_healthStatus!.articles}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_healthStatus!.llmProvider.isNotEmpty)
                            Text(
                              'Mô hình AI (LLM): ${_healthStatus!.llmProvider}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (_healthError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: scheme.onErrorContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _healthError!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onErrorContainer,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // 2. Giao diện
          Text(
            'Giao diện hiển thị',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chế độ màu',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          label: Text('Hệ thống'),
                          icon: Icon(Icons.brightness_auto_rounded, size: 18),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text('Sáng'),
                          icon: Icon(Icons.light_mode_outlined, size: 18),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text('Tối'),
                          icon: Icon(Icons.dark_mode_outlined, size: 18),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          settings.setThemeMode(selection.first);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // 3. Dữ liệu & Thông tin
          Text(
            'Dữ liệu & Thông tin',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: scheme.error,
                  ),
                  title: const Text('Xóa lịch sử trò chuyện'),
                  subtitle: Text(
                    chatCount > 0
                        ? 'Hiện đang lưu $chatCount tin nhắn trên thiết bị'
                        : 'Chưa có lịch sử trò chuyện',
                  ),
                  onTap: _confirmClearChatHistory,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.info_outline_rounded,
                    color: scheme.primary,
                  ),
                  title: const Text('Giới thiệu & Miễn trừ trách nhiệm'),
                  subtitle: const Text(
                    'Nguồn văn bản chính phủ & quy trình kiểm định nguyên văn',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.verified_outlined),
                  title: Text('Phiên bản ứng dụng'),
                  subtitle: Text('1.0.0'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
