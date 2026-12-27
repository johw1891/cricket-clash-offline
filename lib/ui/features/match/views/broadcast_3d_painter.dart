import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/ui/features/match/view_models/match_view_model.dart';

/// True behind-the-batter 3D perspective broadcast stadium painter.
/// Renders:
/// - Night stadium skyline, towering floodlight beams, crowd tiers & boundary ad boards
/// - Perspective mowed outfield & tapered cricket pitch
/// - Articulated front-facing bowler running in & bowling overhead
/// - 3D ball growing toward the batter with bounce, swing, shadow & seam
/// - Articulated foreground batter with helmet, pads, gloves & full bat swing
/// - Towering 3D shot trajectory into the stands on boundaries & sixes
/// - Impact flash & flying bails on wickets
class Broadcast3dPainter extends CustomPainter {
  Broadcast3dPainter({
    required this.phase,
    required this.phaseProgress,
    required this.isPlayerBatting,
    required this.battingTeamColor,
    required this.bowlingTeamColor,
    required this.battingAccentColor,
    required this.bowlingAccentColor,
    required this.selectedDirection,
    required this.selectedShotType,
    required this.targetLine,
    required this.targetLength,
    required this.activeDelivery,
    required this.lastEvent,
    required this.hasSwung,
    this.runnerProgress = 0.0,
    this.isActivelyRunning = false,
    this.throwProgress = 0.0,
    this.strikerAtBottomEnd = true,
  });

  final MatchPhase phase;
  final double phaseProgress;
  final bool isPlayerBatting;
  final Color battingTeamColor;
  final Color bowlingTeamColor;
  final Color battingAccentColor;
  final Color bowlingAccentColor;
  final ShotDirection selectedDirection;
  final ShotType selectedShotType;
  final double targetLine;
  final double targetLength;
  final DeliveryPlan? activeDelivery;
  final BallEvent? lastEvent;
  final bool hasSwung;
  final double runnerProgress;
  final bool isActivelyRunning;
  final double throwProgress;
  final bool strikerAtBottomEnd;

  // Deterministic outfielder anchors in normalized depth (0 = far bowler, 1 = near) & x (-1..1)
  static const List<(double, double)> _fielderCoords = [
    (-0.62, 0.30), // Third man / Slip
    (-0.38, 0.42), // Point
    (-0.22, 0.24), // Extra cover
    (-0.08, 0.14), // Long-off
    (0.14, 0.14), // Long-on
    (0.32, 0.26), // Deep mid-wicket
    (0.50, 0.42), // Square leg
    (0.68, 0.32), // Fine leg
  ];

  /// Maps normalized pitch coordinates (line: -1..1, depth: 0 bowler -> 1 batter)
  /// into 3D perspective screen coordinates.
  Offset _projectPitch(
    Size size, {
    required double line,
    required double depth,
    double height = 0.0,
  }) {
    final horizonY = size.height * 0.34;
    final nearY = size.height * 0.90;
    // Perspective warp: objects speed up visually as they get close!
    final p = pow(depth.clamp(0.0, 1.3), 1.62).toDouble();
    final y = horizonY + (nearY - horizonY) * p;

    final farHalfW = size.width * 0.055;
    final nearHalfW = size.width * 0.255;
    final halfW = farHalfW + (nearHalfW - farHalfW) * p;

    final x = size.width * 0.5 + line * halfW;
    final scale = 0.32 + 0.68 * p;
    return Offset(x, y - height * scale);
  }

  double _depthScale(double depth) {
    final p = pow(depth.clamp(0.0, 1.25), 1.55).toDouble();
    return 0.30 + 0.70 * p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * 0.34;

    _drawSkyAndFloodlights(canvas, size, horizonY);
    _drawStadiumStandsAndCrowd(canvas, size, horizonY);
    _drawPerspectiveOutfield(canvas, size, horizonY);
    _drawBoundaryBoards(canvas, size, horizonY);
    _drawPerspectivePitch(canvas, size);

    // Direction aim arrow on ground when batting
    if (isPlayerBatting &&
        (phase == MatchPhase.ready || phase == MatchPhase.delivering)) {
      _drawShotAimCone3d(canvas, size);
    }

    // Bowling target marker when bowling
    if (!isPlayerBatting &&
        (phase == MatchPhase.ready || phase == MatchPhase.bowlingMeter)) {
      _drawBowlingTarget3d(canvas, size);
    }

    // Distant outfielders
    _drawFielders3d(canvas, size);

    // Far (bowler's) stumps
    final farStumpsPos = _projectPitch(size, line: 0, depth: 0.03);
    _drawStumps3d(
      canvas,
      farStumpsPos,
      scale: 0.42,
      shattered: false,
      shatterProgress: 0,
    );

    // Articulated human BOWLER running in straight toward the camera!
    _drawArticulatedBowler(canvas, size);

    // Ball flying toward batter (behind batter when far, in front when close)
    final bool ballDrawnBeforeBatter =
        phase == MatchPhase.delivering && phaseProgress < 0.76;
    if (ballDrawnBeforeBatter) {
      _drawIncomingBall3d(canvas, size);
    }

    // Hit ball soaring into the stands (drawn behind/above batter)
    if (phase == MatchPhase.ballInPlay ||
        phase == MatchPhase.running ||
        phase == MatchPhase.ballResult) {
      _drawShotBall3d(canvas, size);
    }

    // Non-striker visible during running between wickets
    if (phase == MatchPhase.running) {
      _drawRunningPartners3d(canvas, size);
    }

    // Near (batter's) stumps
    final isBowled =
        (phase == MatchPhase.ballResult || phase == MatchPhase.ballInPlay) &&
            lastEvent?.isWicket == true &&
            lastEvent?.dismissalType == DismissalType.bowled;
    final nearStumpsPos = _projectPitch(size, line: 0, depth: 0.96);
    _drawStumps3d(
      canvas,
      nearStumpsPos,
      scale: 1.05,
      shattered: isBowled,
      shatterProgress: phase == MatchPhase.ballResult ? phaseProgress : 0.0,
    );

    // Articulated human BATTER in foreground (slightly left-of-center for crystal clear ball sightline)
    if (phase != MatchPhase.running) {
      _drawArticulatedBatter(canvas, size);
    }

    // Ball close to bat drawn over foreground
    if (!ballDrawnBeforeBatter && phase == MatchPhase.delivering) {
      _drawIncomingBall3d(canvas, size);
    }

    // Impact spark flash on contact!
    if (phase == MatchPhase.ballInPlay && phaseProgress < 0.22) {
      _drawImpactBurst(canvas, size);
    }

    // Big boundary/wicket confetti burst
    if (phase == MatchPhase.ballResult && lastEvent != null) {
      _drawCelebrationBurst(canvas, size);
    }

    // Subtle "BOWLER VIEW / TIMING" vignette frame
    _drawBroadcastVignette(canvas, size);
  }

