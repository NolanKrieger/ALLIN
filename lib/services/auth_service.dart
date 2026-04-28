import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import '../config/socket_config.dart';
import 'user_preferences.dart';

/// Result from server-side authentication (used for Windows)
class ServerAuthResult {
  final String uid;
  final String idToken;
  final String refreshToken;
  final String displayName;

  ServerAuthResult({
    required this.uid,
    required this.idToken,
    required this.refreshToken,
    required this.displayName,
  });
}

/// Service for handling Firebase Authentication
/// Uses username + password authentication (internally uses email auth with generated emails)
/// On Windows, routes through the game server's HTTP endpoints instead of Firebase SDK
class AuthService {
  // Lazy-initialize to avoid accessing Firebase on Windows before it's ready
  FirebaseAuth? _auth;
  FirebaseFirestore? _firestore;

  FirebaseAuth get _authInstance {
    _auth ??= FirebaseAuth.instance;
    return _auth!;
  }

  FirebaseFirestore get _firestoreInstance {
    _firestore ??= FirebaseFirestore.instance;
    return _firestore!;
  }

  // Domain for auto-generated emails from usernames
  static const String _emailDomain = 'allin.app';

  /// Check if running on desktop platform (not web)
  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS);

  /// Check if running as native Windows app (not web-on-Windows)
  static bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Get current user (returns null on Windows since Firebase SDK is disabled)
  User? get currentUser => _isWindows ? null : _authInstance.currentUser;

  /// Check if user is logged in
  bool get isLoggedIn => currentUser != null;

  /// Stream of auth state changes with error handling for desktop platforms.
  Stream<User?> get authStateChanges {
    if (_isWindows) {
      return Stream.value(null);
    }
    if (_isDesktop) {
      return _authInstance.authStateChanges().handleError((error) {
        debugPrint('Auth state stream error (suppressed): $error');
      });
    }
    return _authInstance.authStateChanges();
  }

  /// Convert username to internal email format
  String _usernameToEmail(String username) {
    return '${username.toLowerCase().trim()}@$_emailDomain';
  }

  // ─── Windows auth (via game server HTTP endpoints) ─────────────

  /// Register a new account via the game server (Windows)
  /// The server creates the Firebase Auth account + Firestore doc
  Future<ServerAuthResult> registerOnWindows({
    required String username,
    required String password,
  }) async {
    final serverUrl = SocketConfig.serverUrl;
    final response = await http.post(
      Uri.parse('$serverUrl/api/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    ).timeout(const Duration(seconds: 10));

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      final result = ServerAuthResult(
        uid: data['uid'],
        idToken: data['idToken'],
        refreshToken: data['refreshToken'],
        displayName: data['displayName'],
      );

      // Cache locally (include password for auto-login on next launch)
      await UserPreferences.setUsername(username);
      await UserPreferences.setCachedUid(result.uid);
      await UserPreferences.setRefreshToken(result.refreshToken);
      await UserPreferences.setCachedPassword(password);

      return result;
    } else {
      throw Exception(data['error'] ?? 'Registration failed');
    }
  }

  /// Sign in via the game server (Windows)
  Future<ServerAuthResult> signInOnWindows({
    required String username,
    required String password,
  }) async {
    final serverUrl = SocketConfig.serverUrl;
    final response = await http.post(
      Uri.parse('$serverUrl/api/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    ).timeout(const Duration(seconds: 10));

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final result = ServerAuthResult(
        uid: data['uid'],
        idToken: data['idToken'],
        refreshToken: data['refreshToken'],
        displayName: data['displayName'],
      );

      // Cache locally (include password for auto-login on next launch)
      await UserPreferences.setUsername(result.displayName);
      await UserPreferences.setCachedUid(result.uid);
      await UserPreferences.setRefreshToken(result.refreshToken);
      await UserPreferences.setCachedPassword(password);

      return result;
    } else {
      throw Exception(data['error'] ?? 'Login failed');
    }
  }

  /// Refresh the ID token using a stored refresh token (Windows)
  /// Returns a fresh idToken for socket auth, or null if refresh failed
  Future<String?> refreshIdToken() async {
    final refreshToken = await UserPreferences.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;

    try {
      final serverUrl = SocketConfig.serverUrl;
      final response = await http.post(
        Uri.parse('$serverUrl/api/refresh-token'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': refreshToken}),
      ).timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        // Update stored refresh token (it may have been rotated)
        await UserPreferences.setRefreshToken(data['refreshToken']);
        return data['idToken'] as String;
      }
    } catch (e) {
      debugPrint('Token refresh failed: $e');
    }
    return null;
  }

  // ─── Non-Windows auth (Firebase SDK) ───────────────────────────

  /// Sign in anonymously (for dev/testing only)
  Future<UserCredential> signInAnonymously() async {
    if (_isWindows) throw Exception('Firebase is disabled on Windows');
    return await _authInstance.signInAnonymously();
  }

  /// Sign in with username and password
  Future<UserCredential> signInWithUsername({
    required String username,
    required String password,
  }) async {
    if (_isWindows) throw Exception('Firebase is disabled on Windows');
    final email = _usernameToEmail(username);
    return await _authInstance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Register with username and password
  /// Creates Firebase auth account and stores username in Firestore
  Future<UserCredential> registerWithUsername({
    required String username,
    required String password,
  }) async {
    final email = _usernameToEmail(username);

    // Check if username is already taken in Firestore
    // Wrapped in try-catch: if Firestore query fails (e.g. security rules
    // block unauthenticated reads), skip the check and let Firebase Auth's
    // email uniqueness constraint handle duplicates instead.
    try {
      final existing = await _firestoreInstance
          .collection('users')
          .where('usernameLower', isEqualTo: username.toLowerCase().trim())
          .get();

      if (existing.docs.isNotEmpty) {
        throw Exception('Username already taken');
      }
    } catch (e) {
      // Re-throw "already taken" so the UI can show the right message
      if (e.toString().contains('already taken')) rethrow;
      debugPrint('Firestore username check failed (proceeding anyway): $e');
    }

    // Create Firebase auth account
    final credential = await _authInstance.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    if (credential.user != null) {
      try {
        await credential.user!.updateDisplayName(username);

        // Store user data in Firestore
        await _firestoreInstance.collection('users').doc(credential.user!.uid).set({
          'username': username,
          'usernameLower': username.toLowerCase().trim(),
          'chips': 1000,
          'gems': 100,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Cache credentials locally for auto-login
        await UserPreferences.setUsername(username);
        await UserPreferences.setCachedUid(credential.user!.uid);
        await UserPreferences.setCachedPassword(password);
      } catch (e) {
        // Firestore write failed - clean up the orphaned auth account
        try {
          await credential.user!.delete();
        } catch (_) {
          // Best effort cleanup
        }
        rethrow;
      }
    }

    return credential;
  }

  /// Sign in with email and password (for dev menu/testing)
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (_isWindows) throw Exception('Firebase is disabled on Windows');
    return await _authInstance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Register with email and password (for dev menu/testing)
  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    if (_isWindows) throw Exception('Firebase is disabled on Windows');
    final credential = await _authInstance.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    if (displayName != null && credential.user != null) {
      await credential.user!.updateDisplayName(displayName);
    }

    return credential;
  }

  /// Try to auto-login with cached credentials
  /// Returns true if login successful, false otherwise
  Future<bool> tryAutoLogin() async {
    if (!UserPreferences.hasSetUsername) return false;
    final cachedPassword = await UserPreferences.getCachedPassword();
    if (cachedPassword == null || cachedPassword.isEmpty) return false;

    try {
      final username = UserPreferences.username;
      await signInWithUsername(username: username, password: cachedPassword);
      return true;
    } catch (e) {
      // Auto-login failed - credentials may be invalid
      return false;
    }
  }

  /// Update display name
  Future<void> updateDisplayName(String displayName) async {
    await currentUser?.updateDisplayName(displayName);
  }

  /// Sign out and clear local user data (DEV ONLY)
  Future<void> signOut() async {
    await UserPreferences.clearAllUserData();
    if (!_isWindows) {
      await _authInstance.signOut();
    }
  }

  /// Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    if (_isWindows) throw Exception('Firebase is disabled on Windows');
    await _authInstance.sendPasswordResetEmail(email: email);
  }
}
