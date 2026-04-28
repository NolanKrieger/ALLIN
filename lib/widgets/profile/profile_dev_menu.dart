import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../utils/responsive_utils.dart';
import '../../widgets/common/shared_widgets.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../services/user_preferences.dart';
import '../../services/currency_service.dart';
import '../../services/game_service.dart';
import '../../screens/multiplayer_game_screen.dart';

/// Shows the developer menu dialog.
///
/// [context] - The build context.
/// [mounted] - A function returning whether the calling widget is still mounted.
/// [onChipsChanged] - Optional callback when chips are changed.
/// [onUsernameChanged] - Callback when the username changes (to update state).
/// [onStateChanged] - Callback to trigger setState in the parent.
void showDevMenu(
  BuildContext context, {
  required bool Function() mounted,
  VoidCallback? onChipsChanged,
  required void Function(String username) onUsernameChanged,
  required VoidCallback onStateChanged,
}) {
  final parentScaffoldMessenger = ScaffoldMessenger.of(context);
  final parentNavigator = Navigator.of(context);

  showDialog(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: const Color(0xFF141414),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: ResponsiveUtils.dialogWidth(dialogContext, maxWidth: 340),
        constraints: const BoxConstraints(maxHeight: 480),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Icon(Icons.bug_report, color: Colors.white.withValues(alpha: 0.6), size: 24),
                const SizedBox(width: 12),
                const Text(
                  'Developer Menu',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Current: ${AuthService().currentUser?.email ?? AuthService().currentUser?.uid.substring(0, 8) ?? "Not signed in"}',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
            ),
            const SizedBox(height: 16),
            // Scrollable options
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    DevMenuItem(
                      icon: Icons.swap_horiz,
                      color: const Color(0xFFFF9800),
                      title: 'Sign In (Username)',
                      onTap: () {
                        Navigator.pop(dialogContext);
                        showUsernameSignIn(
                          context,
                          mounted: mounted,
                          onUsernameChanged: onUsernameChanged,
                        );
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.email,
                      color: const Color(0xFF9C27B0),
                      title: 'Sign In (Email - Dev)',
                      onTap: () {
                        Navigator.pop(dialogContext);
                        showAccountSwitcher(
                          context,
                          mounted: mounted,
                          onUsernameChanged: onUsernameChanged,
                        );
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.person_add,
                      color: const Color(0xFF673AB7),
                      title: 'Create Test Account (Email)',
                      onTap: () {
                        Navigator.pop(dialogContext);
                        showCreateTestAccount(
                          context,
                          mounted: mounted,
                        );
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.add_box,
                      color: const Color(0xFF4CAF50),
                      title: 'Add 1M Chips',
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        await UserService().addChips(1000000);
                        onChipsChanged?.call();
                        parentScaffoldMessenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Added 1,000,000 chips! Balance: ${CurrencyService.formatChips(UserPreferences.chips)}',
                            ),
                          ),
                        );
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.meeting_room,
                      color: const Color(0xFF2196F3),
                      title: 'Create Test Room',
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        try {
                          final room = await GameService().createRoom(isPrivate: true);
                          if (mounted()) {
                            parentNavigator.push(
                              MaterialPageRoute(builder: (_) => MultiplayerGameScreen(roomId: room.id)),
                            );
                          }
                        } catch (e) {
                          if (mounted()) parentScaffoldMessenger.showSnackBar(SnackBar(content: Text('Error: $e')));
                        }
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.person_off,
                      color: const Color(0xFFE91E63),
                      title: 'New Anonymous Session',
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        try {
                          await AuthService().signOut();
                          final cred = await AuthService().signInAnonymously();
                          if (mounted()) {
                            final newId = cred.user?.uid.substring(0, 8) ?? '???';
                            parentScaffoldMessenger.showSnackBar(SnackBar(content: Text('New session: $newId...')));
                          }
                        } catch (e) {
                          if (mounted()) parentScaffoldMessenger.showSnackBar(SnackBar(content: Text('Error: $e')));
                        }
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.logout,
                      color: const Color(0xFFFF4444),
                      title: 'Sign Out',
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        try {
                          await AuthService().signOut();
                          if (mounted()) {
                            parentScaffoldMessenger.showSnackBar(const SnackBar(content: Text('Signed out!')));
                          }
                        } catch (e) {
                          if (mounted()) parentScaffoldMessenger.showSnackBar(SnackBar(content: Text('Error: $e')));
                        }
                      },
                    ),
                    DevMenuItem(
                      icon: UserPreferences.hasProPass ? Icons.star : Icons.star_border,
                      color: const Color(0xFFFFD700),
                      title: UserPreferences.hasProPass ? 'Pro Pass: ON' : 'Pro Pass: OFF',
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        final newValue = !UserPreferences.hasProPass;
                        await UserService().setProPass(newValue);
                        if (mounted()) {
                          onStateChanged();
                          onChipsChanged?.call();
                          parentScaffoldMessenger.showSnackBar(
                            SnackBar(
                              content: Text(newValue ? 'Pro Pass enabled!' : 'Pro Pass disabled!'),
                              backgroundColor: const Color(0xFFFFD700),
                            ),
                          );
                        }
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.diamond_outlined,
                      color: const Color(0xFF00BCD4),
                      title: 'Add 1000 Gems',
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        final currentGems = UserPreferences.gems;
                        final newGems = currentGems + 1000;
                        await UserPreferences.setGems(newGems);
                        await UserService().setGems(newGems);
                        if (mounted()) {
                          onStateChanged();
                          parentScaffoldMessenger.showSnackBar(
                            SnackBar(
                              content: Text('Added 1000 gems! Total: $newGems'),
                              backgroundColor: const Color(0xFF00BCD4),
                            ),
                          );
                        }
                      },
                    ),
                    DevMenuItem(
                      icon: Icons.bug_report,
                      color: const Color(0xFF9C27B0),
                      title: 'Debug Pro Pass Status',
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        final localProPass = UserPreferences.hasProPass;
                        final firestoreProPass = await UserService().getProPass();
                        if (mounted()) {
                          parentScaffoldMessenger.showSnackBar(
                            SnackBar(
                              content: Text('Local: $localProPass | Firestore: $firestoreProPass'),
                              backgroundColor: Colors.purple,
                              duration: const Duration(seconds: 5),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Close button
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('Close', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Shows the account switcher dialog for dev email sign-in.
void showAccountSwitcher(
  BuildContext context, {
  required bool Function() mounted,
  required void Function(String username) onUsernameChanged,
}) {
  final scaffoldMessenger = ScaffoldMessenger.of(context);
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF121212),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(
        'Switch Test Account',
        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16, fontWeight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Sign in with email:', style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12)),
          const SizedBox(height: 10),
          _buildAccountOption(dialogContext, scaffoldMessenger, 'test1@allin.dev', 'Test123!',
              mounted: mounted, onUsernameChanged: onUsernameChanged),
          _buildAccountOption(dialogContext, scaffoldMessenger, 'test2@allin.dev', 'Test123!',
              mounted: mounted, onUsernameChanged: onUsernameChanged),
          _buildAccountOption(dialogContext, scaffoldMessenger, 'test3@allin.dev', 'Test123!',
              mounted: mounted, onUsernameChanged: onUsernameChanged),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text('Cancel', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
        ),
      ],
    ),
  );
}

/// Shows the create test account dialog.
void showCreateTestAccount(
  BuildContext context, {
  required bool Function() mounted,
}) {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final scaffoldMessenger = ScaffoldMessenger.of(context);

  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF121212),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(
        'Create Test Account',
        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16, fontWeight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: emailController,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Email',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: passwordController,
            obscureText: true,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Password (min 6 chars)',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () async {
            Navigator.pop(dialogContext);
            try {
              await AuthService().registerWithEmail(
                email: emailController.text.trim(),
                password: passwordController.text,
              );
              if (mounted()) {
                scaffoldMessenger.showSnackBar(
                  SnackBar(content: Text('Created & signed in as ${emailController.text}')),
                );
              }
            } catch (e) {
              if (mounted()) {
                scaffoldMessenger.showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            }
          },
          child: const Text('Create'),
        ),
      ],
    ),
  );
}

