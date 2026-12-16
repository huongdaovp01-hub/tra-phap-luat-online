import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Mở đường dẫn văn bản gốc bằng trình duyệt ngoài.
Future<bool> openExternalUrl(BuildContext context, String? rawUrl) async {
  final trimmed = rawUrl?.trim() ?? '';
  if (trimmed.isEmpty) {
    _showSnack(context, 'Văn bản này chưa có đường dẫn nguồn chính thức.');
    return false;
  }

  final uri = Uri.tryParse(trimmed);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    _showSnack(context, 'Đường dẫn nguồn không hợp lệ.');
    return false;
  }

  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      _showSnack(context, 'Không thể mở liên kết: $trimmed');
    }
    return launched;
  } catch (_) {
    if (context.mounted) {
      _showSnack(context, 'Không thể mở trình duyệt cho liên kết này.');
    }
    return false;
  }
}

void _showSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.showSnackBar(SnackBar(content: Text(message)));
}

/// Chuyển chuỗi ISO YYYY-MM-DD thành DD/MM/YYYY để hiển thị tự nhiên bằng tiếng Việt.
String formatVietnameseDate(String? rawDate) {
  if (rawDate == null) return '';
  final s = rawDate.trim();
  if (s.isEmpty) return '';
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(s);
  if (match == null) return s;
  return '${match.group(3)}/${match.group(2)}/${match.group(1)}';
}
