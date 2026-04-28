import 'package:flutter/foundation.dart';

/// Configuration for Socket.IO server connection.
/// Toggle `useSocketIO` to switch between Socket.IO and legacy Firebase RTDB.
class SocketConfig {
  SocketConfig._();

  /// Feature flag: when true, use Socket.IO server for game operations.
  /// When false, fall back to Firebase Realtime Database (legacy).
  static bool useSocketIO = true;

  /// Production server URL. Override at build time with
  /// `flutter build web --dart-define=PRODUCTION_URL=https://your-host.example`
  static const String productionUrl = String.fromEnvironment(
    'PRODUCTION_URL',
    defaultValue: 'https://allin-poker-server.up.railway.app',
  );

  /// Local development server URL.
  static const String devUrl = String.fromEnvironment(
    'DEV_URL',
    defaultValue: 'http://127.0.0.1:3030',
  );

  /// Force production URL even in debug/profile builds.
  /// `--dart-define=FORCE_PROD=true`
  static const bool _forceProd = bool.fromEnvironment('FORCE_PROD');

  /// Socket.IO server URL — web release builds hit production, all other
  /// builds (web debug, native desktop, native mobile dev) use the local
  /// dev server unless `--dart-define=FORCE_PROD=true` is passed.
  static String get serverUrl {
    if (_forceProd) return productionUrl;
    if (kIsWeb && kReleaseMode) return productionUrl;
    return devUrl;
  }
}
