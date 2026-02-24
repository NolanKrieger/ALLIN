import 'dart:async';
import 'package:flutter/widgets.dart';

/// Mixin that automatically cancels stream subscriptions when the State
/// is disposed.
///
/// Usage:
/// ```dart
/// class _MyScreenState extends State<MyScreen>
///     with StreamSubscriptionMixin<MyScreen> {
///
///   @override
///   void initState() {
///     super.initState();
///     addSubscription(
///       someStream.listen((data) {
///         // handle data
///       }),
///     );
///   }
///   // No need to manually cancel -- the mixin handles it in dispose().
/// }
/// ```
mixin StreamSubscriptionMixin<T extends StatefulWidget> on State<T> {
  final List<StreamSubscription> _subscriptions = [];

  /// Register a stream subscription for automatic cancellation on dispose.
  void addSubscription(StreamSubscription sub) => _subscriptions.add(sub);

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    super.dispose();
  }
}
