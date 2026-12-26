import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../core/network/http_client.dart';

class UnauthorizedException implements Exception {
  const UnauthorizedException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatSessionException implements Exception {
  const ChatSessionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatSessionClient {
  ChatSessionClient({
    required this.httpClient,
    required this.apiBaseUrl,
    String Function()? generateUid,
  }) : _generateUid = generateUid ?? (() => const Uuid().v4());

  static const label = 'mobile';

  final http.Client httpClient;
  final Uri apiBaseUrl;
  final String Function() _generateUid;

  Future<String> createSession({
    required String userUid,
    String? initialMessage,
  }) async {
    final uid = _generateUid();
    final response = await httpClient.post(
      apiBaseUrl.resolve('/api/chat_session'),
      headers: {
        'Authorization': 'Bearer $userUid',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'uid': uid,
        'label': label,
        'initialMessage': initialMessage,
      }),
    );
    if (response.statusCode == 204) return uid;
    if (response.statusCode == 401) {
      throw const UnauthorizedException('ユーザー UID が正しくありません');
    }
    throw ChatSessionException('セッションを作成できませんでした (${response.statusCode})');
  }
}

final chatSessionClientProvider = Provider<ChatSessionClient>((ref) {
  return ChatSessionClient(
    httpClient: ref.watch(httpClientProvider),
    apiBaseUrl: ref.watch(appConfigProvider).apiBaseUrl,
  );
});
