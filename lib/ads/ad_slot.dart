import 'package:flutter/material.dart';

/// AdMob integration point.
///
/// Ads are intentionally disabled in v1. When adding Google AdMob:
/// 1. Add `google_mobile_ads` to pubspec.yaml.
/// 2. Initialise the SDK once in main.dart after user consent.
/// 3. Replace the placeholder below with a `BannerAd` / `NativeAd` widget.
///
/// Policy guardrails already reflected in the product:
/// * No ads inside chats or active meetups.
/// * No tobacco / restricted-product advertising.
/// * Premium subscription can later hide ads (`AdsConfig.premiumRemovesAds`).
class AdsConfig {
  AdsConfig._();

  static const bool enabled = false;
  static const bool premiumRemovesAds = true;
}

/// A reserved, clearly-marked slot used only on the Discover screen.
/// It renders nothing while ads are disabled, so the app never shows fake ads.
class DiscoverAdSlot extends StatelessWidget {
  const DiscoverAdSlot({super.key});

  @override
  Widget build(BuildContext context) {
    if (!AdsConfig.enabled) return const SizedBox.shrink();
    return const SizedBox.shrink(); // Replace with a real AdWidget in future.
  }
}
