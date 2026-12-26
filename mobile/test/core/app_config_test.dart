import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/config/app_config.dart';

void main() {
  test('httpUri は API のパスを解決する', () {
    final config = AppConfig(apiBaseUrl: Uri.parse('http://localhost:3000'));

    expect(
      config.httpUri('/api/chat_session'),
      Uri.parse('http://localhost:3000/api/chat_session'),
    );
  });

  test('wsUri は http を ws に、https を wss に変換する', () {
    final httpConfig = AppConfig(
      apiBaseUrl: Uri.parse('http://localhost:3000'),
    );
    final httpsConfig = AppConfig(
      apiBaseUrl: Uri.parse('https://api.example.com'),
    );

    expect(
      httpConfig.wsUri('/ws/normal_chat/abc'),
      Uri.parse('ws://localhost:3000/ws/normal_chat/abc'),
    );
    expect(
      httpsConfig.wsUri('/ws/normal_chat/abc'),
      Uri.parse('wss://api.example.com/ws/normal_chat/abc'),
    );
  });

  test('fromEnvironment の既定値は localhost:3000', () {
    final config = AppConfig.fromEnvironment();

    expect(config.apiBaseUrl, Uri.parse('http://localhost:3000'));
  });
}