/// Shows the username sign-in dialog.
void showUsernameSignIn(
  BuildContext context, {
  required bool Function() mounted,
  required void Function(String username) onUsernameChanged,
}) {
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  final scaffoldMessenger = ScaffoldMessenger.of(context);

  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF121212),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(
        'Sign In with Username',
        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16, fontWeight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Sign into an existing account',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: usernameController,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Username',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
              prefixIcon: Icon(Icons.person, color: Colors.white.withValues(alpha: 0.3)),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: passwordController,
            obscureText: true,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Password',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
              prefixIcon: Icon(Icons.lock, color: Colors.white.withValues(alpha: 0.3)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text('Cancel', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFD4AF37),
            foregroundColor: Colors.black,
          ),
          onPressed: () async {
            Navigator.pop(dialogContext);
            final username = usernameController.text.trim();
            final password = passwordController.text;
            if (username.isEmpty || password.isEmpty) {
              scaffoldMessenger.showSnackBar(
                const SnackBar(content: Text('Please enter username and password')),
              );
              return;
            }
            try {
              // Sign out first
              await AuthService().signOut();

              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
                // Windows: Sign in via game server
                final result = await AuthService().signInOnWindows(
                  username: username,
                  password: password,
                );
                if (mounted()) {
                  onUsernameChanged(result.displayName);
                  scaffoldMessenger.showSnackBar(SnackBar(content: Text('Signed in as ${result.displayName}')));
                }
              } else {
                // Other platforms: Sign in with Firebase SDK
                await AuthService().signInWithUsername(username: username, password: password);
                await UserPreferences.setUsername(username);
                await UserPreferences.setCachedPassword(password);
                await UserPreferences.setCachedUid(AuthService().currentUser!.uid);
                await UserService().syncAllUserData();
                if (mounted()) {
                  onUsernameChanged(username);
                  scaffoldMessenger.showSnackBar(SnackBar(content: Text('Signed in as $username')));
                }
              }
            } catch (e) {
              if (mounted()) {
                String errorMsg = 'Sign in failed';
                final errorStr = e.toString().toLowerCase();
                if (errorStr.contains('user-not-found') ||
                    errorStr.contains('wrong-password') ||
                    errorStr.contains('invalid-credential')) {
                  errorMsg = 'Invalid username or password';
                }
                scaffoldMessenger.showSnackBar(SnackBar(content: Text(errorMsg)));
              }
            }
          },
          child: const Text('Sign In'),
        ),
      ],
    ),
  );
}

