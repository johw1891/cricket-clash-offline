import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Central place to configure your Google AdMob IDs.
///
/// Currently configured with Google's official Android TEST Ad Unit IDs
/// so you can safely test commercials without risking an AdMob policy violation.
/// Replace these with your live AdMob IDs before publishing to the Play Store.
class AdConfig {
  AdConfig._();

  static const bool usingTestIds = true;

  // Official Google AdMob Android Test Unit IDs:
  static const String androidAppOpenId =
      'ca-app-pub-3940256099942544/9257395921';
  static const String androidBannerId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String androidInterstitialId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String androidRewardedId =
      'ca-app-pub-3940256099942544/5224354917';

  // Anti-annoyance frequency caps (balanced for high eCPM + great retention):
  static const Duration interstitialCooldown = Duration(seconds: 90);
  static const Duration appOpenCooldown = Duration(minutes: 4);
  static const Duration adFreePassDuration = Duration(minutes: 30);
  static const int boundariesBetweenInterstitials = 4;
}

/// Offline-safe, frequency-capped Google AdMob monetization manager.
///
/// - Never crashes or blocks gameplay when the device is offline.
/// - Safe no-op on Web and inside automated widget tests.
class AdService extends ChangeNotifier {
  AdService({this.enabled = true});

  final bool enabled;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  AppOpenAd? _appOpenAd;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;

  bool _isShowingFullScreen = false;
  bool get isShowingFullScreen => _isShowingFullScreen;

  DateTime? _lastInterstitialAt;
  DateTime? _lastAppOpenAt;
  DateTime? _adFreeUntil;

  int _boundaryCounter = 0;
  int get boundaryCounter => _boundaryCounter;

  int _adsShownThisSession = 0;
  int get adsShownThisSession => _adsShownThisSession;

  int _rewardedWatchedThisSession = 0;
  int get rewardedWatchedThisSession => _rewardedWatchedThisSession;

  bool get isSupportedPlatform => !kIsWeb && Platform.isAndroid && enabled;

  bool get isAdFreePassActive =>
      _adFreeUntil != null && DateTime.now().isBefore(_adFreeUntil!);

  int get adFreeMinutesRemaining {
    if (!isAdFreePassActive) return 0;
    return _adFreeUntil!.difference(DateTime.now()).inMinutes.clamp(1, 30);
  }

  bool get isRewardedReady => _rewardedAd != null;
  bool get isInterstitialReady => _interstitialAd != null;
  bool get isAppOpenReady => _appOpenAd != null;

  /// Initializes AdMob SDK and preloads all ad formats silently in background.
  Future<void> initialize() async {
    if (_isInitialized || !isSupportedPlatform) return;
    try {
      await MobileAds.instance.initialize();
      _isInitialized = true;
      preloadAppOpen();
      preloadInterstitial();
      preloadRewarded();
      notifyListeners();
    } catch (e) {
      debugPrint('AdService init skipped (offline/unavailable): $e');
    }
  }

