import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

class FakeWebSocketChannel implements WebSocketChannel {
  FakeWebSocketChannel({this.readyError});

  final Object? readyError;
  final _incoming = StreamController<dynamic>();
  final List<dynamic> sent = [];
  bool _closed = false;
  int? _closeCode;
  String? _closeReason;

  bool get isClosed => _closed;

  @override
  Stream<dynamic> get stream => _incoming.stream;

  @override
  WebSocketSink get sink => _FakeWebSocketSink(this);

  @override
  Future<void> get ready {
    final error = readyError;
    if (error != null) return Future.error(error);
    return Future.value();
  }

  @override
  String? get protocol => null;

  @override
  int? get closeCode => _closeCode;

  @override
  String? get closeReason => _closeReason;

  void addServerMessage(Map<String, dynamic> message) {
    _incoming.add(jsonEncode(message));
  }

  void addServerRaw(dynamic data) {
    _incoming.add(data);
  }

  void emitError(Object error) {
    _incoming.addError(error);
  }

  Future<void> closeFromServer({int? code, String? reason}) async {
    if (_closed) return;
    _closed = true;
    _closeCode = code;
    _closeReason = reason;
    await _incoming.close();
  }

  Future<void> closeFromClient({int? code, String? reason}) async {
    _closed = true;
    _closeCode ??= code;
    _closeReason ??= reason;
    if (!_incoming.isClosed) await _incoming.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWebSocketSink implements WebSocketSink {
  _FakeWebSocketSink(this._channel);

  final FakeWebSocketChannel _channel;

  @override
  void add(dynamic data) {
    _channel.sent.add(data);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<dynamic> stream) {
    return stream.forEach(add);
  }

  @override
  Future<void> close([int? closeCode, String? closeReason]) {
    return _channel.closeFromClient(code: closeCode, reason: closeReason);
  }

  @override
  Future<void> get done => _channel._incoming.done;
}
