import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/url_helper.dart';

/// Màn hình Giới thiệu & Miễn trừ trách nhiệm pháp lý.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Giới thiệu & Miễn trừ trách nhiệm'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Biểu trưng & mô tả ứng dụng
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.balance_rounded,
                      color: scheme.onPrimary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tra Pháp Luật Online',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Trợ lý tra cứu văn bản quy phạm pháp luật Việt Nam có đối chiếu nguyên văn.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Nguồn dữ liệu chính thức
          _InfoSectionCard(
            icon: Icons.account_balance_rounded,
            iconColor: scheme.primary,
            title: 'Nguồn văn bản chính thức',
            body:
                'Dữ liệu văn bản quy phạm pháp luật trong hệ thống được thu thập từ các cổng thông tin chính thức của Chính phủ nước Cộng hòa xã hội chủ nghĩa Việt Nam:',
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          openExternalUrl(context, 'https://vanban.chinhphu.vn'),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('vanban.chinhphu.vn'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          openExternalUrl(context, 'https://congbao.chinhphu.vn'),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('congbao.chinhphu.vn'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Quy trình kiểm định chống bịa đặt
          _InfoSectionCard(
            icon: Icons.verified_user_rounded,
            iconColor: legal.verifiedForeground,
            title: 'Quy trình kiểm định chống bịa đặt',
            body:
                '1. Nguyên văn tuyệt đối: Mọi trích dẫn điều, khoản, điểm đều được lấy trực tiếp từ cơ sở dữ liệu văn bản gốc và không qua chỉnh sửa.\n'
                '2. Kiểm chứng từng trích dẫn: Chỉ các trích dẫn vượt qua bước đối chiếu nguyên văn (verified = true) mới được phép hiển thị kèm nhãn xanh "Đã đối chiếu nguyên văn".\n'
                '3. Tách biệt AI và luật: Phần tóm tắt của AI luôn gắn nhãn "Giải thích của AI – hãy đối chiếu nguyên văn bên dưới" để người dùng kiểm tra trực tiếp trên điều luật.\n'
                '4. Không phỏng đoán: Khi không tìm thấy căn cứ phù hợp trong cơ sở dữ liệu, ứng dụng sẽ thông báo rõ ràng thay vì tự tạo câu trả lời.',
          ),

          const SizedBox(height: 12),

          // Miễn trừ trách nhiệm pháp lý
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: legal.warningBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: legal.warningBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: legal.warningForeground,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Miễn trừ trách nhiệm pháp lý',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: legal.warningForeground,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Thông tin do ứng dụng cung cấp chỉ mang tính chất tra cứu tham khảo, không cấu thành tư vấn pháp lý chính thức và không thay thế ý kiến của luật sư, tổ chức hành nghề luật sư hoặc cơ quan nhà nước có thẩm quyền.\n\n'
                  'Các văn bản quy phạm pháp luật có thể được sửa đổi, bổ sung, thay thế hoặc bãi bỏ theo thời gian. Trước khi áp dụng vào vụ việc cụ thể, người dùng vui lòng mở liên kết văn bản gốc tại Cổng Thông tin điện tử Chính phủ hoặc Công báo để kiểm tra hiệu lực mới nhất.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.9),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoSectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final Widget? footer;

  const _InfoSectionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: iconColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.9),
                height: 1.55,
              ),
            ),
            ?footer,
          ],
        ),
      ),
    );
  }
}