  void _drawSkyAndFloodlights(Canvas canvas, Size size, double horizonY) {
    final skyRect = Rect.fromLTRB(0, 0, size.width, horizonY + 12);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF040914),
            Color(0xFF0B1F36),
            Color(0xFF123640),
          ],
        ).createShader(skyRect),
    );

    // Subtle stars
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    final rng = Random(42);
    for (int i = 0; i < 24; i++) {
      final sx = rng.nextDouble() * size.width;
      final sy = rng.nextDouble() * (horizonY * 0.62);
      final sr = 0.7 + rng.nextDouble() * 1.1;
      canvas.drawCircle(Offset(sx, sy), sr, starPaint);
    }

    // Four towering stadium floodlight pylons + glowing light cones
    final towerXs = [
      size.width * 0.09,
      size.width * 0.27,
      size.width * 0.73,
      size.width * 0.91,
    ];
    for (final tx in towerXs) {
      final topY = horizonY * 0.26;
      // Pole
      canvas.drawLine(
        Offset(tx, horizonY - 26),
        Offset(tx, topY),
        Paint()
          ..color = const Color(0xFF334155)
          ..strokeWidth = 3.2,
      );
      // Light bank panel
      final bank = Rect.fromCenter(
        center: Offset(tx, topY),
        width: 24,
        height: 11,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bank, const Radius.circular(2)),
        Paint()..color = const Color(0xFFFEF3C7),
      );
      // Atmospheric floodlight halo
      canvas.drawCircle(
        Offset(tx, topY),
        34,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFEF3C7).withValues(alpha: 0.42),
              const Color(0xFFFEF3C7).withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: Offset(tx, topY), radius: 34)),
      );
      // Soft diagonal light beam toward pitch
      final beamPath = Path()
        ..moveTo(tx - 10, topY + 5)
        ..lineTo(tx + 10, topY + 5)
        ..lineTo(size.width * 0.5 + (tx - size.width * 0.5) * 0.35 + 42, horizonY + 120)
        ..lineTo(size.width * 0.5 + (tx - size.width * 0.5) * 0.35 - 42, horizonY + 120)
        ..close();
      canvas.drawPath(
        beamPath,
        Paint()
          ..color = const Color(0xFFFEF3C7).withValues(alpha: 0.04),
      );
    }
  }

  void _drawStadiumStandsAndCrowd(Canvas canvas, Size size, double horizonY) {
    final standTop = horizonY * 0.50;
    final standPath = Path()
      ..moveTo(0, horizonY)
      ..lineTo(0, standTop + 12)
      ..quadraticBezierTo(size.width * 0.5, standTop - 16, size.width, standTop + 12)
      ..lineTo(size.width, horizonY)
      ..close();

    canvas.drawPath(
      standPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1E293B),
            Color(0xFF0F172A),
            Color(0xFF091418),
          ],
        ).createShader(Rect.fromLTRB(0, standTop - 16, size.width, horizonY)),
    );

    // Tier roof arch line
    final roofPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final roofPath = Path()
      ..moveTo(0, standTop + 12)
      ..quadraticBezierTo(size.width * 0.5, standTop - 16, size.width, standTop + 12);
    canvas.drawPath(roofPath, roofPaint);

    // Crowd colorful dots (flicker slightly on boundaries!)
    final rng = Random(12);
    final isCelebrating = phase == MatchPhase.ballResult &&
        (lastEvent?.isBoundaryFour == true ||
            lastEvent?.isBoundarySix == true ||
            lastEvent?.isWicket == true);
    final crowdPalette = [
      battingTeamColor.withValues(alpha: 0.8),
      bowlingTeamColor.withValues(alpha: 0.75),
      const Color(0xFFF59E0B).withValues(alpha: 0.7),
      const Color(0xFFE2E8F0).withValues(alpha: 0.65),
      const Color(0xFF34D399).withValues(alpha: 0.65),
    ];

    for (int i = 0; i < 190; i++) {
      final cx = rng.nextDouble() * size.width;
      final normX = (cx - size.width * 0.5) / (size.width * 0.5);
      final archLift = (1.0 - normX * normX) * 18.0;
      final cy = horizonY - 6 - rng.nextDouble() * (horizonY - standTop - 16 + archLift);
      final bounce = isCelebrating ? sin(phaseProgress * pi * 6 + i) * 2.5 : 0.0;
      canvas.drawCircle(
        Offset(cx, cy + bounce),
        1.7 + rng.nextDouble() * 1.1,
        Paint()..color = crowdPalette[i % crowdPalette.length],
      );
    }
  }

  void _drawBoundaryBoards(Canvas canvas, Size size, double horizonY) {
    final boardRect = Rect.fromLTRB(0, horizonY - 7, size.width, horizonY + 5);
    canvas.drawRect(boardRect, Paint()..color = const Color(0xFF064E3B));

    // Alternating LED sponsor stripes
    const segments = 10;
    final segW = size.width / segments;
    for (int i = 0; i < segments; i++) {
      final color = i.isEven ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
      canvas.drawRect(
        Rect.fromLTWH(i * segW + 2, horizonY - 5, segW - 4, 8),
        Paint()..color = color.withValues(alpha: 0.72),
      );
    }
  }

  void _drawPerspectiveOutfield(Canvas canvas, Size size, double horizonY) {
    final fieldRect = Rect.fromLTRB(0, horizonY, size.width, size.height);
    canvas.drawRect(
      fieldRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF115E34),
            Color(0xFF157A42),
            Color(0xFF126536),
          ],
        ).createShader(fieldRect),
    );

    // Alternating mowed grass horizontal stripes with perspective thickness
    const stripes = 9;
    for (int i = 0; i < stripes; i++) {
      final t0 = pow(i / stripes, 1.55).toDouble();
      final t1 = pow((i + 1) / stripes, 1.55).toDouble();
      final y0 = horizonY + (size.height - horizonY) * t0;
      final y1 = horizonY + (size.height - horizonY) * t1;
      if (i.isEven) {
        canvas.drawRect(
          Rect.fromLTRB(0, y0, size.width, y1),
          Paint()..color = const Color(0xFF1B8A4A).withValues(alpha: 0.42),
        );
      }
    }

    // Distant white boundary rope
    canvas.drawLine(
      Offset(0, horizonY + 8),
      Offset(size.width, horizonY + 8),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 2.0,
    );

    // Perspective 30-yard dashed ellipse arc
    final ovalRect = Rect.fromCenter(
      center: Offset(size.width * 0.5, horizonY + (size.height - horizonY) * 0.34),
      width: size.width * 1.18,
      height: (size.height - horizonY) * 0.58,
    );
    final circlePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (int i = 0; i < 24; i += 2) {
      canvas.drawArc(
        ovalRect,
        (i / 24) * 2 * pi,
        (1 / 24) * 2 * pi,
        false,
        circlePaint,
      );
    }
  }

  void _drawPerspectivePitch(Canvas canvas, Size size) {
    final fl = _projectPitch(size, line: -1.0, depth: 0.0);
    final fr = _projectPitch(size, line: 1.0, depth: 0.0);
    final nr = _projectPitch(size, line: 1.0, depth: 1.05);
    final nl = _projectPitch(size, line: -1.0, depth: 1.05);

    final pitchPath = Path()
      ..moveTo(fl.dx, fl.dy)
      ..lineTo(fr.dx, fr.dy)
      ..lineTo(nr.dx, nr.dy)
      ..lineTo(nl.dx, nl.dy)
      ..close();

    // Pitch shadow edge
    canvas.drawPath(
      pitchPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0xFFC29B6B),
            Color(0xFFDEB98A),
            Color(0xFFD5AB77),
          ],
        ).createShader(Rect.fromLTRB(nl.dx, fl.dy, nr.dx, nl.dy)),
    );

    // Subtle worn batting patches on pitch
    final goodLengthSpot = _projectPitch(size, line: 0, depth: 0.62);
    canvas.drawOval(
      Rect.fromCenter(center: goodLengthSpot, width: size.width * 0.14, height: 10),
      Paint()..color = const Color(0xFFA87E4E).withValues(alpha: 0.28),
    );

    // White border lines along pitch
    final edgePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 1.2;
    canvas.drawLine(fl, nl, edgePaint);
    canvas.drawLine(fr, nr, edgePaint);

    // Far popping crease
    final fcl = _projectPitch(size, line: -1.15, depth: 0.09);
    final fcr = _projectPitch(size, line: 1.15, depth: 0.09);
    canvas.drawLine(
      fcl,
      fcr,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 1.6,
    );

    // Near popping crease (right in front of batter!)
    final ncl = _projectPitch(size, line: -1.25, depth: 0.85);
    final ncr = _projectPitch(size, line: 1.25, depth: 0.85);
    canvas.drawLine(
      ncl,
      ncr,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..strokeWidth = 2.8,
    );

    // Near stumps line
    final nsl = _projectPitch(size, line: -1.0, depth: 0.96);
    final nsr = _projectPitch(size, line: 1.0, depth: 0.96);
    canvas.drawLine(
      nsl,
      nsr,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..strokeWidth = 1.8,
    );

    // Side return creases
    canvas.drawLine(
      _projectPitch(size, line: -0.78, depth: 0.85),
      _projectPitch(size, line: -0.78, depth: 1.0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.78)
        ..strokeWidth = 2.0,
    );
    canvas.drawLine(
      _projectPitch(size, line: 0.78, depth: 0.85),
      _projectPitch(size, line: 0.78, depth: 1.0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.78)
        ..strokeWidth = 2.0,
    );
  }

  void _drawShotAimCone3d(Canvas canvas, Size size) {
    final origin = _projectPitch(size, line: 0, depth: 0.84);
    final rad = (-90 + selectedDirection.angleDeg * 0.68) * pi / 180;
    final len = size.height * (selectedShotType == ShotType.lofted ? 0.34 : 0.24);
    final target = Offset(
      origin.dx + cos(rad) * len,
      origin.dy + sin(rad) * len * 0.82,
    );

    final color = switch (selectedShotType) {
      ShotType.lofted => const Color(0xFFF59E0B),
      ShotType.grounded => const Color(0xFF34D399),
      ShotType.defend => const Color(0xFF38BDF8),
    };

    // Subtle translucent ground direction guide arrow
    canvas.drawLine(
      origin,
      target,
      Paint()
        ..color = color.withValues(alpha: 0.42)
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      target,
      6.5,
      Paint()..color = color.withValues(alpha: 0.75),
    );
  }

  void _drawBowlingTarget3d(Canvas canvas, Size size) {
    final pos = _projectPitch(size, line: targetLine, depth: targetLength);
    final scale = _depthScale(targetLength);
    final color = targetLength >= 0.75
        ? const Color(0xFFEF4444)
        : (targetLength <= 0.36
            ? const Color(0xFFF59E0B)
            : const Color(0xFF10B981));

    final w = 34 * scale;
    final h = 14 * scale;
    canvas.drawOval(
      Rect.fromCenter(center: pos, width: w, height: h),
      Paint()..color = color.withValues(alpha: 0.30),
    );
    canvas.drawOval(
      Rect.fromCenter(center: pos, width: w, height: h),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    canvas.drawCircle(pos, 3.5 * scale, Paint()..color = Colors.white);
  }

  void _drawStumps3d(
    Canvas canvas,
    Offset baseCenter, {
    required double scale,
    required bool shattered,
    required double shatterProgress,
  }) {
    final spacing = 10.5 * scale;
    final stumpH = 42.0 * scale;
    final stumpPaint = Paint()
      ..color = const Color(0xFFFDE68A)
      ..strokeWidth = 3.8 * scale
      ..strokeCap = StrokeCap.round;

    for (int i = -1; i <= 1; i++) {
      final bx = baseCenter.dx + i * spacing;
      if (shattered) {
        final fly = shatterProgress.clamp(0.0, 1.0);
        final tilt = (i == 0 ? 0.55 : i * 0.9) * 32 * fly;
        canvas.drawLine(
          Offset(bx, baseCenter.dy),
          Offset(bx + tilt, baseCenter.dy - stumpH + 14 * fly),
          stumpPaint,
        );
      } else {
        canvas.drawLine(
          Offset(bx, baseCenter.dy),
          Offset(bx, baseCenter.dy - stumpH),
          stumpPaint,
        );
      }
    }

    // Glowing red LED bails
    final bailPaint = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 3.0 * scale
      ..strokeCap = StrokeCap.round;
    if (shattered) {
      final fly = shatterProgress.clamp(0.0, 1.0);
      canvas.drawLine(
        Offset(baseCenter.dx - 16 * scale - 22 * fly, baseCenter.dy - stumpH - 22 * fly),
        Offset(baseCenter.dx - 4 * scale - 18 * fly, baseCenter.dy - stumpH - 30 * fly),
        bailPaint,
      );
      canvas.drawLine(
        Offset(baseCenter.dx + 4 * scale + 18 * fly, baseCenter.dy - stumpH - 26 * fly),
        Offset(baseCenter.dx + 16 * scale + 26 * fly, baseCenter.dy - stumpH - 18 * fly),
        bailPaint,
      );
    } else {
      canvas.drawLine(
        Offset(baseCenter.dx - spacing, baseCenter.dy - stumpH - 1),
        Offset(baseCenter.dx + spacing, baseCenter.dy - stumpH - 1),
        bailPaint,
      );
    }
  }

  void _drawFielders3d(Canvas canvas, Size size) {
    final horizonY = size.height * 0.34;
    for (final (nx, depth) in _fielderCoords) {
      final y = horizonY + (size.height - horizonY) * pow(depth, 1.6).toDouble();
      final x = size.width * (0.5 + nx * (0.55 + depth * 0.4));
      final s = 0.24 + depth * 0.34;

      // Shadow
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y + 2), width: 14 * s, height: 5 * s),
        Paint()..color = Colors.black.withValues(alpha: 0.26),
      );
      // Legs
      canvas.drawLine(
        Offset(x - 3 * s, y),
        Offset(x - 2 * s, y - 16 * s),
        Paint()
          ..color = const Color(0xFFE2E8F0)
          ..strokeWidth = 3.2 * s,
      );
      canvas.drawLine(
        Offset(x + 3 * s, y),
        Offset(x + 2 * s, y - 16 * s),
        Paint()
          ..color = const Color(0xFFE2E8F0)
          ..strokeWidth = 3.2 * s,
      );
      // Torso
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, y - 24 * s),
            width: 14 * s,
            height: 18 * s,
          ),
          Radius.circular(4 * s),
        ),
        Paint()..color = bowlingTeamColor,
      );
      // Head
      canvas.drawCircle(
        Offset(x, y - 37 * s),
        5.5 * s,
        Paint()..color = const Color(0xFFF3C99F),
      );
    }
  }

  /// Front-facing articulated human BOWLER running in & unleashing the delivery overhead!
  void _drawArticulatedBowler(Canvas canvas, Size size) {
    // Run-up happens in first 22% of delivering phase
    final runT = phase == MatchPhase.delivering
        ? (phaseProgress / 0.22).clamp(0.0, 1.0)
        : 0.0;
    final depth = -0.02 + runT * 0.11;
    final base = _projectPitch(size, line: -0.22, depth: depth.clamp(0.0, 0.2));
    final s = 0.78 + runT * 0.22;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: base, width: 28 * s, height: 8 * s),
      Paint()..color = Colors.black.withValues(alpha: 0.34),
    );

    final stride = phase == MatchPhase.delivering && runT < 1.0
        ? sin(runT * pi * 6) * 8 * s
        : 0.0;

    final legPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 6.0 * s
      ..strokeCap = StrokeCap.round;

    // Legs
    canvas.drawLine(
      Offset(base.dx - 5 * s, base.dy - 24 * s),
      Offset(base.dx - 7 * s - stride, base.dy),
      legPaint,
    );
    canvas.drawLine(
      Offset(base.dx + 5 * s, base.dy - 24 * s),
      Offset(base.dx + 7 * s + stride, base.dy),
      legPaint,
    );

    // Jersey Torso
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(base.dx, base.dy - 38 * s),
        width: 24 * s,
        height: 28 * s,
      ),
      Radius.circular(6 * s),
    );
    canvas.drawRRect(torsoRect, Paint()..color = bowlingTeamColor);
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..color = bowlingAccentColor.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s,
    );

    // Bowling arm overhead release animation!
    final double armAngle;
    if (phase == MatchPhase.delivering && phaseProgress < 0.26) {
      armAngle = -pi * 0.8 + (phaseProgress / 0.26) * pi * 1.1;
    } else if (phase == MatchPhase.delivering) {
      armAngle = pi * 0.35; // follow-through across body
    } else {
      armAngle = -0.3;
    }

    final shoulder = Offset(base.dx + 12 * s, base.dy - 47 * s);
    final hand = Offset(
      shoulder.dx + cos(armAngle) * 20 * s,
      shoulder.dy + sin(armAngle) * 20 * s,
    );
    canvas.drawLine(
      shoulder,
      hand,
      Paint()
        ..color = bowlingTeamColor
        ..strokeWidth = 5.5 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(hand, 3.6 * s, Paint()..color = const Color(0xFFF3C99F));

    // Hold gleaming white ball before release
    if (phase == MatchPhase.ready ||
        (phase == MatchPhase.delivering && phaseProgress < 0.14)) {
      canvas.drawCircle(hand, 4.0 * s, Paint()..color = Colors.white);
    }

    // Non-bowling arm
    final leftShoulder = Offset(base.dx - 12 * s, base.dy - 47 * s);
    canvas.drawLine(
      leftShoulder,
      Offset(leftShoulder.dx - 8 * s, leftShoulder.dy + 13 * s - stride * 0.4),
      Paint()
        ..color = bowlingTeamColor
        ..strokeWidth = 5.2 * s
        ..strokeCap = StrokeCap.round,
    );

    // Head + Cap
    final headCenter = Offset(base.dx, base.dy - 60 * s);
    canvas.drawCircle(headCenter, 8.8 * s, Paint()..color = const Color(0xFFF3C99F));
    canvas.drawArc(
      Rect.fromCircle(center: headCenter, radius: 9.2 * s),
      pi,
      pi,
      true,
      Paint()..color = bowlingTeamColor,
    );
  }

  /// Close-up articulated human BATTER standing at crease with full backlift & power swing arc!
  void _drawArticulatedBatter(Canvas canvas, Size size) {
    // Slightly to the left (off-side) for right-handed batter so ball & stumps stay crystal clear!
    final base = _projectPitch(size, line: -0.42, depth: 0.94);
    const s = 1.48;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: base.translate(4, 2), width: 46 * s, height: 11 * s),
      Paint()..color = Colors.black.withValues(alpha: 0.36),
    );

    // Semi-transparent body edge so incoming ball near the stumps stays easy to read
    final padPaint = Paint()..color = const Color(0xFFF8FAFC);
    final padOutline = Paint()
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Batting Pads (legs)
    final leftLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(base.dx - 15 * s, base.dy - 36 * s, 11 * s, 36 * s),
      Radius.circular(5 * s),
    );
    final rightLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(base.dx + 1 * s, base.dy - 36 * s, 11 * s, 36 * s),
      Radius.circular(5 * s),
    );
    canvas.drawRRect(leftLeg, padPaint);
    canvas.drawRRect(leftLeg, padOutline);
    canvas.drawRRect(rightLeg, padPaint);
    canvas.drawRRect(rightLeg, padOutline);

    // Jersey Back / Torso
    final torsoTwist = (hasSwung || phase == MatchPhase.ballInPlay)
        ? (selectedDirection.angleDeg >= 0 ? 6.0 : -6.0)
        : 0.0;
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(base.dx + torsoTwist * 0.4, base.dy - 55 * s),
        width: 30 * s,
        height: 36 * s,
      ),
      Radius.circular(8 * s),
    );
    canvas.drawRRect(torsoRect, Paint()..color = battingTeamColor);
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..color = battingAccentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Jersey number on back
    final numPainter = TextPainter(
      text: TextSpan(
        text: '56',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.85),
          fontWeight: FontWeight.w900,
          fontSize: 12 * s,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    numPainter.paint(
      canvas,
      Offset(base.dx - numPainter.width / 2 + torsoTwist * 0.3, base.dy - 63 * s),
    );

    // Helmet + Grille
    final head = Offset(base.dx + 3 + torsoTwist * 0.5, base.dy - 83 * s);
    canvas.drawCircle(head, 12.2 * s, Paint()..color = battingTeamColor);
    canvas.drawCircle(
      head,
      12.2 * s,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Helmet stripe accent
    canvas.drawArc(
      Rect.fromCircle(center: head, radius: 12 * s),
      -pi * 0.8,
      pi * 0.6,
      false,
      Paint()
        ..color = battingAccentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    // === REAL HUMAN BAT SWING ANIMATION ===
    final double batAngle;
    Offset handsOffset;
    if (phase == MatchPhase.delivering && !hasSwung) {
      // Dynamic backlift as the bowler runs in!
      final lift = (phaseProgress * 1.4).clamp(0.0, 1.0);
      batAngle = -0.35 - lift * 0.72;
      handsOffset = Offset(base.dx + 14 * s, base.dy - 50 * s - lift * 8);
    } else if (hasSwung || phase == MatchPhase.ballInPlay) {
      // Explosive full follow-through arc matching shot direction!
      final dirSign = selectedDirection.angleDeg >= 0 ? 1.0 : -1.0;
      final swingT = phase == MatchPhase.ballInPlay
          ? (phaseProgress * 2.2).clamp(0.0, 1.0)
          : 1.0;
      if (selectedShotType == ShotType.defend) {
        batAngle = 0.08;
        handsOffset = Offset(base.dx + 20 * s, base.dy - 40 * s);
      } else {
        batAngle = dirSign * (-1.1 + swingT * 2.65);
        handsOffset = Offset(
          base.dx + 18 * s + dirSign * swingT * 10,
          base.dy - 52 * s - swingT * (selectedShotType == ShotType.lofted ? 18 : 6),
        );
      }
    } else {
      // Ready stance tapping bat gently
      batAngle = -0.25;
      handsOffset = Offset(base.dx + 15 * s, base.dy - 46 * s);
    }

    // Draw gloved arms connecting shoulders to bat handle
    final rightShoulder = Offset(base.dx + 13 * s, base.dy - 65 * s);
    final leftShoulder = Offset(base.dx - 11 * s, base.dy - 64 * s);
    final armPaint = Paint()
      ..color = battingTeamColor
      ..strokeWidth = 6.4 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(rightShoulder, handsOffset, armPaint);
    canvas.drawLine(leftShoulder, handsOffset, armPaint);

    // Draw realistic Willow Cricket Bat
    canvas.save();
    canvas.translate(handsOffset.dx, handsOffset.dy);
    canvas.rotate(batAngle);
    // Handle
    canvas.drawLine(
      Offset.zero,
      Offset(0, 12 * s),
      Paint()
        ..color = const Color(0xFF1F2937)
        ..strokeWidth = 4.2 * s
        ..strokeCap = StrokeCap.round,
    );
    // Blade
    final bladeRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(-5.2 * s, 10 * s, 10.4 * s, 34 * s),
      Radius.circular(2.5 * s),
    );
    canvas.drawRRect(
      bladeRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF3D49B), Color(0xFFD9B06C), Color(0xFFF3D49B)],
        ).createShader(Rect.fromLTWH(-5.2 * s, 10 * s, 10.4 * s, 34 * s)),
    );
    canvas.drawRRect(
      bladeRect,
      Paint()
        ..color = const Color(0xFF78350F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.restore();

    // Batting Gloves
    canvas.drawCircle(
      handsOffset,
      5.5 * s,
      Paint()..color = Colors.white,
    );
  }

  /// Draw both batters running visibly back and forth on the 3D pitch during MatchPhase.running!
  void _drawRunningPartners3d(Canvas canvas, Size size) {
    final t = isActivelyRunning ? runnerProgress.clamp(0.0, 1.0) : 0.0;
    final strikerDepth = strikerAtBottomEnd ? (0.90 - t * 0.78) : (0.12 + t * 0.78);
    final nonStrikerDepth =
        strikerAtBottomEnd ? (0.12 + t * 0.78) : (0.90 - t * 0.78);

    _drawSingleRunner3d(canvas, size, line: -0.35, depth: strikerDepth, highlight: true);
    _drawSingleRunner3d(canvas, size, line: 0.35, depth: nonStrikerDepth, highlight: false);
  }

  void _drawSingleRunner3d(
    Canvas canvas,
    Size size, {
    required double line,
    required double depth,
    required bool highlight,
  }) {
    final base = _projectPitch(size, line: line, depth: depth);
    final s = _depthScale(depth) * 1.15;
    final stride = isActivelyRunning ? sin(runnerProgress * pi * 8) * 10 * s : 0.0;

    canvas.drawOval(
      Rect.fromCenter(center: base, width: 26 * s, height: 8 * s),
      Paint()..color = Colors.black.withValues(alpha: 0.34),
    );
    canvas.drawLine(
      Offset(base.dx - 4 * s, base.dy - 22 * s),
      Offset(base.dx - 5 * s - stride, base.dy),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 5 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(base.dx + 4 * s, base.dy - 22 * s),
      Offset(base.dx + 5 * s + stride, base.dy),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 5 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(base.dx, base.dy - 36 * s),
          width: 22 * s,
          height: 26 * s,
        ),
        Radius.circular(6 * s),
      ),
      Paint()..color = highlight ? battingTeamColor : battingTeamColor.withValues(alpha: 0.8),
    );
    canvas.drawCircle(
      Offset(base.dx, base.dy - 56 * s),
      8.5 * s,
      Paint()..color = battingTeamColor,
    );
  }

  /// 3D incoming cricket ball rushing directly from the bowler's hand toward the batter!
  void _drawIncomingBall3d(Canvas canvas, Size size) {
    final delivery = activeDelivery;
    if (delivery == null) return;

    // Normalize ball flight starting after brief run-up
    final flightT = ((phaseProgress - 0.12) / 0.88).clamp(0.0, 1.0);
    if (phaseProgress < 0.12) return;

    final bounceDepth = (0.28 + delivery.length * 0.56).clamp(0.28, 0.84);
    final bounceLine = delivery.line * 0.85;
    final endLine = bounceLine + delivery.type.swing * 0.55;

    // Always display glowing pitch bounce marker so user reads line & length like real cricket!
    final bouncePos = _projectPitch(size, line: bounceLine, depth: bounceDepth);
    final bounceScale = _depthScale(bounceDepth);
    canvas.drawOval(
      Rect.fromCenter(
        center: bouncePos,
        width: 26 * bounceScale,
        height: 11 * bounceScale,
      ),
      Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.42),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: bouncePos,
        width: 14 * bounceScale,
        height: 6 * bounceScale,
      ),
      Paint()..color = const Color(0xFFFEF3C7),
    );

    // Compute current 3D position (depth, line, height)
    final double curDepth;
    final double curLine;
    final double curHeight;
    if (flightT < bounceDepth) {
      final segT = (flightT / bounceDepth).clamp(0.0, 1.0);
      curDepth = 0.08 + (bounceDepth - 0.08) * segT;
      curLine = -0.18 + (bounceLine + 0.18) * segT;
      curHeight = (1.0 - segT) * 58 + sin(segT * pi) * 28;
    } else {
      final segT = ((flightT - bounceDepth) / (1.0 - bounceDepth)).clamp(0.0, 1.0);
      curDepth = bounceDepth + (1.02 - bounceDepth) * segT;
      curLine = bounceLine + (endLine - bounceLine) * segT;
      final bounceLift = delivery.type == DeliveryType.bouncer
          ? 74.0
          : (delivery.type == DeliveryType.yorker ? 16.0 : 42.0);
      curHeight = sin(segT * pi) * bounceLift;
    }

    final groundPos = _projectPitch(size, line: curLine, depth: curDepth);
    final ballPos = _projectPitch(
      size,
      line: curLine,
      depth: curDepth,
      height: curHeight,
    );
    final ballRadius = 3.2 + 9.2 * pow(curDepth.clamp(0.0, 1.0), 1.45).toDouble();

    // Closing green timing ring around sweet spot!
    if (isPlayerBatting) {
      final distToSweet = (phaseProgress - MatchViewModel.sweetSpotProgress).abs();
      final inZone = distToSweet <= 0.14;
      final ringPos = _projectPitch(size, line: endLine, depth: 0.88, height: 22);
      final ringR = (1.0 - (phaseProgress / 0.84).clamp(0.0, 1.0)) * 34 + 14;
      canvas.drawCircle(
        ringPos,
        ringR,
        Paint()
          ..color = inZone
              ? const Color(0xFF10B981).withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = inZone ? 3.8 : 1.6,
      );
    }

    // Motion tail streak
    final tailStart = Offset(
      ballPos.dx + (bouncePos.dx - ballPos.dx) * 0.18,
      ballPos.dy - 14 * (1 - curDepth),
    );
    canvas.drawLine(
      tailStart,
      ballPos,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.38)
        ..strokeWidth = ballRadius * 0.9
        ..strokeCap = StrokeCap.round,
    );

    // Shadow on pitch
    canvas.drawOval(
      Rect.fromCenter(
        center: groundPos,
        width: ballRadius * 2.0,
        height: ballRadius * 0.85,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.36),
    );

    // Bright T20 White Leather Ball with crimson seam!
    canvas.drawCircle(ballPos, ballRadius, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawCircle(
      ballPos,
      ballRadius,
      Paint()
        ..color = const Color(0xFFDC2626)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (1.1 + ballRadius * 0.16),
    );
    // Seam curve
    canvas.drawLine(
      Offset(ballPos.dx - ballRadius * 0.65, ballPos.dy - ballRadius * 0.35),
      Offset(ballPos.dx + ballRadius * 0.65, ballPos.dy + ballRadius * 0.35),
      Paint()
        ..color = const Color(0xFFDC2626)
        ..strokeWidth = (0.9 + ballRadius * 0.12),
    );
  }

  /// Towering 3D shot trajectory flying straight into the stadium stands!
  void _drawShotBall3d(Canvas canvas, Size size) {
    final event = lastEvent;
    if (event == null || event.shotAngleDeg == null) return;

    final start = _projectPitch(size, line: 0, depth: 0.88, height: 28);
    final dirNorm = (event.shotAngleDeg! / 115.0).clamp(-0.92, 0.92);
    final endX = size.width * (0.5 + dirNorm * 0.48);
    final horizonY = size.height * 0.34;
    final endY = event.isBoundarySix
        ? horizonY * 0.56 // Over the roof into the upper tier!
        : (event.isBoundaryFour ? horizonY + 8 : horizonY + (size.height - horizonY) * 0.42);
    final target = Offset(endX, endY);

    final double t;
    if (phase == MatchPhase.running) {
      t = (1.0 - throwProgress.clamp(0.0, 1.0));
    } else if (phase == MatchPhase.ballInPlay) {
      t = Curves.easeOutCubic.transform(phaseProgress.clamp(0.0, 1.0));
    } else {
      t = 1.0;
    }

    final liftPeak = event.isBoundarySix
        ? size.height * 0.30
        : (event.isBoundaryFour ? size.height * 0.14 : size.height * 0.08);
    final ballPos = Offset(
      start.dx + (target.dx - start.dx) * t,
      start.dy + (target.dy - start.dy) * t - sin(t * pi) * liftPeak,
    );

    final trailColor = phase == MatchPhase.running
        ? const Color(0xFFEF4444)
        : (event.isBoundarySix
            ? const Color(0xFFF59E0B)
            : (event.isBoundaryFour
                ? const Color(0xFF34D399)
                : Colors.white.withValues(alpha: 0.72)));

    // Draw smooth parabolic arc trail
    final trailPath = Path()..moveTo(start.dx, start.dy);
    const steps = 20;
    for (int i = 1; i <= steps; i++) {
      final st = (i / steps) * t;
      final px = start.dx + (target.dx - start.dx) * st;
      final py = start.dy + (target.dy - start.dy) * st - sin(st * pi) * liftPeak;
      trailPath.lineTo(px, py);
    }
    canvas.drawPath(
      trailPath,
      Paint()
        ..color = trailColor.withValues(alpha: event.isBoundarySix ? 0.85 : 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = event.isBoundarySix ? 4.2 : 2.6
        ..strokeCap = StrokeCap.round,
    );

    final radius = (10.0 - 6.0 * t).clamp(3.2, 10.5);
    canvas.drawCircle(ballPos, radius, Paint()..color = Colors.white);
    canvas.drawCircle(
      ballPos,
      radius,
      Paint()
        ..color = trailColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void _drawImpactBurst(Canvas canvas, Size size) {
    final pos = _projectPitch(size, line: 0, depth: 0.88, height: 28);
    final t = (phaseProgress / 0.22).clamp(0.0, 1.0);
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    final burstColor = lastEvent?.isBoundarySix == true
        ? const Color(0xFFF59E0B)
        : (lastEvent?.isBoundaryFour == true
            ? const Color(0xFF34D399)
            : Colors.white);

    canvas.drawCircle(
      pos,
      14 + t * 38,
      Paint()
        ..color = burstColor.withValues(alpha: alpha * 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0 * (1 - t * 0.5),
    );
    for (int i = 0; i < 8; i++) {
      final angle = (i / 8) * 2 * pi;
      final p1 = Offset(pos.dx + cos(angle) * (8 + t * 18), pos.dy + sin(angle) * (8 + t * 18));
      final p2 = Offset(pos.dx + cos(angle) * (20 + t * 32), pos.dy + sin(angle) * (20 + t * 32));
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = burstColor.withValues(alpha: alpha * 0.85)
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawCelebrationBurst(Canvas canvas, Size size) {
    final event = lastEvent;
    if (event == null) return;
    if (!event.isBoundaryFour && !event.isBoundarySix && !event.isWicket) return;

    final color = event.isWicket
        ? const Color(0xFFEF4444)
        : (event.isBoundarySix
            ? const Color(0xFFF59E0B)
            : const Color(0xFF34D399));

    final t = phaseProgress.clamp(0.0, 1.0);
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    final center = Offset(size.width * 0.5, size.height * 0.42);
    for (int i = 0; i < 18; i++) {
      final angle = (i / 18) * 2 * pi;
      final r = (40 + t * 145);
      canvas.drawCircle(
        Offset(center.dx + cos(angle) * r, center.dy + sin(angle) * r),
        (1 - t * 0.4) * 5.0,
        Paint()..color = color.withValues(alpha: alpha * 0.85),
      );
    }
  }

  void _drawBroadcastVignette(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: 0.92,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.28),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant Broadcast3dPainter oldDelegate) => true;
}