Widget _buildAccountOption(
  BuildContext dialogContext,
  ScaffoldMessengerState scaffoldMessenger,
  String email,
  String password, {
  required bool Function() mounted,
  required void Function(String username) onUsernameChanged,
}) {
  final isCurrentUser = AuthService().currentUser?.email == email;
  return ListTile(
    title: Text(email, style: const TextStyle(color: Colors.white)),
    trailing: isCurrentUser ? const Icon(Icons.check_circle, color: Color(0xFF4CAF50)) : null,
    onTap: isCurrentUser
        ? null
        : () async {
            Navigator.pop(dialogContext);
            try {
              await AuthService().signOut();
              await AuthService().signInWithEmail(email: email, password: password);
              // Sync user data after switching
              await UserService().syncAllUserData();
              if (mounted()) {
                onUsernameChanged(UserPreferences.username);
                scaffoldMessenger.showSnackBar(SnackBar(content: Text('Signed in as $email')));
              }
            } catch (e) {
              // If sign-in fails, try to create the account first
              try {
                await AuthService().registerWithEmail(email: email, password: password);
                await UserService().syncAllUserData();
                if (mounted()) {
                  onUsernameChanged(UserPreferences.username);
                  scaffoldMessenger.showSnackBar(SnackBar(content: Text('Created & signed in as $email')));
                }
              } catch (createError) {
                if (mounted()) {
                  scaffoldMessenger.showSnackBar(SnackBar(content: Text('Failed: $createError')));
                }
              }
            }
          },
  );
}
