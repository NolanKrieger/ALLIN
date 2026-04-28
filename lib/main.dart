import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'config/theme.dart';
import 'config/routes.dart';
import 'config/socket_config.dart';
import 'providers/app_state.dart';
import 'providers/user_session_provider.dart';
import 'providers/balance_provider.dart';
import 'providers/friends_provider.dart';
import 'services/auth_service.dart';
import 'services/user_preferences.dart';
import 'services/currency_service.dart';
import 'services/game_service.dart';
import 'services/user_service.dart';
import 'services/purchase_service.dart';
import 'services/ads_service.dart';
import 'screens/home_screen.dart';

/// Check if running on desktop platform (Windows/Linux/macOS)
/// Excludes web even when the browser runs on a desktop OS.
bool get isDesktopPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS);

/// Check if running as a native Windows app (not web-on-Windows)
bool get isWindowsPlatform => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

/// Whether Firebase is available (disabled on Windows due to native threading bugs)
bool get isFirebaseEnabled => !isWindowsPlatform;

/// URL query params captured early in main(), before Flutter's router can strip them.
/// Used for web auto-login via ?autoUser=X&autoPass=Y
Map<String, String> _webQueryParams = const {};

/// Custom scroll behavior that enables mouse drag on web
class AppScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Capture URL query params NOW, before runApp/MaterialApp's router
  // replaces the browser URL and strips them.
  if (kIsWeb) {
    _webQueryParams = Map.of(Uri.base.queryParameters);
    debugPrint('Web URL params captured: $_webQueryParams');
  }

  // Firebase is initialized lazily in _AuthCheckScreen (after runApp)
  // to ensure the engine message loop is fully running before the
  // Firebase C++ SDK spawns worker threads. Initializing here (before
  // runApp) causes debug-mode abort() on Windows.

  await UserPreferences.init();

  // Initialize CurrencyService with SharedPreferences
  final prefs = await SharedPreferences.getInstance();
  await CurrencyService.init(prefs);

  // Monetization services — safe no-ops on web/desktop.
  // Run concurrently; don't block app startup if either fails.
  unawaited(PurchaseService.instance.init());
  unawaited(AdsService.instance.init());

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => UserSessionProvider()),
        ChangeNotifierProvider(create: (_) => BalanceProvider()),
        ChangeNotifierProvider(create: (_) => FriendsProvider()),
      ],
      child: Consumer<AppState>(
        builder: (context, appState, _) {
          return MaterialApp(
            title: 'ALLIN_HOTRELOAD_5555',
            debugShowCheckedModeBanner: false,

            // Enable mouse drag gestures on web
            scrollBehavior: AppScrollBehavior(),

            // Theming
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: appState.themeMode,

            // Start with splash screen that checks auth state
            home: const _AuthCheckScreen(),
            routes: AppRoutes.routes,
            onGenerateRoute: AppRoutes.onGenerateRoute,
          );
        },
      ),
    );
  }
}

/// Splash screen that checks authentication and syncs user data
class _AuthCheckScreen extends StatefulWidget {
  const _AuthCheckScreen();

  @override
  State<_AuthCheckScreen> createState() => _AuthCheckScreenState();
}

