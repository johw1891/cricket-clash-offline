import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';
import 'package:cricket_clash/ui/features/home/views/home_screen.dart';

/// Animated stadium Splash Screen shown on cold app launch.
/// Safely initializes/checks App Open Ad without ever blocking offline play!
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.careerRepository,
    required this.adService,
  });

  final CareerRepository careerRepository;
  final AdService adService;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..forward();

    _navTimer = Timer(const Duration(milliseconds: 2300), _goHome);
  }

  Future<void> _goHome() async {
    if (!mounted) return;
    // Try showing an App Open Ad if loaded and allowed (silent no-op if offline).
    await widget.adService.showAppOpenIfAllowed();
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, _, _) => HomeScreen(
          careerRepository: widget.careerRepository,
          adService: widget.adService,
        ),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MobileResponsiveShell(
        child: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.25),
              radius: 1.05,
              colors: [
                Color(0xFF0E4732),
                Color(0xFF071F17),
                Color(0xFF030907),
              ],
            ),
          ),
          child: SafeArea(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final progress = _controller.value;
                final emblemScale =
                    0.72 + 0.28 * Curves.easeOutBack.transform(progress.clamp(0.0, 0.7) / 0.7);
                final textOpacity =
                    ((progress - 0.18) / 0.45).clamp(0.0, 1.0);

                return Stack(
                  children: [
                    // Subtle floodlight beams at top corners
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _SplashBeamsPainter(glow: 0.4 + sin(progress * pi) * 0.35),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.scale(
                              scale: emblemScale,
                              child: Container(
                                width: 118,
                                height: 118,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      AppTheme.emeraldBright,
                                      AppTheme.emerald,
                                      AppTheme.gold,
                                    ],
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFFFEF3C7),
                                    width: 3.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppTheme.gold.withValues(alpha: 0.36),
                                      blurRadius: 36,
                                      spreadRadius: 6,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.sports_cricket,
                                  size: 62,
                                  color: Color(0xFF041B12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Opacity(
                              opacity: textOpacity,
                              child: Column(
                                children: [
                                  const Text(
                                    'CRICKET CLASH',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2.2,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.gold.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppTheme.gold.withValues(alpha: 0.7),
                                      ),
                                    ),
                                    child: const Text(
                                      '3D • DRS • 100% OFFLINE PLAY',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2,
                                        color: AppTheme.goldLight,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 44),
                            SizedBox(
                              width: 190,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 5,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.12),
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                    AppTheme.emeraldBright,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Loading Stadium...',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      bottom: 20,
                      left: 0,
                      right: 0,
                      child: Text(
                        'v1.3.0 • OFFLINE PRO EDITION',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashBeamsPainter extends CustomPainter {
  _SplashBeamsPainter({required this.glow});
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final leftBeam = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.28, 0)
      ..lineTo(size.width * 0.58, size.height * 0.58)
      ..lineTo(size.width * 0.08, size.height * 0.58)
      ..close();
    final rightBeam = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width * 0.72, 0)
      ..lineTo(size.width * 0.42, size.height * 0.58)
      ..lineTo(size.width * 0.92, size.height * 0.58)
      ..close();

    final paint = Paint()
      ..color = const Color(0xFFFEF3C7).withValues(alpha: 0.055 * glow);
    canvas.drawPath(leftBeam, paint);
    canvas.drawPath(rightBeam, paint);
  }

  @override
  bool shouldRepaint(covariant _SplashBeamsPainter oldDelegate) =>
      oldDelegate.glow != glow;
}
