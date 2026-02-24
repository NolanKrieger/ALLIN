import 'package:http/http.dart' as http;

/// Centralized Firebase configuration constants.
///
/// All services should reference these constants instead of
/// hardcoding Firebase URLs or project identifiers.
class FirebaseConfig {
  FirebaseConfig._(); // Prevent instantiation

  /// Firebase Realtime Database URL (single source of truth).
  static const String databaseUrl = 'https://allin-d0e2d-default-rtdb.firebaseio.com';

  /// Default HTTP request timeout for Firebase REST API calls.
  static const Duration httpTimeout = Duration(seconds: 15);

  /// Convenience: HTTP GET with standard timeout.
  static Future<http.Response> httpGet(Uri url, {Map<String, String>? headers}) {
    return http.get(url, headers: headers).timeout(httpTimeout);
  }

  /// Convenience: HTTP PUT with standard timeout.
  static Future<http.Response> httpPut(Uri url, {Map<String, String>? headers, Object? body}) {
    return http.put(url, headers: headers, body: body).timeout(httpTimeout);
  }

  /// Convenience: HTTP PATCH with standard timeout.
  static Future<http.Response> httpPatch(Uri url, {Map<String, String>? headers, Object? body}) {
    return http.patch(url, headers: headers, body: body).timeout(httpTimeout);
  }

  /// Convenience: HTTP DELETE with standard timeout.
  static Future<http.Response> httpDelete(Uri url, {Map<String, String>? headers}) {
    return http.delete(url, headers: headers).timeout(httpTimeout);
  }
}