  void preloadAppOpen() {
    if (!isSupportedPlatform || _appOpenAd != null) return;
    try {
      AppOpenAd.load(
        adUnitId: AdConfig.androidAppOpenId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _appOpenAd = ad;
            notifyListeners();
          },
          onAdFailedToLoad: (error) {
            _appOpenAd = null;
            debugPrint('AppOpenAd load failed: ${error.message}');
          },
        ),
      );
    } catch (_) {}
  }

  void preloadInterstitial() {
    if (!isSupportedPlatform || _interstitialAd != null) return;
    try {
      InterstitialAd.load(
        adUnitId: AdConfig.androidInterstitialId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
            notifyListeners();
          },
          onAdFailedToLoad: (error) {
            _interstitialAd = null;
            debugPrint('InterstitialAd load failed: ${error.message}');
          },
        ),
      );
    } catch (_) {}
  }

  void preloadRewarded() {
    if (!isSupportedPlatform || _rewardedAd != null) return;
    try {
      RewardedAd.load(
        adUnitId: AdConfig.androidRewardedId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAd = ad;
            notifyListeners();
          },
          onAdFailedToLoad: (error) {
            _rewardedAd = null;
            debugPrint('RewardedAd load failed: ${error.message}');
          },
        ),
      );
    } catch (_) {}
  }

  /// Shows App Open Ad right after splash screen (respecting cooldown & ad-free pass).
  Future<void> showAppOpenIfAllowed() async {
    if (!isSupportedPlatform || isAdFreePassActive || _isShowingFullScreen) {
      return;
    }
    if (_lastAppOpenAt != null &&
        DateTime.now().difference(_lastAppOpenAt!) < AdConfig.appOpenCooldown) {
      return;
    }
    final ad = _appOpenAd;
    if (ad == null) {
      preloadAppOpen();
      return;
    }

    _appOpenAd = null;
    _isShowingFullScreen = true;
    _lastAppOpenAt = DateTime.now();
    _adsShownThisSession++;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _isShowingFullScreen = false;
        preloadAppOpen();
        notifyListeners();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _isShowingFullScreen = false;
        preloadAppOpen();
        notifyListeners();
      },
    );

    try {
      await ad.show();
    } catch (_) {
      _isShowingFullScreen = false;
      ad.dispose();
    }
  }

  /// Records a boundary (4 or 6) and triggers a smart-capped Interstitial only every 4th boundary.
  Future<bool> onBoundaryHit() async {
    _boundaryCounter++;
    if (_boundaryCounter % AdConfig.boundariesBetweenInterstitials != 0) {
      return false;
    }
    return showInterstitialIfAllowed(reason: 'boundary_milestone');
  }

  /// Shows an Interstitial Ad at natural breaks (innings break, match over, boundary milestone)
  /// ONLY if cooldown has passed and user doesn't have an active Ad-Free Pass.
  Future<bool> showInterstitialIfAllowed({required String reason}) async {
    if (!isSupportedPlatform || isAdFreePassActive || _isShowingFullScreen) {
      return false;
    }
    if (_lastInterstitialAt != null &&
        DateTime.now().difference(_lastInterstitialAt!) <
            AdConfig.interstitialCooldown) {
      return false;
    }
    final ad = _interstitialAd;
    if (ad == null) {
      preloadInterstitial();
      return false;
    }

    final completer = Completer<bool>();
    _interstitialAd = null;
    _isShowingFullScreen = true;
    _lastInterstitialAt = DateTime.now();
    _adsShownThisSession++;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _isShowingFullScreen = false;
        preloadInterstitial();
        notifyListeners();
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _isShowingFullScreen = false;
        preloadInterstitial();
        notifyListeners();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      await ad.show();
      return await completer.future;
    } catch (_) {
      _isShowingFullScreen = false;
      ad.dispose();
      if (!completer.isCompleted) completer.complete(false);
      return false;
    }
  }

  /// Shows a voluntary high-eCPM Rewarded Video Ad (e.g., +1 DRS review, Free Life, or 30m Ad-Free Pass).
  /// Returns `true` if the user earned the reward, `false` otherwise.
  Future<bool> showRewardedAd({required VoidCallback onRewardEarned}) async {
    if (!isSupportedPlatform) {
      return false;
    }
    final ad = _rewardedAd;
    if (ad == null) {
      preloadRewarded();
      return false;
    }

    final completer = Completer<bool>();
    bool rewarded = false;
    _rewardedAd = null;
    _isShowingFullScreen = true;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _isShowingFullScreen = false;
        preloadRewarded();
        notifyListeners();
        if (!completer.isCompleted) completer.complete(rewarded);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _isShowingFullScreen = false;
        preloadRewarded();
        notifyListeners();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (_, _) {
          rewarded = true;
          _rewardedWatchedThisSession++;
          onRewardEarned();
        },
      );
      return await completer.future;
    } catch (_) {
      _isShowingFullScreen = false;
      ad.dispose();
      if (!completer.isCompleted) completer.complete(false);
      return false;
    }
  }

  /// Activates a 30-minute Ad-Free Pass after a voluntary Rewarded Video Ad.
  void grantAdFreePass() {
    _adFreeUntil = DateTime.now().add(AdConfig.adFreePassDuration);
    notifyListeners();
  }

  @override
  void dispose() {
    _appOpenAd?.dispose();
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
    super.dispose();
  }
}
