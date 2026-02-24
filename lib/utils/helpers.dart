import 'package:flutter/material.dart';

/// Collection of utility functions and helpers

/// Feedback types for standardized SnackBars.
enum FeedbackType { success, error, info, warning }

/// Show a styled feedback SnackBar with consistent colors and icons.
void showFeedback(BuildContext context, String message, {FeedbackType type = FeedbackType.info}) {
  final config = _feedbackConfig(type);
  ScaffoldMessenger.of(context).clearSnackBars();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(config.icon, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
      backgroundColor: config.color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      duration: const Duration(seconds: 3),
    ),
  );
}

class _FeedbackConfig {
  final Color color;
  final IconData icon;
  const _FeedbackConfig(this.color, this.icon);
}

_FeedbackConfig _feedbackConfig(FeedbackType type) {
  switch (type) {
    case FeedbackType.success:
      return const _FeedbackConfig(Color(0xFF22C55E), Icons.check_circle_rounded);
    case FeedbackType.error:
      return const _FeedbackConfig(Color(0xFFEF4444), Icons.error_rounded);
    case FeedbackType.warning:
      return const _FeedbackConfig(Color(0xFFF59E0B), Icons.warning_amber_rounded);
    case FeedbackType.info:
      return const _FeedbackConfig(Color(0xFF3B82F6), Icons.info_rounded);
  }
}

/// Show a snackbar message (legacy — prefer showFeedback)
void showSnackBar(BuildContext context, String message, {bool isError = false}) {
  showFeedback(context, message, type: isError ? FeedbackType.error : FeedbackType.info);
}

/// Show a loading dialog
void showLoadingDialog(BuildContext context, {String? message}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 20),
          Text(message ?? 'Loading...'),
        ],
      ),
    ),
  );
}

/// Show a confirmation dialog
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = 'Confirm',
  String cancelText = 'Cancel',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelText),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Format date to readable string
String formatDate(DateTime date) {
  return '${date.day}/${date.month}/${date.year}';
}

/// Format date with time
String formatDateTime(DateTime date) {
  return '${formatDate(date)} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

/// Validate email format
bool isValidEmail(String email) {
  return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
}

/// Validate password (min 8 chars, at least 1 letter and 1 number)
bool isValidPassword(String password) {
  return password.length >= 8 &&
      RegExp(r'[a-zA-Z]').hasMatch(password) &&
      RegExp(r'[0-9]').hasMatch(password);
}
