import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';

/// Firebase Cloud Messaging wrapper. When the app is built without
/// google-services.json Firebase fails to start and everything here is a no-op.
class PushService {
  PushService._();
  static final instance = PushService._();

  /// Set when this phone is registered as a pro device (re-register on token refresh).
  static const proKey = 'push_pro_registered';
  /// The pro turned notifications off in the app.
  static const proOffKey = 'push_pro_off';

  bool enabled = false;
  String? token;
  Map<String, String>? _pending;

  final _opened = StreamController<Map<String, String>>.broadcast();
  final _foreground = StreamController<RemoteMessage>.broadcast();

  /// Notification taps while the app runs (or resumes from background).
  Stream<Map<String, String>> get opened => _opened.stream;
  /// Notifications received while the app is on screen (Android does not show them).
  Stream<RemoteMessage> get foreground => _foreground.stream;

  /// The tap that launched the app, consumed once the first screen is ready.
  Map<String, String>? takePending() {
    final p = _pending;
    _pending = null;
    return p;
  }

  Future<void> init({Future<void> Function(String token)? onNewToken}) async {
    try {
      await Firebase.initializeApp();
    } catch (_) {
      return; // not configured in this build
    }
    enabled = true;
    final m = FirebaseMessaging.instance;
    FirebaseMessaging.onMessage.listen(_foreground.add);
    FirebaseMessaging.onMessageOpenedApp.listen((msg) => _opened.add(_strings(msg.data)));
    final initial = await m.getInitialMessage();
    if (initial != null) _pending = _strings(initial.data);
    m.onTokenRefresh.listen((t) {
      token = t;
      onNewToken?.call(t);
    });
    try {
      token = await m.getToken();
    } catch (_) {/* offline: retried by onTokenRefresh */}
  }

  /// Shows the Android 13+ permission dialog (once). Call at a meaningful moment.
  Future<bool> askPermission() async {
    if (!enabled) return false;
    try {
      final s = await FirebaseMessaging.instance.requestPermission();
      return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  static Map<String, String> _strings(Map<String, dynamic> d) => d.map((k, v) => MapEntry(k, '$v'));
}

/// Language for server-side notification texts: the app choice, else the phone, else Arabic.
String pushLang(SharedPreferences prefs) {
  final chosen = prefs.getString('app_lang');
  if (chosen != null && supportedLangs.contains(chosen)) return chosen;
  final device = PlatformDispatcher.instance.locale.languageCode;
  return supportedLangs.contains(device) ? device : 'ar';
}
