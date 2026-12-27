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
    String Function()? generateUid,
  }) : _generateUid = generateUid ?? (() => const Uuid().v4());

  static const label = 'mobile';

  final Dio dio;
  final String Function() _generateUid;

  Future<String> createSession({String? initialMessage}) async {
    final uid = _generateUid();
    try {
      final response = await dio.post<dynamic>(
        '/api/chat_session',
        options: Options(validateStatus: (_) => true),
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
      throw ChatSessionException(
        'セッションを作成できませんでした (${response.statusCode})',
      );
    } on DioException catch (e) {
      throw ChatSessionException(
        describeDioException(e, fallback: 'セッションを作成できませんでした'),
      );
    }
  }
}

final chatSessionClientProvider = Provider<ChatSessionClient>((ref) {
  return ChatSessionClient(dio: ref.watch(dioProvider));
});
