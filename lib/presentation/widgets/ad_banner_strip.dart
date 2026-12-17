import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../data/datasources/ad_service.dart';
import '../blocs/credits/credits_bloc.dart';

/// Adaptive dark AdMob banner shown only to non-Pro users when native ads are ready.
class AdBannerStrip extends StatefulWidget {
  const AdBannerStrip({super.key, this.margin = const EdgeInsets.only(top: 8)});

  final EdgeInsetsGeometry margin;

  @override
  State<AdBannerStrip> createState() => _AdBannerStripState();
}

class _AdBannerStripState extends State<AdBannerStrip> {
  BannerAd? _bannerAd;
  bool _loaded = false;
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeLoadBanner();
  }

  Future<void> _maybeLoadBanner() async {
    if (_loading || _bannerAd != null) return;
    if (!sl.isRegistered<AdService>()) return;
    final adService = sl<AdService>();
    if (!adService.isNativeBannerSupported) return;
    final isPro = context.read<CreditsBloc>().state.isProActive;
    if (isPro) return;

    _loading = true;
    await adService.initialize();
    if (!mounted) return;
    final width = MediaQuery.sizeOf(context).width.truncate().clamp(300, 468);
    final size =
        await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width) ??
        AdSize.banner;

    final banner = BannerAd(
      adUnitId: adService.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _bannerAd = ad as BannerAd;
            _loaded = true;
            _loading = false;
          });
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) {
            setState(() => _loading = false);
          }
        },
      ),
    );
    await banner.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.select((CreditsBloc b) => b.state.isProActive);
    if (isPro || !_loaded || _bannerAd == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: widget.margin,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      width: _bannerAd!.size.width.toDouble(),
      height: _bannerAd!.size.height.toDouble(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AdWidget(ad: _bannerAd!),
      ),
    );
  }
}
