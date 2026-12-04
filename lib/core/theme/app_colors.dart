import 'package:flutter/material.dart';

/// Cinema dark-mode palette: daylight-readable theater charcoal-slate surfaces paired
/// with emerald green, crimson red, and gold movie accents.
abstract final class AppColors {
  // Core cinema charcoal-slate hierarchy (daylight-friendly, not crushed pitch black)
  static const Color background = Color(0xFF14161D);
  static const Color bottomNav = Color(0xFF191C25);
  static const Color bottomSheet = Color(0xFF1A1D26);
  static const Color surface = Color(0xFF1E222D);
  static const Color surfaceElevated = Color(0xFF262B38);
  static const Color surfacePill = Color(0xFF222633);
  static const Color segmentedTrack = Color(0xFF181B24);
  static const Color segmentedActive = Color(0xFF2D3342);

  // Crisp daylight borders & hairlines
  static const Color border = Color(0xFF343A4A);
  static const Color borderSubtle = Color(0xFF282D3B);
  static const Color divider = Color(0xFF2C3140);

  // Checkerboard backdrop for video canvas
  static const Color checkerDark = Color(0xFF12141B);
  static const Color checkerLight = Color(0xFF1B1E28);

  // Atmospheric cinema hero backdrops & frosted card glass bases
  static const Color heroEmeraldTop = Color(0xFF0E3A25);
  static const Color heroCrimsonTop = Color(0xFF42111C);
  static const Color heroGoldTop = Color(0xFF3B2809);
  static const Color heroCardPrimaryStart = Color(0xFF1E3C2F);
  static const Color heroCardPrimaryEnd = Color(0xFF172722);
  static const Color heroCardSecondaryStart = Color(0xFF331D24);
  static const Color heroCardSecondaryEnd = Color(0xFF20161B);

  // Brand accents: Green (Primary CTA), Golden (Premium & Tokens), Red (Badges & Alerts)
  static const Color emerald = Color(0xFF14C46D);
  static const Color emeraldBright = Color(0xFF24EB88);
  static const Color emeraldDeep = Color(0xFF0C914F);
  static const Color emeraldDisabled = Color(0xFF1F3D2F);

  static const Color gold = Color(0xFFFFB800);
  static const Color goldBright = Color(0xFFFFDA5C);
  static const Color goldDeep = Color(0xFFE08E00);
  static const Color onAccent = Color(0xFF0B0D12);

  static const Color red = Color(0xFFE62E4D);
  static const Color redBright = Color(0xFFFF4B6B);
  static const Color redDeep = Color(0xFFB51B37);
  static const Color badgeNew = red;

  // High-contrast daylight typography & icon colors
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFC5CBD8);
  static const Color textMuted = Color(0xFF949CAE);
  static const Color iconMuted = Color(0xFFA2AAB9);

  // Semantic status
  static const Color success = emeraldBright;
  static const Color warning = gold;
  static const Color error = redBright;

  static const LinearGradient emeraldCtaGradient = LinearGradient(
    colors: [emeraldBright, emeraldDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient goldBadgeGradient = LinearGradient(
    colors: [Color(0xFFFFE082), gold, goldDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient crimsonBadgeGradient = LinearGradient(
    colors: [Color(0xFFFF5C7A), redDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroDarkBackdrop = LinearGradient(
    colors: [Color(0xFF0E3824), Color(0xFF171C24), background],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient heroGoldBackdrop = LinearGradient(
    colors: [Color(0xFF3A2808), Color(0xFF1F1B18), background],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
