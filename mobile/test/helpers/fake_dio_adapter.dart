import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class RecordedRequest {
  RecordedRequest({
    required this.method,
    required this.url,
    required this.headers,
    required this.body,
  });

  final String method;
  final Uri url;
  final Map<String, dynamic> headers;
  final String body;
}

class FakeDioAdapter implements HttpClientAdapter {
  FakeDioAdapter(this.handler);

  final Future<ResponseBody> Function(RecordedRequest request) handler;
  final List<RecordedRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = requestStream == null
        ? ''
        : await utf8.decodeStream(requestStream);
    final request = RecordedRequest(
      method: options.method,
      url: options.uri,
      headers: Map<String, dynamic>.from(options.headers),
      body: body,
    );
    requests.add(request);
    return handler(request);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody fakeResponse(int statusCode, [String body = '']) {
  return ResponseBody.fromString(
    body,
    statusCode,
    headers: {
      Headers.contentTypeHeader: [
        body.isEmpty ? 'text/plain' : 'application/json',
      ],
    },
  );
}

Dio createFakeDio(
  FakeDioAdapter adapter, {
  String baseUrl = 'http://localhost:3000',
}) {
  return Dio(
    BaseOptions(
      baseUrl: baseUrl,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  )..httpClientAdapter = adapter;
}
