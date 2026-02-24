import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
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
import 'services/user_service.dart';
import 'services/game_service.dart';
import 'screens/home_screen.dart';

/// Check if running on desktop platform (Windows/Linux/macOS)
bool get isDesktopPlatform =>
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Check if running on Windows (which has severe Firebase threading bugs)
bool get isWindowsPlatform => defaultTargetPlatform == TargetPlatform.windows;

/// Whether Firebase is available (disabled on Windows due to native threading bugs)
bool get isFirebaseEnabled => !isWindowsPlatform;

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

  // Firebase is initialized lazily in _AuthCheckScreen (after runApp)
  // to ensure the engine message loop is fully running before the
  // Firebase C++ SDK spawns worker threads. Initializing here (before
  // runApp) causes debug-mode abort() on Windows.

  await UserPreferences.init();

  // Initialize CurrencyService with SharedPreferences
  final prefs = await SharedPreferences.getInstance();
  await CurrencyService.init(prefs);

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
      // On Windows, skip Firebase SDK due to native threading bugs.
      // Auth is handled via the game server's HTTP endpoints instead.
      if (isWindowsPlatform) {
        debugPrint('Windows detected: Using server-proxied auth (Firebase SDK disabled)');
        await Future.delayed(const Duration(milliseconds: 500));

        if (UserPreferences.hasSetUsername && mounted) {
          // Try auto-login by refreshing the stored token
          final authService = AuthService();
          final idToken = await authService.refreshIdToken();

          if (idToken != null) {
            // Token refreshed - connect with real Firebase auth
            await _connectGameSocket(
              authToken: idToken,
              uid: UserPreferences.cachedUid,
              displayName: UserPreferences.username,
            );
            _goToHome();
          } else {
            // Refresh token expired or missing - need to re-authenticate
            debugPrint('Token refresh failed, redirecting to login');
            await UserPreferences.clearAllUserData();
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/username-setup');
            }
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
