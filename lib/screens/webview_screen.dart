import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../services/notification_service.dart';
import 'lottery_splash_screen.dart';
import 'offline_screen.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key});

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  InAppWebViewController? _webViewController;
  PullToRefreshController? _pullToRefreshController;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  double _loadProgress = 0;
  bool _hasError = false;
  bool _showSplash = true;
  bool _initialPageLoaded = false;
  DateTime? _lastBackPressed;

  late final String _initialUrl;

  @override
  void initState() {
    super.initState();

    final pendingRoute = NotificationService.instance.consumePendingRoute();
    _initialUrl = pendingRoute != null
        ? AppConfig.buildRouteUrl(pendingRoute)
        : AppConfig.initialUrl;

    _pullToRefreshController = PullToRefreshController(
      settings: PullToRefreshSettings(
        color: const Color(0xFF4F46E5),
        backgroundColor: Colors.white,
      ),
      onRefresh: () async {
        await _webViewController?.reload();
      },
    );

    NotificationService.instance.onTokenUpdated = (token) {
      _injectFcmTokenToWeb(token);
    };

    // Solicita permissão de notificação no Android 13+ após a Activity estar montada
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 800), () {
        NotificationService.instance.requestPermissionsAfterLaunch();
      });
    });

    NotificationService.instance.onRouteOpened = (route) {
      final url = AppConfig.buildRouteUrl(route);
      _webViewController?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    };

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final isOnline = results.any((r) => r != ConnectivityResult.none);
      if (isOnline && _hasError) {
        setState(() => _hasError = false);
        _webViewController?.reload();
      }
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  Future<void> _injectFcmTokenToWeb(String? token) async {
    if (token == null || token.isEmpty || _webViewController == null) return;
    final safeToken = jsonEncode(token);
    final safeVersion = jsonEncode(AppConfig.appVersion);
    final js = '''
      (function() {
        window.LotoSmartNative = true;
        window.__LOTOSMART_FCM_TOKEN__ = $safeToken;
        window.__LOTOSMART_APP_VERSION__ = $safeVersion;
        try { localStorage.setItem('lotosmart_fcm_token', $safeToken); } catch (_) {}
        if (typeof window.registerLotoSmartPushToken === 'function') {
          window.registerLotoSmartPushToken($safeToken, $safeVersion);
        } else {
          fetch('/api/notifications/register-device', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            credentials: 'same-origin',
            body: JSON.stringify({
              fcm_token: $safeToken,
              platform: 'android',
              app_version: $safeVersion
            })
          }).catch(function() {});
        }
        window.dispatchEvent(new CustomEvent('lotosmart:fcm-token', {
          detail: { token: $safeToken, appVersion: $safeVersion }
        }));
      })();
    ''';
    try {
      await _webViewController?.evaluateJavascript(source: js);
    } catch (e) {
      debugPrint('[LotoSmart WebView] Falha ao injetar token FCM: $e');
    }
  }

  bool _shouldOpenExternally(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return true; // whatsapp://, tel:, mailto:, intent:// etc.
    }
    final host = uri.host.toLowerCase();
    final appHost = Uri.parse(AppConfig.baseUrl).host.toLowerCase();
    if (host == appHost || host.endsWith('.$appHost')) {
      return false;
    }
    // Links externos (WhatsApp, Asaas, gateways de pagamento, redes sociais) abrem fora da WebView
    return true;
  }

  Future<void> _handleBackNavigation() async {
    if (_webViewController != null && await _webViewController!.canGoBack()) {
      await _webViewController!.goBack();
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressed == null || now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
      _lastBackPressed = now;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Toque novamente para sair do LotoSmart'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackNavigation();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Stack(
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(_initialUrl)),
                pullToRefreshController: _pullToRefreshController,
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  domStorageEnabled: true,
                  databaseEnabled: true,
                  useShouldOverrideUrlLoading: true,
                  mediaPlaybackRequiresUserGesture: false,
                  supportZoom: false,
                  builtInZoomControls: false,
                  displayZoomControls: false,
                  applicationNameForUserAgent: AppConfig.userAgentTag,
                  thirdPartyCookiesEnabled: true,
                  cacheEnabled: true,
                  clearCache: false,
                  transparentBackground: false,
                ),
                onWebViewCreated: (controller) {
                  _webViewController = controller;

                  // Ponte JS -> Compartilhamento nativo do Android
                  controller.addJavaScriptHandler(
                    handlerName: 'shareContent',
                    callback: (args) async {
                      if (args.isNotEmpty && args.first is Map) {
                        final map = args.first as Map;
                        final title = map['title']?.toString() ?? 'LotoSmart PRO';
                        final text = map['text']?.toString() ?? '';
                        if (text.isNotEmpty) {
                          await Share.share(text, subject: title);
                        }
                      }
                      return {'ok': true};
                    },
                  );
                },
                shouldOverrideUrlLoading: (controller, navigationAction) async {
                  final uri = navigationAction.request.url;
                  if (uri == null) return NavigationActionPolicy.ALLOW;

                  if (_shouldOpenExternally(uri)) {
                    try {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    } catch (e) {
                      debugPrint('[LotoSmart WebView] Não foi possível abrir URL externa: $e');
                    }
                    return NavigationActionPolicy.CANCEL;
                  }
                  return NavigationActionPolicy.ALLOW;
                },
                onLoadStart: (controller, url) {
                  if (_hasError) {
                    setState(() => _hasError = false);
                  }
                },
                onProgressChanged: (controller, progress) {
                  setState(() => _loadProgress = progress / 100.0);
                  if (progress == 100) {
                    _pullToRefreshController?.endRefreshing();
                  }
                },
                onLoadStop: (controller, url) async {
                  _pullToRefreshController?.endRefreshing();
                  if (!_initialPageLoaded && mounted) {
                    setState(() => _initialPageLoaded = true);
                  }
                  final token = await NotificationService.instance.refreshTokenIfNeeded();
                  await _injectFcmTokenToWeb(token ?? NotificationService.instance.currentToken);
                },
                onReceivedError: (controller, request, error) {
                  _pullToRefreshController?.endRefreshing();
                  if (request.isForMainFrame == true) {
                    setState(() {
                      _hasError = true;
                      _initialPageLoaded = true;
                    });
                  }
                },
              ),

              if (_loadProgress > 0 && _loadProgress < 1.0 && !_hasError && !_showSplash)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    value: _loadProgress,
                    minHeight: 3,
                    backgroundColor: Colors.transparent,
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF4F46E5)),
                  ),
                ),

              if (_hasError)
                OfflineScreen(
                  onRetry: () {
                    setState(() => _hasError = false);
                    _webViewController?.reload();
                  },
                ),

              if (_showSplash)
                LotterySplashOverlay(
                  isReadyToDismiss: _initialPageLoaded,
                  onDismissed: () {
                    if (mounted) {
                      setState(() => _showSplash = false);
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
