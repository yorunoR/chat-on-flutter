class AppConfig {
  const AppConfig({required this.apiBaseUrl});

  factory AppConfig.fromEnvironment() {
    const raw = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:3000',
    );
    final uri = Uri.parse(raw);
    if (!uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError.value(raw, 'API_BASE_URL', '絶対 URL を指定してください');
    }
    return AppConfig(apiBaseUrl: uri);
  }

  final Uri apiBaseUrl;

  Uri httpUri(String path) => apiBaseUrl.resolve(path);

  Uri wsUri(String path) {
    final scheme = switch (apiBaseUrl.scheme) {
      'https' => 'wss',
      'http' => 'ws',
      _ => apiBaseUrl.scheme,
    };
    return apiBaseUrl.replace(scheme: scheme).resolve(path);
  }
}
