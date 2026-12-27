import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    required this.dio,
    required this.apiBaseUrl,
    String Function()? generateUid,
  }) : _generateUid = generateUid ?? (() => const Uuid().v4());

  static const label = 'mobile';

  final Dio dio;
  final Uri apiBaseUrl;
  final String Function() _generateUid;

  Future<String> createSession({
    required String userUid,
    String? initialMessage,
  }) async {
    final uid = _generateUid();
    final response = await dio.post<dynamic>(
      apiBaseUrl.resolve('/api/chat_session').toString(),
      options: Options(
        headers: {
          'Authorization': 'Bearer $userUid',
          'Content-Type': 'application/json',
        },
        validateStatus: (_) => true,
      ),
      data: jsonEncode({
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
    dio: ref.watch(dioProvider),
    apiBaseUrl: ref.watch(appConfigProvider).apiBaseUrl,
  );
});
