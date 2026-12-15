import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

/// Handler obrigatório top-level para mensagens recebidas com o app em segundo plano ou fechado
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    debugPrint('[LotoSmart Push] Mensagem em background recebida: ${message.messageId}');
  } catch (e) {
    debugPrint('[LotoSmart Push] Erro no background handler: $e');
  }
}

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  bool _firebaseAvailable = false;
  String? _currentToken;
  String? _pendingInitialRoute;
  String? _lastError;

  void Function(String token)? onTokenUpdated;
  void Function(String route)? onRouteOpened;

  String? get currentToken => _currentToken;
  String? get lastError => _lastError;

  /// Consome a rota pendente caso o app tenha sido aberto pelo toque em uma notificação (terminated state)
  String? consumePendingRoute() {
    final route = _pendingInitialRoute;
    _pendingInitialRoute = null;
    return route;
  }

  Future<void> initialize() async {
    await _initLocalNotifications();

    try {
      await Firebase.initializeApp();
      _firebaseAvailable = true;
    } catch (e) {
      _firebaseAvailable = false;
      _lastError = 'Firebase.initializeApp falhou: $e';
      debugPrint('[LotoSmart Push] $_lastError');
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final messaging = FirebaseMessaging.instance;

    // Captura token FCM inicial (com fallback de retentativa)
    await refreshTokenIfNeeded();

    // Monitora renovações automáticas do token FCM
    messaging.onTokenRefresh.listen((newToken) {
      _currentToken = newToken;
      onTokenUpdated?.call(newToken);
    });

    // Mensagem recebida com o aplicativo aberto (Foreground)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showForegroundNotification(message);
    });

    // Usuário tocou na notificação com o app em segundo plano (Background)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final route = message.data['route']?.toString();
      if (route != null && route.isNotEmpty) {
        onRouteOpened?.call(route);
      }
    });

    // Usuário abriu o app fechado tocando na notificação (Terminated)
    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      final route = initialMessage.data['route']?.toString();
      if (route != null && route.isNotEmpty) {
        _pendingInitialRoute = route;
      }
    }
  }

  Future<void> requestPermissionsAfterLaunch() async {
    try {
      final status = await Permission.notification.status;
      if (!status.isGranted) {
        await Permission.notification.request();
      }
      if (_firebaseAvailable) {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        await refreshTokenIfNeeded();
      }
    } catch (e) {
      debugPrint('[LotoSmart Push] Aviso ao solicitar permissão de notificação: $e');
    }
  }

  Future<String?> refreshTokenIfNeeded() async {
    if (!_firebaseAvailable) return null;
    if (_currentToken != null && _currentToken!.isNotEmpty) return _currentToken;
    try {
      _currentToken = await FirebaseMessaging.instance.getToken();
      if (_currentToken != null && _currentToken!.isNotEmpty) {
        _lastError = null;
        debugPrint('[LotoSmart Push] Token FCM obtido com sucesso.');
        onTokenUpdated?.call(_currentToken!);
      }
    } catch (e) {
      _lastError = 'getToken falhou: $e';
      debugPrint('[LotoSmart Push] $_lastError');
    }
    return _currentToken;
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        if (details.payload == null || details.payload!.isEmpty) return;
        try {
          final Map<String, dynamic> data = jsonDecode(details.payload!);
          final route = data['route']?.toString();
          if (route != null && route.isNotEmpty) {
            onRouteOpened?.call(route);
          }
        } catch (_) {}
      },
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      const channels = [
        AndroidNotificationChannel(
          'lotosmart_bets',
          'Conferência de Apostas',
          description: 'Alertas imediatos quando suas apostas forem conferidas.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
        AndroidNotificationChannel(
          'lotosmart_offers',
          'Ofertas e Promoções',
          description: 'Condições especiais e novidades do LotoSmart PRO.',
          importance: Importance.high,
          playSound: true,
        ),
        AndroidNotificationChannel(
          'lotosmart_default',
          'Avisos Gerais',
          description: 'Notificações gerais do sistema LotoSmart PRO.',
          importance: Importance.high,
          playSound: true,
        ),
      ];

      for (final ch in channels) {
        await androidPlugin.createNotificationChannel(ch);
      }
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString() ?? 'LotoSmart PRO';
    final body = notification?.body ?? message.data['body']?.toString() ?? '';
    final channelId = notification?.android?.channelId ??
        (message.data['type'] == 'bet_checked'
            ? 'lotosmart_bets'
            : (message.data['type'] == 'offer_campaign' ? 'lotosmart_offers' : 'lotosmart_default'));

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelId == 'lotosmart_bets'
          ? 'Conferência de Apostas'
          : (channelId == 'lotosmart_offers' ? 'Ofertas e Promoções' : 'Avisos Gerais'),
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      NotificationDetails(android: androidDetails),
      payload: jsonEncode(message.data),
    );
  }

  bool get isFirebaseAvailable => _firebaseAvailable;
}
