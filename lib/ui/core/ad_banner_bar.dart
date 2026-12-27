import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';

/// Non-intrusive sticky bottom Banner Ad widget.
/// Gracefully collapses to zero height when offline, on web, in tests,
/// or when the user has an active 30-min Ad-Free Pass!
class AdBannerBar extends StatefulWidget {
  const AdBannerBar({super.key, required this.adService});

  final AdService adService;

  @override
  State<AdBannerBar> createState() => _AdBannerBarState();
}

class _AdBannerBarState extends State<AdBannerBar> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    widget.adService.addListener(_onAdStateChanged);
    _loadBannerIfNeeded();
  }

  void _onAdStateChanged() {
    if (widget.adService.isAdFreePassActive && _bannerAd != null) {
      _bannerAd?.dispose();
      _bannerAd = null;
      if (mounted) setState(() => _isLoaded = false);
      return;
    }
    if (!widget.adService.isAdFreePassActive && _bannerAd == null) {
      _loadBannerIfNeeded();
    }
  }

  void _loadBannerIfNeeded() {
    if (!widget.adService.isSupportedPlatform ||
        widget.adService.isAdFreePassActive) {
      return;
    }
    final ad = BannerAd(
      adUnitId: AdConfig.androidBannerId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _bannerAd = ad as BannerAd;
            _isLoaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (mounted) setState(() => _isLoaded = false);
        },
      ),
    );
    ad.load();
  }

  @override
  void dispose() {
    widget.adService.removeListener(_onAdStateChanged);
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoaded || _bannerAd == null || widget.adService.isAdFreePassActive) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      color: AppTheme.bgDeep,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SizedBox(
        width: _bannerAd!.size.width.toDouble(),
        height: _bannerAd!.size.height.toDouble(),
        child: AdWidget(ad: _bannerAd!),
      ),
    );
  }
}
