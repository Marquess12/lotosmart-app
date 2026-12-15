class AppConfig {
  /// URL base de produção injetada no build via --dart-define=BASE_URL=https://lotosmart.online
  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'https://lotosmart.online',
  );

  /// Versão do aplicativo injetada no build via --dart-define=APP_VERSION=1.0.0
  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.0',
  );

  /// Identificador adicionado ao User-Agent para o backend/PWA reconhecer o APK nativo
  static const String userAgentTag = 'LotoSmartAPK/$appVersion';

  /// URL inicial carregada na WebView
  static String get initialUrl {
    final cleanBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return '$cleanBase/?ui=pwa';
  }

  /// Converte uma rota relativa vinda do payload Push (ex: /minhas-apostas?ui=pwa) em URL absoluta
  static String buildRouteUrl(String route) {
    final cleanBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    if (route.startsWith('http://') || route.startsWith('https://')) {
      return route;
    }
    final cleanRoute = route.startsWith('/') ? route : '/$route';
    return '$cleanBase$cleanRoute';
  }
}
