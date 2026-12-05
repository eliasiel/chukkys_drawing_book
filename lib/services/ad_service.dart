/// Placeholder for future monetization.
///
/// **Google Play Families / child-directed apps:** Personalized ads, behavioral
/// advertising, and most third-party ad SDKs are restricted or disallowed. If you
/// add ads, use only formats and networks approved for apps in the Designed for
/// Families / kids program, with no interest-based personalization, and complete
/// Play Console Data safety accurately. Prefer paid / parent-gated unlocks over
/// ads for this audience.
///
/// Do not enable AdMob or other networks here without a compliance review.
abstract final class AdService {
  /// Call once during app startup (after WidgetsFlutterBinding.ensureInitialized).
  static Future<void> initialize() async {
    // TODO: await MobileAds.instance.initialize();
  }

  /// Show a rewarded ad, e.g. after every N drawings.
  /// [onRewarded] is invoked only when the user fully watches the ad.
  static Future<void> showRewardedAd({
    required void Function() onRewarded,
  }) async {
    // TODO: Load RewardedAd and call onRewarded on reward callback.
  }

  /// Preload a banner ad for the image-select screen.
  static void loadBannerAd() {
    // TODO: Initialise and load a BannerAd.
  }
}
