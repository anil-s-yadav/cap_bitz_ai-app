/// Duration tier metadata for AI caption generation and regeneration pricing.
class TokenPricingTier {
  const TokenPricingTier({
    required this.label,
    required this.subtitle,
    required this.tokens,
  });

  final String label;
  final String subtitle;
  final int tokens;
}

/// Duration-based token pricing policy shared by config, regenerate, Settings,
/// and the interactive Tokens & Usage guide sheet.
abstract final class TokenCostPolicy {
  static const int under10MinTokens = 5;
  static const int upTo30MinTokens = 10;
  static const int upTo60MinTokens = 20;
  static const int over60MinTokens = 35;
  static const int watchAdRewardTokens = 5;
  static const int maxDailyRewardedAds = 10;

  static const int _tenMinutesMs = 10 * 60 * 1000;
  static const int _thirtyMinutesMs = 30 * 60 * 1000;
  static const int _sixtyMinutesMs = 60 * 60 * 1000;

  /// Returns the token cost required for processing or regenerating a video of
  /// length [durationMs].
  static int tokensForDurationMs(int durationMs) {
    final safeMs = durationMs < 0 ? 0 : durationMs;
    if (safeMs < _tenMinutesMs) {
      return under10MinTokens;
    }
    if (safeMs <= _thirtyMinutesMs) {
      return upTo30MinTokens;
    }
    if (safeMs <= _sixtyMinutesMs) {
      return upTo60MinTokens;
    }
    return over60MinTokens;
  }

  /// Short human-readable duration bucket matching [tokensForDurationMs].
  static String bucketLabelForDurationMs(int durationMs) {
    final safeMs = durationMs < 0 ? 0 : durationMs;
    if (safeMs < _tenMinutesMs) return 'Under 10 mins';
    if (safeMs <= _thirtyMinutesMs) return '10 – 30 mins';
    if (safeMs <= _sixtyMinutesMs) return '30 mins – 1 hour';
    return 'Over 1 hour';
  }

  static const List<TokenPricingTier> tiers = [
    TokenPricingTier(
      label: 'Under 10 mins',
      subtitle: 'Reels, Shorts & quick clips',
      tokens: under10MinTokens,
    ),
    TokenPricingTier(
      label: '10 – 30 mins',
      subtitle: 'Standard videos & podcasts',
      tokens: upTo30MinTokens,
    ),
    TokenPricingTier(
      label: '30 mins – 1 hour',
      subtitle: 'Long interviews & webinars',
      tokens: upTo60MinTokens,
    ),
    TokenPricingTier(
      label: 'Over 1 hour',
      subtitle: 'Full episodes & documentaries',
      tokens: over60MinTokens,
    ),
  ];
}
