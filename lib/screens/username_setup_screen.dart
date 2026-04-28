import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../config/socket_config.dart';
import '../providers/user_session_provider.dart';
import '../services/auth_service.dart';
import '../services/game_service.dart';
import '../services/user_service.dart';
import 'home_screen.dart';

/// Screen for creating account with username and password on first launch
class UsernameSetupScreen extends StatefulWidget {
  const UsernameSetupScreen({super.key});

  @override
  State<UsernameSetupScreen> createState() => _UsernameSetupScreenState();
}

class _UsernameSetupScreenState extends State<UsernameSetupScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _isLoginMode = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final username = _usernameController.text.trim();
      final password = _passwordController.text;

      String? socketAuthToken;
      String? socketUid;
      String socketDisplayName = username;

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
        if (_isLoginMode) {
          final result = await _authService.signInOnWindows(
            username: username,
            password: password,
          );
          socketAuthToken = result.idToken;
          socketUid = result.uid;
          socketDisplayName = result.displayName;
        } else {
          final result = await _authService.registerOnWindows(
            username: username,
            password: password,
          );
          socketAuthToken = result.idToken;
          socketUid = result.uid;
          socketDisplayName = result.displayName;
        }
      } else {
        if (_isLoginMode) {
          await _authService.signInWithUsername(
            username: username,
            password: password,
          );
        } else {
          await _authService.registerWithUsername(
            username: username,
            password: password,
          );
        }

        await UserService().syncAllUserData();

        final user = FirebaseAuth.instance.currentUser;
        socketAuthToken = await user?.getIdToken();
        socketUid = user?.uid;
        socketDisplayName = user?.displayName ?? username;
      }

      // Update the provider so the rest of the app sees the login state
      if (mounted) {
        context.read<UserSessionProvider>().refresh();
      }

      // Connect to game server
      if (SocketConfig.useSocketIO && mounted) {
        try {
          GameService().connectSocket(
            authToken: socketAuthToken,
            uid: socketUid,
            displayName: socketDisplayName,
          );
        } catch (e) {
          debugPrint('Socket connection error: $e');
        }
      }

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } catch (e) {
      debugPrint('Auth error: $e');
      if (mounted) {
        String errorMsg;
        final errorStr = e.toString().toLowerCase();
        if (_isLoginMode) {
          if (errorStr.contains('invalid') || errorStr.contains('not_found') || errorStr.contains('wrong-password')) {
            errorMsg = 'Invalid username or password.';
          } else if (errorStr.contains('connection') || errorStr.contains('socket') || errorStr.contains('timeout')) {
            errorMsg = 'Cannot reach game server. Is it running?';
          } else {
            errorMsg = 'Error signing in. Please try again.';
          }
        } else {
          if (errorStr.contains('already taken') || errorStr.contains('email-already-in-use')) {
            errorMsg = 'Username already taken. Try another one!';
          } else if (errorStr.contains('weak-password')) {
            errorMsg = 'Password is too weak. Use at least 6 characters.';
          } else if (errorStr.contains('connection') || errorStr.contains('socket') || errorStr.contains('timeout')) {
            errorMsg = 'Cannot reach game server. Is it running?';
          } else {
            errorMsg = 'Error creating account. Please try again.';
          }
        }
        // In debug mode, append the actual error for easier diagnosis
        if (kDebugMode && !errorStr.contains('already taken')) {
          errorMsg += '\n(Debug: $e)';
        }
        setState(() => _errorMessage = errorMsg);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo/Icon - minimal style
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      _isLoginMode ? Icons.login_outlined : Icons.person_add_outlined,
                      color: Colors.white.withValues(alpha: 0.6),
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Welcome text
                  Text(
                    _isLoginMode ? 'Sign In' : 'Create Account',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isLoginMode
                        ? 'Enter your username and password'
                        : 'Choose a username and password',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Error message
                  if (_errorMessage != null) ...[
                    Container(
                      constraints: const BoxConstraints(maxWidth: 340),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.red.withValues(alpha: 0.8), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(color: Colors.red.withValues(alpha: 0.9), fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Username input
                  Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: TextFormField(
                      controller: _usernameController,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 15),
                      decoration: _inputDecoration(
                        hintText: 'Username',
                        prefixIcon: Icons.person_outline,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a username';
                        }
                        if (value.trim().length < 3) {
                          return 'Username must be at least 3 characters';
                        }
                        if (value.trim().length > 20) {
                          return 'Username must be 20 characters or less';
                        }
                        if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value.trim())) {
                          return 'Only letters, numbers, and underscores';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Password input
                  Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 15),
                      decoration: _inputDecoration(
                        hintText: 'Password',
                        prefixIcon: Icons.lock_outline,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: Colors.white.withValues(alpha: 0.3),
                            size: 20,
                          ),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a password';
                        }
                        if (value.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Hint
                  Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Text(
                      'Remember your password to sign in on other devices',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.3),
                        fontSize: 11,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Submit button
                  Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        disabledBackgroundColor: Colors.white.withValues(alpha: 0.5),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                          : Text(
                              _isLoginMode ? 'Sign In' : 'Create Account',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Toggle between create/login
                  GestureDetector(
                    onTap: _isLoading
                        ? null
                        : () => setState(() {
                              _isLoginMode = !_isLoginMode;
                              _errorMessage = null;
                            }),
                    child: Text.rich(
                      TextSpan(
                        text: _isLoginMode
                            ? "Don't have an account? "
                            : 'Already have an account? ',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 13,
                        ),
                        children: [
                          TextSpan(
                            text: _isLoginMode ? 'Create one' : 'Sign in',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25)),
      prefixIcon: Icon(prefixIcon, color: Colors.white.withValues(alpha: 0.35), size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.05),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red.withValues(alpha: 0.4)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red.withValues(alpha: 0.6)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
