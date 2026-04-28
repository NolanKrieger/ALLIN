import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Rewarded video ads for free-chip drops.
/// Uses Google test ad unit IDs by default — override via `--dart-define`.
class AdsService {
  AdsService._();
  static final AdsService instance = AdsService._();

  /// How many chips a single rewarded-ad view grants.
  static const int rewardedChipsAmount = 500;

  // Google-provided test ad unit IDs. Replace with real IDs in production.
  static const String _testRewardedAndroid =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _testRewardedIos =
      'ca-app-pub-3940256099942544/1712485313';

  static const String _rewardedAndroid = String.fromEnvironment(
    'ADMOB_REWARDED_ANDROID',
    defaultValue: _testRewardedAndroid,
  );
  static const String _rewardedIos = String.fromEnvironment(
    'ADMOB_REWARDED_IOS',
    defaultValue: _testRewardedIos,
  );

  RewardedAd? _rewardedAd;
  bool _loading = false;
  bool _initialized = false;

  bool get _platformSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
  }

  String get _rewardedUnitId {
    return defaultTargetPlatform == TargetPlatform.iOS
        ? _rewardedIos
        : _rewardedAndroid;
  }

  Future<void> init() async {
    if (_initialized || !_platformSupported) return;
    _initialized = true;
    try {
      await MobileAds.instance.initialize();
      _loadRewarded();
    } catch (e) {
      debugPrint('[Ads] init failed: $e');
    }
  }

  void _loadRewarded() {
    if (!_platformSupported || _loading || _rewardedAd != null) return;
    _loading = true;
    RewardedAd.load(
      adUnitId: _rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _loading = false;
        },
        onAdFailedToLoad: (err) {
          debugPrint('[Ads] rewarded load failed: $err');
          _rewardedAd = null;
          _loading = false;
        },
      ),
    );
  }

  /// Show a rewarded ad. Completes with `true` and the granted reward
  /// when the user earns the reward, `false` otherwise.
  Future<bool> showRewarded() async {
    if (!_platformSupported) return false;

    if (_rewardedAd == null) {
      _loadRewarded();
      return false;
    }

    final completer = Completer<bool>();
    bool earned = false;

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        _loadRewarded();
        if (!completer.isCompleted) completer.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, err) {
        debugPrint('[Ads] show failed: $err');
        ad.dispose();
        _rewardedAd = null;
        _loadRewarded();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    await _rewardedAd!.show(onUserEarnedReward: (_, __) {
      earned = true;
    });

    return completer.future;
  }

  bool get rewardedReady => _rewardedAd != null;
}
