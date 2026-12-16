import 'chat.dart';
import 'json_utils.dart';

enum MessageRole { user, assistant }

/// Tin nhắn hiển thị trong màn hình hỏi đáp (lưu cục bộ).
class ChatMessage {
  final String id;
  final MessageRole role;
  final String text; // câu hỏi của người dùng hoặc thông báo lỗi
  final DateTime createdAt;
  final String? domainId;
  final ChatResponse? response; // chỉ với assistant
  final bool pending;
  final String? errorMessage; // lỗi mạng / máy chủ phía app

  const ChatMessage({
    required this.id,
    required this.role,
    this.text = '',
    required this.createdAt,
    this.domainId,
    this.response,
    this.pending = false,
    this.errorMessage,
  });

  bool get isUser => role == MessageRole.user;

  ChatMessage copyWith({
    ChatResponse? response,
    bool? pending,
    String? errorMessage,
    String? text,
  }) =>
      ChatMessage(
        id: id,
        role: role,
        text: text ?? this.text,
        createdAt: createdAt,
        domainId: domainId,
        response: response ?? this.response,
        pending: pending ?? this.pending,
        errorMessage: errorMessage ?? this.errorMessage,
      );

  /// Nội dung đưa vào `history` khi gửi lên backend.
  String get historyContent {
    if (isUser) return text;
    final r = response;
    if (r == null) return '';
    if (r.status == AnswerStatus.answered) return r.summary;
    return '';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role == MessageRole.user ? 'user' : 'assistant',
        'text': text,
        'created_at': createdAt.toIso8601String(),
        'domain_id': domainId,
        'response': response?.toJson(),
        'error_message': errorMessage,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final resp = json['response'];
    return ChatMessage(
      id: asString(json['id']),
      role: asString(json['role']) == 'user'
          ? MessageRole.user
          : MessageRole.assistant,
      text: asString(json['text']),
      createdAt: DateTime.tryParse(asString(json['created_at'])) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      domainId: asStringOrNull(json['domain_id']),
      response: resp is Map ? ChatResponse.fromJson(asMap(resp)) : null,
      errorMessage: asStringOrNull(json['error_message']),
    );
  }
}

/// Một phiên hội thoại lưu trong lịch sử.
class ChatSession {
  final String id;
  final String title;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  const ChatSession({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.messages = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'updated_at': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory ChatSession.fromJson(Map<String, dynamic> json) => ChatSession(
        id: asString(json['id']),
        title: asString(json['title'], 'Cuộc hội thoại'),
        updatedAt: DateTime.tryParse(asString(json['updated_at'])) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        messages: asObjectList(json['messages'], ChatMessage.fromJson),
      );
}
