import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/chat_message.dart';
import '../models/domain.dart';
import '../state/chat_provider.dart';
import '../state/domains_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/answer_card.dart';
import '../widgets/domain_chips.dart';

/// Màn hình Hỏi đáp pháp luật (tab chính).
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  int _lastMessageCount = 0;

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _submitQuestion([String? overrideText]) async {
    final chat = context.read<ChatProvider>();
    final text = (overrideText ?? _inputController.text).trim();
    if (text.isEmpty || chat.isSending) return;

    if (overrideText == null) {
      _inputController.clear();
    }
    _focusNode.unfocus();
    await chat.sendQuestion(text);
    _scrollToBottom();
  }

  Future<void> _confirmNewConversation() async {
    final chat = context.read<ChatProvider>();
    if (chat.messages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã sẵn sàng cho cuộc trò chuyện mới')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cuộc trò chuyện mới'),
        content: const Text(
          'Xóa nội dung cuộc trò chuyện hiện tại để bắt đầu chủ đề tra cứu mới?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Bắt đầu mới'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await chat.startNewConversation();
    }
  }

  void _showSuggestionsSheet() {
    final chat = context.read<ChatProvider>();
    final domains = context.read<DomainsProvider>();
    final domain = domains.byId(chat.selectedDomain);
    final suggestions = exampleQuestionsFor(chat.selectedDomain);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  domain != null
                      ? 'Câu hỏi gợi ý – ${domain.icon} ${domain.name}'
                      : 'Câu hỏi gợi ý phổ biến',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (final q in suggestions) ...[
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    leading: Icon(
                      Icons.help_outline_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(
                      q,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
                    ),
                    trailing: const Icon(Icons.send_rounded, size: 18),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _submitQuestion(q);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.balance_rounded, color: scheme.tertiary, size: 24),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'Tra Pháp Luật',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Câu hỏi gợi ý',
            icon: const Icon(Icons.lightbulb_outline_rounded),
            onPressed: _showSuggestionsSheet,
          ),
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _confirmNewConversation,
          ),
        ],
      ),
      body: Consumer2<ChatProvider, DomainsProvider>(
        builder: (context, chat, domainsProvider, _) {
          if (chat.messages.length != _lastMessageCount) {
            final grew = chat.messages.length > _lastMessageCount;
            _lastMessageCount = chat.messages.length;
            if (grew) {
              _scrollToBottom();
            }
          }

          return Column(
            children: [
              // Thanh chọn lĩnh vực lọc
              Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  border: Border(
                    bottom: BorderSide(color: scheme.outlineVariant),
                  ),
                ),
                child: DomainFilterBar(
                  domains: domainsProvider.domains,
                  selectedDomainId: chat.selectedDomain,
                  onSelected: chat.selectDomain,
                ),
              ),

              // Danh sách tin nhắn hoặc màn hình gợi ý khi trống
              Expanded(
                child: chat.messages.isEmpty
                    ? _buildEmptyChatState(
                        context,
                        chat.selectedDomain,
                        domainsProvider.byId(chat.selectedDomain),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                        itemCount: chat.messages.length,
                        itemBuilder: (context, index) {
                          final msg = chat.messages[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: msg.isUser
                                ? _UserMessageBubble(
                                    message: msg,
                                    domain: domainsProvider.byId(msg.domainId),
                                  )
                                : _AssistantMessageItem(
                                    message: msg,
                                    onRetry: () => chat.retryMessage(msg.id),
                                  ),
                          );
                        },
                      ),
              ),

              // Khung nhập câu hỏi
              _buildComposer(context, chat),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyChatState(
    BuildContext context,
    String? selectedDomainId,
    LegalDomain? selectedDomain,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final legal = context.legalColors;
    final suggestions = exampleQuestionsFor(selectedDomainId);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.gavel_rounded,
                      color: scheme.onPrimaryContainer,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hỏi đáp pháp luật Việt Nam',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Mọi trích dẫn đều đối chiếu nguyên văn',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: legal.verifiedForeground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Đặt câu hỏi bằng tiếng Việt tự nhiên. Hệ thống sẽ tìm điều luật liên quan từ nguồn chính thức (vanban.chinhphu.vn / congbao.chinhphu.vn) và hiển thị trích dẫn nguyên văn để bạn đối chiếu.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Icon(Icons.lightbulb_outline_rounded,
                size: 18, color: legal.goldAccent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                selectedDomain != null
                    ? 'Câu hỏi gợi ý – ${selectedDomain.icon} ${selectedDomain.name}'
                    : 'Câu hỏi gợi ý',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final q in suggestions) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _submitQuestion(q),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        q,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.35,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildComposer(BuildContext context, ChatProvider chat) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _inputController,
                  focusNode: _focusNode,
                  enabled: !chat.isSending,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submitQuestion(),
                  decoration: const InputDecoration(
                    hintText: 'Nhập câu hỏi pháp luật của bạn...',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _inputController,
                builder: (context, value, _) {
                  final canSend =
                      !chat.isSending && value.text.trim().isNotEmpty;
                  return FilledButton(
                    onPressed: canSend ? () => _submitQuestion() : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: chat.isSending
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: scheme.onPrimary,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final LegalDomain? domain;

  const _UserMessageBubble({
    required this.message,
    required this.domain,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (domain != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.onPrimary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${domain!.icon} ${domain!.name}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              SelectableText(
                message.text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onPrimary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistantMessageItem extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback onRetry;

  const _AssistantMessageItem({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (message.pending) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Đang tra cứu văn bản và đối chiếu nguyên văn...',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (message.errorMessage != null && message.response == null) {
      return Container(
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
                  Icons.wifi_off_rounded,
                  size: 20,
                  color: scheme.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Không thể lấy câu trả lời',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              message.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    final resp = message.response;
    if (resp == null) return const SizedBox.shrink();

    return AnswerCard(
      response: resp,
      onRetry: onRetry,
    );
  }
}
