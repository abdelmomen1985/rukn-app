import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/api.dart';
import '../firebase_options.dart';

/// Order push notifications, the customer-side twin of the staff app's push
/// (rukn-staff-app `lib/push_service.dart`).
///
/// - FCM token, permission, the Android channel `orders`, foreground display.
/// - Registers this phone for the signed-in customer with rukn-admin
///   (`POST /store/customer-devices`, see rukn-admin `docs/features/customer-app-push.md`)
///   and unregisters it on sign-out.
/// - Every push carries `data.route`, the app screen to open (e.g. `/orders/order_123`).
///   However the user taps it (app closed, in the background or open) it ends up in
///   [openRoute], which the app listens to.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static const channelId = 'orders';
  static const _channelName = 'الطلبات · Orders';

  final _local = FlutterLocalNotificationsPlugin();

  /// False when Firebase is not configured in this build, or on web.
  bool enabled = false;

  /// The app route a tapped notification asks to open. The app consumes and clears it.
  final ValueNotifier<String?> openRoute = ValueNotifier(null);

  /// Who this phone is registered for, and in which language — to skip repeat calls.
  String? _registeredFor;
  String? _registeredToken;

  /// The last wanted state, replayed when FCM rotates the token.
  String? _customerId;
  String _locale = 'ar';
  Future<void> _queue = Future.value();

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
    } catch (e) {
      debugPrint('[push] Firebase not available: $e');
      return;
    }
    enabled = true;

    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => _open(r.payload),
      );
      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              _channelName,
              description: 'تحديثات الطلبات والشحن · Order and shipping updates',
              importance: Importance.high,
            ),
          );

      final messaging = FirebaseMessaging.instance;
      // iOS shows a push in the foreground only when told to; Android never does — see onMessage.
      await messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data['route'] as String?));
      messaging.onTokenRefresh.listen((_) {
        _registeredFor = null;
        sync(customerId: _customerId, locale: _locale);
      });

      // Cold start from a tapped push (FCM-shown) or a tapped local notification.
      final initial = await messaging.getInitialMessage();
      if (initial != null) _open(initial.data['route'] as String?);
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) _open(launch!.notificationResponse?.payload);
    } catch (e) {
      debugPrint('[push] init failed: $e');
    }
  }

  /// Bring the server in line with who is signed in. Called whenever the customer or the
  /// language changes; cheap when nothing did. Calls run one at a time, in order.
  Future<void> sync({required String? customerId, required String locale}) {
    _customerId = customerId;
    _locale = locale;
    return _queue = _queue.then((_) => _sync(customerId, locale)).catchError((Object e) {
      debugPrint('[push] sync failed: $e');
    });
  }

  Future<void> _sync(String? customerId, String locale) async {
    if (!enabled) return;
    if (customerId == null) {
      final token = _registeredToken;
      _registeredFor = null;
      _registeredToken = null;
      if (token != null) {
        await Api.post('/store/customer-devices/unregister', {'token': token});
      }
      return;
    }
    final key = '$customerId|$locale';
    if (_registeredFor == key) return;

    // Asked once the customer is signed in: the pushes are about their orders.
    await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
    final token = await this.token();
    if (token == null) return;
    final info = await PackageInfo.fromPlatform();
    await Api.post('/store/customer-devices', {
      'token': token,
      'platform': Platform.isIOS ? 'ios' : 'android',
      'app_version': '${info.version}+${info.buildNumber}',
      'locale': locale,
    });
    _registeredFor = key;
    _registeredToken = token;
  }

  /// The FCM token, or null when push is off / not yet available. On iOS the APNs token has to
  /// arrive first; it can take a moment after the permission prompt.
  Future<String?> token() async {
    if (!enabled) return null;
    try {
      if (Platform.isIOS) {
        for (var i = 0; i < 10 && await FirebaseMessaging.instance.getAPNSToken() == null; i++) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('[push] no token: $e');
      return null;
    }
  }

  /// Whether the user allowed notifications for this app (false also when push is off).
  Future<bool> permitted() async {
    if (!enabled) return false;
    final s = await FirebaseMessaging.instance.getNotificationSettings();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Ask again (Android 13+ / iOS). Returns whether notifications are now allowed.
  Future<bool> requestPermission() async {
    if (!enabled) return false;
    await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
    _registeredFor = null;
    await sync(customerId: _customerId, locale: _locale);
    return permitted();
  }

  // --- settings (Profile → Notifications) ---------------------------------

  /// `{push_configured, categories: [{key, label: {ar, en}, enabled}]}`.
  Future<Map<String, dynamic>> settings() async {
    final token = await this.token();
    if (token == null) throw StateError('no token');
    return asMap(await Api.get('/store/customer-devices/me?token=${Uri.encodeQueryComponent(token)}'));
  }

  Future<Map<String, dynamic>> setCategory(String key, bool on) async {
    final token = await this.token();
    if (token == null) throw StateError('no token');
    return asMap(await Api.put('/store/customer-devices/me', {
      'token': token,
      'prefs': {key: on},
    }));
  }

  Future<void> sendTest() async {
    final token = await this.token();
    if (token == null) throw StateError('no token');
    await Api.post('/store/customer-devices/test', {'token': token});
  }

  // --- display & taps ------------------------------------------------------

  void _showForeground(RemoteMessage m) {
    if (!Platform.isAndroid) return; // iOS presents it itself (see init)
    final n = m.notification;
    if (n == null) return;
    _local.show(
      id: m.messageId.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_notification',
          color: Color(0xFF07352B),
        ),
      ),
      payload: m.data['route'] as String?,
    );
  }

  void _open(String? route) {
    if (route == null || !route.startsWith('/')) return;
    openRoute.value = route;
  }
}

/// Background / terminated messages: the system shows the notification itself (it carries a
/// `notification` block); a tap is picked up by [PushService] on launch. Nothing to do here but
/// make sure Firebase is up in this isolate.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}