class _AuthCheckScreenState extends State<_AuthCheckScreen> {
  @override
  void initState() {
    super.initState();
    // Use post frame callback to avoid navigation while building
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuthAndNavigate();
    });
  }

  void _goToHome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  /// Dev-only: auto-login (or register) with dart-define / URL-param credentials.
  /// Uses the game server's HTTP auth endpoints on ALL platforms (avoids
  /// Firestore security-rule issues with client-side registration).
  Future<void> _autoLogin(String username, String password) async {
    final authService = AuthService();

    try {
      debugPrint('Auto-login: attempting for "$username" (kIsWeb=$kIsWeb)');

      // --- Step 1: authenticate via server HTTP endpoints (works everywhere) ---
      ServerAuthResult? result;
      const retryDelays = [Duration(seconds: 2), Duration(seconds: 3), Duration(seconds: 5)];

      for (var attempt = 0; attempt <= retryDelays.length; attempt++) {
        if (attempt > 0) {
          debugPrint('Auto-login: retry $attempt/${retryDelays.length}...');
          await Future.delayed(retryDelays[attempt - 1]);
        }

        try {
          result = await authService.signInOnWindows(username: username, password: password);
          debugPrint('Auto-login: server sign-in OK');
          break;
        } catch (signInErr) {
          debugPrint('Auto-login: server sign-in failed ($signInErr), trying register...');
          try {
            result = await authService.registerOnWindows(username: username, password: password);
            debugPrint('Auto-login: server register OK');
            break;
          } catch (registerErr) {
            final errStr = registerErr.toString().toLowerCase();
            if (attempt < retryDelays.length &&
                (errStr.contains('connection') || errStr.contains('socket') ||
                 errStr.contains('timeout') || errStr.contains('xmlhttprequest'))) {
              debugPrint('Auto-login: server unreachable, will retry...');
              continue;
            }
            rethrow;
          }
        }
      }

      if (result == null) throw Exception('Auto-login failed after retries');

      // --- Step 2: on web, also sign in client-side Firebase (best-effort) ---
      if (kIsWeb) {
        try {
          await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
          await authService.signInWithUsername(username: username, password: password);
          debugPrint('Auto-login: Firebase client sign-in OK');
        } catch (e) {
          debugPrint('Auto-login: Firebase client sign-in skipped ($e)');
        }
      }

      // --- Step 3: connect socket and go home ---
      if (mounted) {
        context.read<UserSessionProvider>().refresh();
        await _connectGameSocket(
          authToken: result.idToken,
          uid: result.uid,
          displayName: result.displayName,
        );
        _goToHome();
      }
    } catch (e, stack) {
      debugPrint('Auto-login FAILED for "$username": $e');
      debugPrint('$stack');
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/username-setup');
      }
    }
  }

  /// Connect to the Socket.IO game server if enabled
  Future<void> _connectGameSocket({String? authToken, String? uid, String? displayName}) async {
    if (!SocketConfig.useSocketIO) return;
    try {
      GameService().connectSocket(
        authToken: authToken,
        uid: uid,
        displayName: displayName,
      );
    } catch (e) {
      debugPrint('Socket connection error: $e');
    }
  }

  Future<void> _checkAuthAndNavigate() async {
    try {
      // --- Dev auto-login via --dart-define or URL query params (web) ---
      const autoUser = String.fromEnvironment('AUTO_LOGIN_USER');
      const autoPass = String.fromEnvironment('AUTO_LOGIN_PASS');

      // On web, also check URL query params (?autoUser=X&autoPass=Y)
      // Uses params captured early in main() before the router strips them
      String effectiveUser = autoUser;
      String effectivePass = autoPass;
      if (kIsWeb && effectiveUser.isEmpty) {
        effectiveUser = _webQueryParams['autoUser'] ?? '';
        effectivePass = _webQueryParams['autoPass'] ?? '';
      }

      debugPrint('Auto-login check: user="${effectiveUser.isEmpty ? "(empty)" : effectiveUser}"');

      if (effectiveUser.isNotEmpty && effectivePass.isNotEmpty) {
        await _autoLogin(effectiveUser, effectivePass);
        return;
      }

      // On Windows, skip Firebase SDK due to native threading bugs.
      // Auth is handled via the game server's HTTP endpoints instead.
      if (isWindowsPlatform) {
        debugPrint('Windows detected: Using server-proxied auth (Firebase SDK disabled)');
        await Future.delayed(const Duration(milliseconds: 500));

        if (UserPreferences.hasSetUsername && mounted) {
          final authService = AuthService();

          // Try refreshing the stored token first
          String? idToken = await authService.refreshIdToken();

          // If token refresh failed, try cached password sign-in
          if (idToken == null) {
            debugPrint('Token refresh failed, trying cached password login');
            final cachedPassword = await UserPreferences.getCachedPassword();
            if (cachedPassword != null && cachedPassword.isNotEmpty) {
              try {
                final result = await authService.signInOnWindows(
                  username: UserPreferences.username,
                  password: cachedPassword,
                );
                idToken = result.idToken;
              } catch (e) {
                debugPrint('Cached password login also failed: $e');
              }
            }
          }

          if (idToken != null && mounted) {
            // Sync the provider so the rest of the app sees the login state
            context.read<UserSessionProvider>().refresh();
            await _connectGameSocket(
              authToken: idToken,
              uid: UserPreferences.cachedUid,
              displayName: UserPreferences.username,
            );
            _goToHome();
          } else if (mounted) {
            // Both methods failed - redirect to login/setup
            debugPrint('All auto-login methods failed, redirecting to setup');
            await UserPreferences.clearAllUserData();
            Navigator.of(context).pushReplacementNamed('/username-setup');
          }
        } else if (mounted) {
          Navigator.of(context).pushReplacementNamed('/username-setup');
        }
        return;
      }

      // Non-Windows platforms: Initialize Firebase normally
      try {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      } catch (e) {
        debugPrint('Firebase init error: $e');
      }

      // Add delay to let Firebase Auth settle on desktop platforms
      // This helps avoid threading issues with the native plugin
      if (defaultTargetPlatform == TargetPlatform.linux || defaultTargetPlatform == TargetPlatform.macOS) {
        await Future.delayed(const Duration(milliseconds: 1500));
      }

      final auth = FirebaseAuth.instance;
      final userService = UserService();

      // Check if already signed in
      if (auth.currentUser != null) {
        // User is already signed in - sync their data from Firestore
        final needsSetup = await userService.needsUsernameSetup();

        if (mounted) {
          if (needsSetup) {
            // User has auth but no username (shouldn't happen normally)
            Navigator.of(context).pushReplacementNamed('/username-setup');
          } else {
            // Sync data and go to home
            await userService.syncAllUserData();
            if (mounted) {
              context.read<UserSessionProvider>().refresh();
              final token = await auth.currentUser?.getIdToken();
              await _connectGameSocket(
                authToken: token,
                uid: auth.currentUser?.uid,
                displayName: auth.currentUser?.displayName ?? UserPreferences.username,
              );
              _goToHome();
            }
          }
        }
        return;
      }

      // Not signed in - check if we have cached credentials for auto-login
      final cachedPassword = await UserPreferences.getCachedPassword();
      if (UserPreferences.hasSetUsername && cachedPassword != null) {
        // Try auto-login with cached credentials
        try {
          final username = UserPreferences.username;
          final password = cachedPassword;
          await auth.signInWithEmailAndPassword(
            email: '${username.toLowerCase()}@allin.app',
            password: password,
          );
          // Auto-login successful - sync and go home
          await userService.syncAllUserData();
          if (mounted) {
            context.read<UserSessionProvider>().refresh();
            final token = await auth.currentUser?.getIdToken();
            await _connectGameSocket(
              authToken: token,
              uid: auth.currentUser?.uid,
              displayName: auth.currentUser?.displayName ?? UserPreferences.username,
            );
            _goToHome();
          }
          return;
        } catch (e) {
          // Auto-login failed - clear cached data and go to setup
          await UserPreferences.clearAllUserData();
        }
      }

      // No valid session - go to username setup (create account)
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/username-setup');
      }
    } catch (e) {
      // Handle any Firebase Auth errors gracefully
      // On error, still navigate to setup screen
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/username-setup');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFFD4AF37), Color(0xFFB8860B)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
                    blurRadius: 30,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: const Icon(Icons.casino, color: Colors.white, size: 50),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(
              color: Color(0xFFD4AF37),
              strokeWidth: 2,
            ),
          ],
        ),
      ),
    );
  }
}
