import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat.dart';
import '../models/chat_message.dart';
import '../models/json_utils.dart';
import '../services/api_client.dart';

/// Quản lý cuộc hội thoại hỏi đáp pháp luật và lưu lịch sử cục bộ.
class ChatProvider extends ChangeNotifier {
  static const String _keyMessages = 'chat_messages_v1';
  static const String _keySelectedDomain = 'chat_selected_domain_v1';
  static const int _maxHistoryTurns = 6;
  static const int _maxStoredMessages = 100;

  final LegalApiClient _apiClient;
  SharedPreferences? _prefs;

  List<ChatMessage> _messages = [];
  String? _selectedDomain;
  bool _isSending = false;
  bool _isLoaded = false;
  String? _lastError;
  int _idCounter = 0;

  ChatProvider(this._apiClient, {this._prefs}) {
    if (_prefs != null) {
      _readFromPrefs(_prefs!);
    }
  }

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  String? get selectedDomain => _selectedDomain;
  bool get isSending => _isSending;
  bool get isLoaded => _isLoaded;
  String? get lastError => _lastError;

  String _nextId(String prefix) {
    _idCounter += 1;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    _readFromPrefs(_prefs!);
    notifyListeners();
  }

  void _readFromPrefs(SharedPreferences prefs) {
    final savedDomain = prefs.getString(_keySelectedDomain);
    _selectedDomain =
        (savedDomain != null && savedDomain.trim().isNotEmpty)
            ? savedDomain
            : null;

    final raw = prefs.getString(_keyMessages);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        _messages = asObjectList(decoded, ChatMessage.fromJson)
            .where((m) => !m.pending)
            .toList();
      } catch (_) {
        _messages = [];
      }
    }
    _isLoaded = true;
  }

  Future<void> _persistMessages() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    final storable = _messages.where((m) => !m.pending).toList();
    final trimmed = storable.length > _maxStoredMessages
        ? storable.sublist(storable.length - _maxStoredMessages)
        : storable;
    await prefs.setString(
      _keyMessages,
      jsonEncode(trimmed.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> selectDomain(String? domainId) async {
    final normalized =
        (domainId != null && domainId.trim().isNotEmpty) ? domainId : null;
    if (_selectedDomain == normalized) return;
    _selectedDomain = normalized;
    notifyListeners();

    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    if (normalized == null) {
      await prefs.remove(_keySelectedDomain);
    } else {
      await prefs.setString(_keySelectedDomain, normalized);
    }
  }

  /// Lấy tối đa 6 tin nhắn gần nhất hợp lệ làm ngữ cảnh hội thoại.
  List<HistoryTurn> buildHistory() {
    final turns = <HistoryTurn>[];
    for (final m in _messages) {
      if (m.pending) continue;
      final content = m.historyContent.trim();
      if (content.isEmpty) continue;
      turns.add(
        HistoryTurn(
          role: m.isUser ? 'user' : 'assistant',
          content: content,
        ),
      );
    }
    if (turns.length <= _maxHistoryTurns) return turns;
    return turns.sublist(turns.length - _maxHistoryTurns);
  }

  Future<void> sendQuestion(String rawQuestion) async {
    final question = rawQuestion.trim();
    if (question.isEmpty || _isSending) return;

    final history = buildHistory();
    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: _nextId('user'),
      role: MessageRole.user,
      text: question,
      createdAt: now,
      domainId: _selectedDomain,
    );
    final pendingId = _nextId('assistant');
    final pendingMsg = ChatMessage(
      id: pendingId,
      role: MessageRole.assistant,
      createdAt: now,
      domainId: _selectedDomain,
      pending: true,
    );

    _messages = [..._messages, userMsg, pendingMsg];
    _isSending = true;
    _lastError = null;
    notifyListeners();

    await _executeChatRequest(
      assistantMessageId: pendingId,
      question: question,
      domainId: _selectedDomain,
      history: history,
    );
  }

  /// Thử gửi lại khi câu trả lời gặp lỗi kết nối hoặc lỗi máy chủ.
  Future<void> retryMessage(String assistantMessageId) async {
    if (_isSending) return;
    final idx = _messages.indexWhere((m) => m.id == assistantMessageId);
    if (idx <= 0) return;

    ChatMessage? userMsg;
    for (var i = idx - 1; i >= 0; i--) {
      if (_messages[i].isUser) {
        userMsg = _messages[i];
        break;
      }
    }
    if (userMsg == null || userMsg.text.trim().isEmpty) return;

    // Lịch sử trước câu hỏi này.
    final priorTurns = <HistoryTurn>[];
    for (var i = 0; i < idx - 1; i++) {
      final m = _messages[i];
      if (m.pending) continue;
      final content = m.historyContent.trim();
      if (content.isEmpty) continue;
      priorTurns.add(
        HistoryTurn(
          role: m.isUser ? 'user' : 'assistant',
          content: content,
        ),
      );
    }
    final history = priorTurns.length <= _maxHistoryTurns
        ? priorTurns
        : priorTurns.sublist(priorTurns.length - _maxHistoryTurns);

    _replaceMessage(
      assistantMessageId,
      ChatMessage(
        id: assistantMessageId,
        role: MessageRole.assistant,
        createdAt: DateTime.now(),
        domainId: userMsg.domainId,
        pending: true,
      ),
    );
    _isSending = true;
    _lastError = null;
    notifyListeners();

    await _executeChatRequest(
      assistantMessageId: assistantMessageId,
      question: userMsg.text.trim(),
      domainId: userMsg.domainId,
      history: history,
    );
  }

  Future<void> _executeChatRequest({
    required String assistantMessageId,
    required String question,
    required String? domainId,
    required List<HistoryTurn> history,
  }) async {
    try {
      final response = await _apiClient.chat(
        question: question,
        domain: domainId,
        history: history,
      );

      final completed = ChatMessage(
        id: assistantMessageId,
        role: MessageRole.assistant,
        createdAt: DateTime.now(),
        domainId: domainId,
        response: response,
        pending: false,
      );
      _replaceMessage(assistantMessageId, completed);
      if (response.status == AnswerStatus.error) {
        _lastError = 'Máy chủ gặp lỗi khi xử lý câu hỏi.';
      }
    } on ApiException catch (e) {
      _lastError = e.message;
      _replaceMessage(
        assistantMessageId,
        ChatMessage(
          id: assistantMessageId,
          role: MessageRole.assistant,
          createdAt: DateTime.now(),
          domainId: domainId,
          pending: false,
          errorMessage: e.message,
        ),
      );
    } catch (_) {
      const fallbackErr =
          'Không thể nhận câu trả lời từ máy chủ. Vui lòng thử lại.';
      _lastError = fallbackErr;
      _replaceMessage(
        assistantMessageId,
        ChatMessage(
          id: assistantMessageId,
          role: MessageRole.assistant,
          createdAt: DateTime.now(),
          domainId: domainId,
          pending: false,
          errorMessage: fallbackErr,
        ),
      );
    } finally {
      _isSending = false;
      notifyListeners();
      await _persistMessages();
    }
  }

  void _replaceMessage(String id, ChatMessage replacement) {
    final idx = _messages.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    final next = List<ChatMessage>.from(_messages);
    next[idx] = replacement;
    _messages = next;
  }

  Future<void> startNewConversation() async {
    _messages = [];
    _lastError = null;
    _isSending = false;
    notifyListeners();

    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.remove(_keyMessages);
  }

  Future<void> clearHistory() => startNewConversation();
}
