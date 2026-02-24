import 'package:flutter/foundation.dart';
import '../services/hand_evaluator.dart';

/// ViewModel for MultiplayerGameScreen.
///
/// Manages turn timer, showdown animation, auto-fold, auto-start, and
/// buy-back dialog state that were previously scattered as `setState` calls
/// inside `_MultiplayerGameScreenState`.
class MultiplayerGameViewModel extends ChangeNotifier {
  // ---------------------------------------------------------------------------
  // Turn timer state
  // ---------------------------------------------------------------------------
  double _turnTimerSeconds = 10.0;
  String? _lastTurnPlayerId;
  bool _hasAutoFolded = false;
  bool _timerStarted = false;

  double get turnTimerSeconds => _turnTimerSeconds;
  String? get lastTurnPlayerId => _lastTurnPlayerId;
  bool get hasAutoFolded => _hasAutoFolded;
  bool get timerStarted => _timerStarted;

  // ---------------------------------------------------------------------------
  // Showdown animation state
  // ---------------------------------------------------------------------------
  bool _showdownAnimationComplete = false;
  String? _lastShowdownPhase;
  EvaluatedHand? _winningHand;

  bool get showdownAnimationComplete => _showdownAnimationComplete;
  String? get lastShowdownPhase => _lastShowdownPhase;
  EvaluatedHand? get winningHand => _winningHand;

  // ---------------------------------------------------------------------------
  // Auto-fold / auto-start / loading state
  // ---------------------------------------------------------------------------
  bool _isAutoFolding = false;
  bool _hasAutoStarted = false;
  bool _isShowingBuyBack = false;
  bool _isLoadingBuyBack = false;
  bool _hasTriggeredNewHand = false;

  bool get isAutoFolding => _isAutoFolding;
  bool get hasAutoStarted => _hasAutoStarted;
  bool get isShowingBuyBack => _isShowingBuyBack;
  bool get isLoadingBuyBack => _isLoadingBuyBack;
  bool get hasTriggeredNewHand => _hasTriggeredNewHand;

  // ---------------------------------------------------------------------------
  // Action processing state
  // ---------------------------------------------------------------------------
  bool _isProcessingAction = false;
  DateTime? _lastActionTime;

  bool get isProcessingAction => _isProcessingAction;
  DateTime? get lastActionTime => _lastActionTime;

  // ---------------------------------------------------------------------------
  // Bot handling state
  // ---------------------------------------------------------------------------
  bool _isBotActing = false;
  String? _lastBotTurnId;

  bool get isBotActing => _isBotActing;
  String? get lastBotTurnId => _lastBotTurnId;

  // ---------------------------------------------------------------------------
  // Room connection state
  // ---------------------------------------------------------------------------
  int _nullRoomCount = 0;
  bool _roomVerified = false;

  int get nullRoomCount => _nullRoomCount;
  bool get roomVerified => _roomVerified;

  // ---------------------------------------------------------------------------
  // Turn timer methods
  // ---------------------------------------------------------------------------

  /// Update the remaining turn timer seconds and notify listeners.
  void updateTurnTimer(double seconds) {
    _turnTimerSeconds = seconds;
    notifyListeners();
  }

  /// Decrement the turn timer by [delta] seconds.
  void decrementTurnTimer(double delta) {
    _turnTimerSeconds -= delta;
    notifyListeners();
  }

  /// Record that a new turn has started for [playerId], resetting auto-fold.
  void onNewTurn(String? playerId) {
    _hasAutoFolded = false;
    _lastTurnPlayerId = playerId;
    _timerStarted = false;
    notifyListeners();
  }

  /// Mark the timer as started for the current turn.
  void markTimerStarted() {
    _timerStarted = true;
    // No notify needed - purely internal bookkeeping
  }

  /// Mark that the player auto-folded this turn.
  void markAutoFolded() {
    _hasAutoFolded = true;
    _timerStarted = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Showdown methods
  // ---------------------------------------------------------------------------

  /// Reset all showdown-related state (e.g. when starting a new hand).
  void resetShowdown() {
    _showdownAnimationComplete = false;
    _lastShowdownPhase = null;
    _winningHand = null;
    notifyListeners();
  }

  /// Called when entering showdown phase.
  void enterShowdown({EvaluatedHand? winningHand}) {
    _showdownAnimationComplete = false;
    _winningHand = winningHand;
    notifyListeners();
  }

  /// Mark the showdown reveal animation as complete.
  void completeShowdownAnimation() {
    _showdownAnimationComplete = true;
    notifyListeners();
  }

  /// Update [lastShowdownPhase] for detecting phase transitions.
  void setLastShowdownPhase(String? phase) {
    _lastShowdownPhase = phase;
    // No notify needed - purely internal bookkeeping for transition detection
  }

  /// Set the winning hand for highlighting.
  void setWinningHand(EvaluatedHand? hand) {
    _winningHand = hand;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Auto-start / buy-back methods
  // ---------------------------------------------------------------------------

  /// Mark that auto-start has been triggered.
  void setAutoStarted(bool value) {
    _hasAutoStarted = value;
    notifyListeners();
  }

  /// Set whether the buy-back dialog is currently showing.
  void setShowingBuyBack(bool value) {
    _isShowingBuyBack = value;
    notifyListeners();
  }

  /// Set whether a buy-back is currently loading/processing.
  void setLoadingBuyBack(bool value) {
    _isLoadingBuyBack = value;
    notifyListeners();
  }

  /// Set whether a new hand trigger is in progress.
  void setHasTriggeredNewHand(bool value) {
    _hasTriggeredNewHand = value;
    // No notify - internal guard flag
  }

  // ---------------------------------------------------------------------------
  // Action processing methods
  // ---------------------------------------------------------------------------

  /// Mark that an action is currently being processed.
  void setProcessingAction(bool value) {
    _isProcessingAction = value;
    if (value) _lastActionTime = DateTime.now();
    notifyListeners();
  }

  /// Check if enough time has passed since the last action for debouncing.
  bool canProcessAction({int debounceMs = 200}) {
    if (_lastActionTime == null) return true;
    return DateTime.now().difference(_lastActionTime!).inMilliseconds >=
        debounceMs;
  }

  // ---------------------------------------------------------------------------
  // Bot handling methods
  // ---------------------------------------------------------------------------

  /// Set whether a bot is currently taking an action.
  void setBotActing(bool value) {
    _isBotActing = value;
    // No notify - internal guard flag
  }

  /// Update the last bot turn ID to prevent duplicate triggers.
  void setLastBotTurnId(String? id) {
    _lastBotTurnId = id;
    // No notify - internal guard flag
  }

  // ---------------------------------------------------------------------------
  // Room connection methods
  // ---------------------------------------------------------------------------

  /// Increment the null room response counter. Returns the new count.
  int incrementNullRoomCount() {
    _nullRoomCount++;
    return _nullRoomCount;
  }

  /// Reset null room counter and mark the room as verified.
  void markRoomVerified() {
    _nullRoomCount = 0;
    _roomVerified = true;
  }

  // ---------------------------------------------------------------------------
  // Auto-fold state
  // ---------------------------------------------------------------------------

  void setAutoFolding(bool value) {
    _isAutoFolding = value;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------
  @override
  void dispose() {
    // No streams or timers owned directly by the ViewModel.
    // Timers remain in the screen/widget layer because they interact with
    // AnimationControllers and GameService which need BuildContext or
    // TickerProvider.
    super.dispose();
  }
}
