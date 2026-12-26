import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/network/http_client.dart';
import '../../core/network/web_socket_connector.dart';

typedef ChatSocketConnector = WebSocketChannel Function(String sessionUid);

final chatSocketConnectorProvider = Provider<ChatSocketConnector>((ref) {
  final connect = ref.watch(webSocketConnectorProvider);
  final config = ref.watch(appConfigProvider);
  return (sessionUid) => connect(
    config.wsUri('/ws/normal_chat/${Uri.encodeComponent(sessionUid)}'),
  );
});
