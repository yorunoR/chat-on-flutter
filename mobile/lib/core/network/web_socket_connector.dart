import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef WebSocketConnector = WebSocketChannel Function(Uri uri);

final webSocketConnectorProvider = Provider<WebSocketConnector>(
  (ref) => WebSocketChannel.connect,
);
