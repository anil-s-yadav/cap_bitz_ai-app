import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/injection_container.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../data/datasources/app_platform_service.dart';
import '../blocs/auth/auth_cubit.dart';

/// Flagship creator-studio Google Sign-In gate featuring CapBitz's crimson-red,
/// emerald, and gold cinema palette with edge-blended custom 3D artwork.
class GoogleSignInPage extends StatefulWidget {
  const GoogleSignInPage({super.key});

  @override
  State<GoogleSignInPage> createState() => _GoogleSignInPageState();
}

class _GoogleSignInPageState extends State<GoogleSignInPage> {
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => _openUrl(AppConstants.termsConditionsUrl);
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => _openUrl(AppConstants.privacyPolicyUrl);
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  Future<void> _openUrl(String url) async {
    if (!sl.isRegistered<AppPlatformService>()) return;
    await sl<AppPlatformService>().openExternalUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthGateState>(
      builder: (context, authState) {
        final isSigningIn = authState.status == AuthGateStatus.signingIn;
        final error = authState.errorMessage;

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Dual cinema atmospheric glows: Crimson Red top-left + Emerald right.
              Positioned(
                top: -90,
                left: -70,
                child: IgnorePointer(
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.red.withValues(alpha: 0.24),
                          AppColors.heroCrimsonTop.withValues(alpha: 0.14),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -40,
                right: -80,
                child: IgnorePointer(
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.emerald.withValues(alpha: 0.20),
                          AppColors.heroEmeraldTop.withValues(alpha: 0.10),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 10),
                              const _BlendedLoginHeroShowcase(),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(11),
                                    child: SizedBox(
                                      width: 40,
                                      height: 40,
                                      child: Transform.scale(
                                        scale: 1.24,
                                        child: Image.asset(
                                          'assets/images/capbitz_mark.jpg',
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  const Expanded(
                                    child: Text(
                                      'CapBitz',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                        letterSpacing: -0.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              RichText(
                                text: const TextSpan(
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    letterSpacing: -0.65,
                                    height: 1.14,
                                  ),
                                  children: [
                                    TextSpan(text: 'Turn speech into\n'),
                                    TextSpan(
                                      text: 'viral Reels ',
                                      style: TextStyle(
                                        color: AppColors.redBright,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'captions.',
                                      style: TextStyle(
                                        color: AppColors.emeraldBright,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Word-synced Hindi, Hinglish & 99+ language subtitles tailored for Shorts, Reels & YouTube.',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.textSecondary,
                                  height: 1.38,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Row(
                                children: [
                                  Expanded(
                                    child: _StudioMetricTile(
                                      headline: '99+',
                                      label: 'Hinglish & Global',
                                      accent: AppColors.redBright,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: _StudioMetricTile(
                                      headline: 'Word-Sync',
                                      label: 'Dynamic Pop',
                                      accent: AppColors.goldBright,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: _StudioMetricTile(
                                      headline: '1080p',
                                      label: 'HD Export',
                                      accent: AppColors.emeraldBright,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              const SizedBox(height: 16),
                              if (error != null && error.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.red.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.redBright.withValues(
                                        alpha: 0.42,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppColors.redBright,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          error,
                                          style: const TextStyle(
                                            color: AppColors.redBright,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              Container(
                                padding: const EdgeInsets.all(1.3),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(30),
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColors.redBright.withValues(
                                        alpha: 0.55,
                                      ),
                                      AppColors.gold.withValues(alpha: 0.45),
                                      AppColors.emeraldBright.withValues(
                                        alpha: 0.55,
                                      ),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.red.withValues(
                                        alpha: 0.16,
                                      ),
                                      blurRadius: 22,
                                      offset: const Offset(-4, 6),
                                    ),
                                    BoxShadow(
                                      color: AppColors.emerald.withValues(
                                        alpha: 0.16,
                                      ),
                                      blurRadius: 22,
                                      offset: const Offset(4, 6),
                                    ),
                                  ],
                                ),
                                child: SizedBox(
                                  height: 54,
                                  child: ElevatedButton(
                                    onPressed: isSigningIn
                                        ? null
                                        : () => context
                                              .read<AuthCubit>()
                                              .signInWithGoogle(),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      disabledBackgroundColor: Colors.white
                                          .withValues(alpha: 0.80),
                                      foregroundColor: const Color(0xFF1A1C22),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                      elevation: 0,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: isSigningIn
                                          ? const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2.2,
                                                        color: Color(
                                                          0xFF1A1C22,
                                                        ),
                                                      ),
                                                ),
                                                SizedBox(width: 12),
                                                Text(
                                                  'Signing in with Google...',
                                                  style: TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: -0.1,
                                                  ),
                                                ),
                                              ],
                                            )
                                          : const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                _GoogleLogoMark(size: 20),
                                                SizedBox(width: 12),
                                                Text(
                                                  'Continue with Google',
                                                  style: TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: -0.1,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                child: Text.rich(
                                  TextSpan(
                                    style: AppTextStyles.caption.copyWith(
                                      fontSize: 11.5,
                                      height: 1.4,
                                      color: AppColors.textMuted,
                                    ),
                                    children: [
                                      const TextSpan(
                                        text:
                                            'By continuing, you agree to our ',
                                      ),
                                      TextSpan(
                                        text: 'Terms of Service',
                                        recognizer: _termsRecognizer,
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const TextSpan(text: ' and '),
                                      TextSpan(
                                        text: 'Privacy Policy',
                                        recognizer: _privacyRecognizer,
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const TextSpan(text: '.'),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Large 4:3 edge-blended cinema artwork showcasing CapBitz AI captions in action.
class _BlendedLoginHeroShowcase extends StatelessWidget {
  const _BlendedLoginHeroShowcase();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.red.withValues(alpha: 0.16),
            blurRadius: 34,
            spreadRadius: -6,
            offset: const Offset(-10, 10),
          ),
          BoxShadow(
            color: AppColors.emerald.withValues(alpha: 0.16),
            blurRadius: 34,
            spreadRadius: -6,
            offset: const Offset(10, 10),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(1.2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.redBright.withValues(alpha: 0.38),
              AppColors.gold.withValues(alpha: 0.22),
              AppColors.emeraldBright.withValues(alpha: 0.30),
              Colors.transparent,
            ],
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.76, 1.0],
                      colors: [Colors.white, Colors.white, Color(0x55FFFFFF)],
                    ).createShader(bounds),
                    child: Image.asset(
                      'assets/images/login_hero.jpg',
                      fit: BoxFit.cover,
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.56, 1.0],
                        colors: [
                          Colors.transparent,
                          Colors.transparent,
                          Color(0xD914161D),
                        ],
                      ),
                    ),
                  ),
                  // Subtle live Reels caption preview tucked seamlessly at bottom seam
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 12,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF14161D,
                          ).withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Aaj ka reel',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.red,
                                      AppColors.redBright,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'VIRAL',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'banaate hain',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.emeraldBright,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StudioMetricTile extends StatelessWidget {
  const _StudioMetricTile({
    required this.headline,
    required this.label,
    required this.accent,
  });

  final String headline;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 3,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              headline,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Vector 4-color official Google 'G' mark.
class _GoogleLogoMark extends StatelessWidget {
  const _GoogleLogoMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.42;
    final stroke = size.width * 0.18;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -math.pi * 0.78, math.pi * 0.56, false, paint);

    // Yellow left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, math.pi * 0.72, math.pi * 0.50, false, paint);

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, math.pi * 0.15, math.pi * 0.57, false, paint);

    // Blue right arc + crossbar
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -math.pi * 0.02, math.pi * 0.19, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx,
        center.dy - stroke * 0.48,
        radius + stroke * 0.48,
        stroke * 0.96,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
