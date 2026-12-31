import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../auth/auth_controller.dart';
import 'chat_socket_connector.dart';

enum ChatRole { user, assistant }

class ChatEntry {
  const ChatEntry({
    required this.role,
    required this.content,
    this.agent,
    this.streaming = false,
  });

  final ChatRole role;
  final String content;
  final String? agent;
  final bool streaming;

  ChatEntry copyWith({String? content, bool? streaming}) {
    return ChatEntry(
      role: role,
      content: content ?? this.content,
      agent: agent,
      streaming: streaming ?? this.streaming,
    );
  }
}

class ChatState {
  const ChatState({this.entries = const [], this.sending = false, this.error});

  static const _unset = Object();

  final List<ChatEntry> entries;
  final bool sending;
  final String? error;

  ChatState copyWith({
    List<ChatEntry>? entries,
    bool? sending,
    Object? error = _unset,
  }) {
    return ChatState(
      entries: entries ?? this.entries,
      sending: sending ?? this.sending,
      error: identical(error, _unset) ? this.error : error as String?,
    );
  }
}

class ChatArgs {
  const ChatArgs({required this.sessionUid, this.initialMessage});

  final String sessionUid;
  final String? initialMessage;

  @override
  bool operator ==(Object other) {
    return other is ChatArgs &&
        other.sessionUid == sessionUid &&
        other.initialMessage == initialMessage;
  }

  @override
  int get hashCode => Object.hash(sessionUid, initialMessage);
}

final chatControllerProvider = NotifierProvider.autoDispose
    .family<ChatController, ChatState, ChatArgs>(ChatController.new);

class ChatController extends Notifier<ChatState> {
  ChatController(this.args);

  static const _connectionError = '接続できませんでした';

  final ChatArgs args;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  int? _currentIndex;
  bool _done = false;

  @override
  ChatState build() {
    ref.onDispose(_dispose);
    final initialMessage = args.initialMessage;
    return ChatState(
      entries: [
        if (initialMessage != null && initialMessage.isNotEmpty)
          ChatEntry(role: ChatRole.assistant, content: initialMessage),
      ],
    );
  }

  void _dispose() {
    final channel = _channel;
    _channel = null;
    _subscription?.cancel();
    _subscription = null;
    if (channel != null) unawaited(_closeChannel(channel));
  }

  void send(String text) {
    final value = text.trim();
    if (value.isEmpty || state.sending) return;

    state = state.copyWith(
      entries: [
        ...state.entries,
        ChatEntry(role: ChatRole.user, content: value),
      ],
      sending: true,
      error: null,
    );
    _currentIndex = null;
    _done = false;
    _connectAndSend(value);
  }

  void _connectAndSend(String text) {
    final token = ref.read(authControllerProvider).value?.token;
    if (token == null) {
      _finish(error: 'ログインの有効期限が切れました');
      return;
    }

    final WebSocketChannel channel;
    try {
      channel = ref.read(chatSocketConnectorProvider)(args.sessionUid);
    } catch (_) {
      _finish(error: _connectionError);
      return;
    }
    _channel = channel;
    _subscription = channel.stream.listen(
      _onMessage,
      onError: (Object _) => _handleError(channel, _connectionError),
      onDone: () => _handleClosed(channel),
    );
    unawaited(_sendWhenReady(channel, text, token));
  }

  Future<void> _sendWhenReady(
    WebSocketChannel channel,
    String text,
    String token,
  ) async {
    try {
      await channel.ready;
    } catch (_) {
      if (!identical(_channel, channel)) return;
      _handleError(channel, _connectionError);
      return;
    }
    if (!identical(_channel, channel) || _done) return;
    channel.sink.add(jsonEncode({'token': token, 'message': text}));
  }

  void _onMessage(dynamic event) {
    if (event is! String) return;
    final dynamic decoded;
    try {
      decoded = jsonDecode(event);
    } on FormatException {
      return;
    }
    if (decoded is! Map<String, dynamic>) return;

    if (decoded['done'] == true) {
      _done = true;
      final channel = _channel;
      _channel = null;
      _subscription?.cancel();
      _subscription = null;
      _finish();
      if (channel != null) unawaited(_closeChannel(channel));
      return;
    }

    final message = decoded['message'];
    if (message is! Map<String, dynamic>) return;

    final agent = message['agent'] is String
        ? message['agent'] as String
        : null;
    final content = message['content'] is String
        ? message['content'] as String
        : '';
    final stop = message['stop'] == true;

    final entries = [...state.entries];
    var index = _currentIndex;
    if (index == null) {
      entries.add(
        ChatEntry(
          role: ChatRole.assistant,
          content: '',
          agent: agent,
          streaming: true,
        ),
      );
      index = entries.length - 1;
      _currentIndex = index;
    }
    final current = entries[index];
    entries[index] = current.copyWith(
      content: current.content + content,
      streaming: !stop,
    );
    if (stop) _currentIndex = null;
    state = state.copyWith(entries: entries);
  }

  void _handleError(WebSocketChannel channel, String message) {
    if (!identical(_channel, channel)) return;
    _channel = null;
    _subscription?.cancel();
    _subscription = null;
    unawaited(_closeChannel(channel));
    _finish(error: message);
  }

  void _handleClosed(WebSocketChannel channel) {
    if (!identical(_channel, channel)) return;
    _channel = null;
    _subscription = null;
    if (_done) {
      _finish();
      return;
    }
    if (channel.closeReason == 'unauthorized') {
      unawaited(
        ref
            .read(authControllerProvider.notifier)
            .logout(error: 'ログインの有効期限が切れました。もう一度ログインしてください'),
      );
      _finish(error: 'ログインの有効期限が切れました');
      return;
    }
    final message = channel.closeReason == 'timeout'
        ? 'タイムアウトしました'
        : '接続が切れました (code=${channel.closeCode ?? 1006})';
    _finish(error: message);
  }

  void _finish({String? error}) {
    final entries = [...state.entries];
    final index = _currentIndex;
    if (index != null && index < entries.length) {
      entries[index] = entries[index].copyWith(streaming: false);
    }
    _currentIndex = null;
    state = state.copyWith(
      entries: entries,
      sending: false,
      error: error != null && state.error == null ? error : state.error,
    );
  }

  Future<void> _closeChannel(WebSocketChannel channel) async {
    try {
      await channel.sink.close();
    } catch (_) {
      // すでに閉じている場合は無視する
    }
  }
}
