import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/env_config.dart';

class PushNotificationService {
  PushNotificationService._();

  static final instance = PushNotificationService._();

  static const _channel = AndroidNotificationChannel(
    'lumio_updates',
    'Lumio updates',
    description: 'Important class, account, and message updates.',
    importance: Importance.max,
  );

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  SupabaseClient? _client;
  Future<void>? _pendingTokenRegistration;
  String? _userId;
  String? _token;
  VoidCallback? _onNotificationTap;
  bool _initialized = false;

  Future<void> startForUser({
    required SupabaseClient client,
    required String userId,
    required VoidCallback onNotificationTap,
  }) async {
    if (!EnvConfig.pushNotificationsEnabled ||
        kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    _client = client;
    _onNotificationTap = onNotificationTap;
    if (!_initialized) {
      await _initialize();
    }
    if (_userId == userId) return;

    await _tokenRefreshSubscription?.cancel();
    _userId = userId;
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      return;
    }

    _tokenRefreshSubscription = FirebaseMessaging.instance.onRegistered.listen((
      token,
    ) {
      final currentUserId = _userId;
      if (currentUserId != null) {
        _pendingTokenRegistration = _registerToken(currentUserId, token)
            .catchError((Object error, StackTrace stackTrace) {
              _reportError(error, stackTrace);
            });
        unawaited(_pendingTokenRegistration!);
      }
    });
    await FirebaseMessaging.instance.register();

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) _onNotificationTap?.call();
  }

  Future<void> _initialize() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (_) => _onNotificationTap?.call(),
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: false,
          badge: false,
          sound: false,
        );

    _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
      unawaited(_showForegroundNotification(message).catchError(_reportError));
    });
    _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      (_) => _onNotificationTap?.call(),
    );
    _initialized = true;
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      id: message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch,
      title: notification.title,
      body: notification.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'lumio_updates',
          'Lumio updates',
          channelDescription: 'Important class, account, and message updates.',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: message.data['notification_id'] as String?,
    );
  }

  void _reportError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'Lumio push notifications',
      ),
    );
  }

  Future<void> _registerToken(String userId, String token) async {
    final client = _client;
    if (client == null) {
      throw StateError(
        'Push notifications have not been connected to Supabase.',
      );
    }
    await client.rpc(
      'register_user_push_token',
      params: {
        'p_token': token,
        'p_platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      },
    );
    _token = token;
    _userId = userId;
  }

  Future<void> unregisterCurrentDevice() async {
    final client = _client;
    if (!EnvConfig.pushNotificationsEnabled || client == null) {
      return;
    }
    await _pendingTokenRegistration;
    final token = _token;
    if (token != null) {
      await client.rpc(
        'unregister_user_push_token',
        params: {'p_token': token},
      );
    }
    _token = null;
    _userId = null;
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
  }

  Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
  }
}
