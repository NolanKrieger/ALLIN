/// Configuration for Socket.IO server connection.
/// Toggle `useSocketIO` to switch between Socket.IO and legacy Firebase RTDB.
class SocketConfig {
  SocketConfig._();

  /// Feature flag: when true, use Socket.IO server for game operations.
  /// When false, fall back to Firebase Realtime Database (legacy).
  static bool useSocketIO = true;

  /// Socket.IO server URL.
  /// Change this to your deployed server URL in production.
  static const String serverUrl = 'http://127.0.0.1:3001';
}
