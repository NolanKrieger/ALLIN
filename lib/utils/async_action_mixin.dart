import 'package:flutter/material.dart';

/// Mixin providing safe async action execution with double-tap prevention.
/// Use on State subclasses to get `runAsync()` with automatic loading state.
mixin AsyncActionMixin<T extends StatefulWidget> on State<T> {
  bool _isRunning = false;

  /// Whether an async action is currently running.
  bool get isRunningAsync => _isRunning;

  /// Run an async action with double-tap prevention and mounted check.
  /// Sets loading state, executes the action, catches errors, and resets.
  /// [onError] is called if the action throws; defaults to debugPrint.
  Future<void> runAsync(
    Future<void> Function() action, {
    void Function(Object error)? onError,
  }) async {
    if (_isRunning) return; // Prevent double-tap
    if (!mounted) return;

    setState(() => _isRunning = true);

    try {
      await action();
    } catch (e) {
      if (onError != null) {
        onError(e);
      } else {
        debugPrint('AsyncActionMixin error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isRunning = false);
      }
    }
  }
}

/// A semi-transparent loading overlay widget.
class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? message;

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: Colors.black.withValues(alpha: 0.7),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                    if (message != null) ...[
                      const SizedBox(height: 20),
                      Text(
                        message!,
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
