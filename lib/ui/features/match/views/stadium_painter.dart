import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/domain/models/cricket_models.dart';
import '../view_models/match_view_model.dart';

/// Renders a live 60fps 2.5D cricket stadium, pitch, players, fielders, ball arc & effects.
class StadiumPainter extends CustomPainter {
  StadiumPainter({
    required this.phase,
    required this.phaseProgress,
    required this.isPlayerBatting,
    required this.battingTeamColor,
    required this.bowlingTeamColor,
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

  // Standard 9 outfielder positions (normalized polar: angleDeg, radiusFrac)
  static const List<(double, double)> _fielderSeeds = [
    (-140, 0.44), // Slip / Third man
    (-95, 0.62), // Point
    (-52, 0.70), // Extra cover
    (-20, 0.78), // Mid-off / Long-off
    (22, 0.78), // Mid-on / Long-on
    (56, 0.72), // Deep mid-wicket
    (96, 0.64), // Square leg
    (138, 0.56), // Fine leg
    (-72, 0.38), // Cover ring
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.52);
    final rx = min(size.width * 0.47, size.height * 0.46);
    final ry = min(size.height * 0.45, size.width * 0.48);

    _drawStadiumBackground(canvas, size, center, rx, ry);
    _drawOutfieldAndLines(canvas, center, rx, ry);

    // Pitch geometry inside center of the stadium
    final pitchWidth = rx * 0.25;
    final pitchTop = center.dy - ry * 0.34;
    final pitchBottom = center.dy + ry * 0.34;
    final pitchRect = Rect.fromLTRB(
      center.dx - pitchWidth / 2,
      pitchTop,
      center.dx + pitchWidth / 2,
      pitchBottom,
    );

    _drawPitch(canvas, pitchRect);

    // Direction guide wedge when player is batting
    if (isPlayerBatting &&
        (phase == MatchPhase.ready || phase == MatchPhase.delivering)) {
      _drawShotAimWedge(canvas, center, rx, ry, pitchRect);
    }

    // Interactive bowling target marker when player is bowling
    if (!isPlayerBatting &&
        (phase == MatchPhase.ready || phase == MatchPhase.bowlingMeter)) {
      _drawBowlingTarget(canvas, pitchRect);
    }

    // Stumps at bowler's end (top) and batter's end (bottom)
    final isBowled = (phase == MatchPhase.ballResult || phase == MatchPhase.ballInPlay) &&
        lastEvent?.isWicket == true &&
        lastEvent?.dismissalType == DismissalType.bowled;
    _drawStumps(
      canvas,
      Offset(center.dx, pitchTop + 10),
      scale: 0.82,
      shattered: false,
      shatterProgress: 0,
    );
    _drawStumps(
      canvas,
      Offset(center.dx, pitchBottom - 10),
      scale: 1.0,
      shattered: isBowled,
      shatterProgress: phase == MatchPhase.ballResult ? phaseProgress : 0.0,
    );

    // Compute ball position for fielders to react to
    final Offset? ballInPlayPos = _computeBallInPlayPosition(
      center,
      rx,
      ry,
      pitchRect,
    );

    _drawFielders(canvas, center, rx, ry, ballInPlayPos);
    _drawBowler(canvas, pitchRect);
    _drawBatter(canvas, pitchRect);
    _drawBallAndTrail(canvas, center, rx, ry, pitchRect);

    if (phase == MatchPhase.ballResult && lastEvent != null) {
      _drawCelebrationParticles(canvas, center, rx, ry);
    }
  }

  void _drawStadiumBackground(
    Canvas canvas,
    Size size,
    Offset center,
    double rx,
    double ry,
  ) {
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, 0.05),
        radius: 0.95,
        colors: [
          Color(0xFF0E3A26),
          Color(0xFF071B13),
          Color(0xFF040E0A),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Stadium stand seating ring
    final standRect = Rect.fromCenter(
      center: center,
      width: rx * 2.22,
      height: ry * 2.20,
    );
    canvas.drawOval(
      standRect,
      Paint()
        ..color = const Color(0xFF102420)
        ..style = PaintingStyle.fill,
    );
    canvas.drawOval(
      standRect,
      Paint()
        ..color = const Color(0xFF285848).withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Floodlight glow dots at the 4 stadium corners
    final lightPaint = Paint()
      ..color = const Color(0xFFFDE68A).withValues(alpha: 0.20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    final corners = [
      Offset(center.dx - rx * 0.95, center.dy - ry * 0.90),
      Offset(center.dx + rx * 0.95, center.dy - ry * 0.90),
      Offset(center.dx - rx * 0.95, center.dy + ry * 0.88),
      Offset(center.dx + rx * 0.95, center.dy + ry * 0.88),
    ];
    for (final c in corners) {
      canvas.drawCircle(c, 22, lightPaint);
      canvas.drawCircle(c, 4, Paint()..color = const Color(0xFFFEF3C7));
    }
  }

  void _drawOutfieldAndLines(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
  ) {
    // Base lush emerald turf
    final outfieldRect = Rect.fromCenter(
      center: center,
      width: rx * 2.04,
      height: ry * 2.04,
    );
    canvas.drawOval(
      outfieldRect,
      Paint()..color = const Color(0xFF156E3B),
    );

    // Concentric mowed turf rings
    const ringFractions = [0.92, 0.76, 0.60, 0.44];
    for (int i = 0; i < ringFractions.length; i++) {
      final f = ringFractions[i];
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: rx * 2.0 * f,
          height: ry * 2.0 * f,
        ),
        Paint()
          ..color = i.isEven
              ? const Color(0xFF1A7D43)
              : const Color(0xFF156E3B),
      );
    }

    // 30-yard inner fielding circle (dashed white ring)
    final innerCirclePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    const dashCount = 36;
    for (int i = 0; i < dashCount; i += 2) {
      final start = (i / dashCount) * 2 * pi;
      final sweep = (1 / dashCount) * 2 * pi;
      canvas.drawArc(
        Rect.fromCenter(
          center: center,
          width: rx * 1.12,
          height: ry * 1.12,
        ),
        start,
        sweep,
        false,
        innerCirclePaint,
      );
    }

    // Bright boundary rope
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: rx * 1.94,
        height: ry * 1.94,
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
  }

  void _drawPitch(Canvas canvas, Rect pitchRect) {
    // Pitch border shadow
    final rrect = RRect.fromRectAndRadius(pitchRect, const Radius.circular(6));
    canvas.drawRRect(
      rrect.shift(const Offset(0, 2)),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );

    // Warm clay/sand cricket pitch gradient
    final pitchPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFD6B483),
          Color(0xFFE3C696),
          Color(0xFFD2AD7A),
        ],
      ).createShader(pitchRect);
    canvas.drawRRect(rrect, pitchPaint);

    // Subtle worn batting patches
    final patchPaint = Paint()..color = const Color(0xFFB8925F).withValues(alpha: 0.45);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pitchRect.center.dx, pitchRect.top + pitchRect.height * 0.24),
        width: pitchRect.width * 0.45,
        height: pitchRect.height * 0.14,
      ),
      patchPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pitchRect.center.dx, pitchRect.bottom - pitchRect.height * 0.24),
        width: pitchRect.width * 0.45,
        height: pitchRect.height * 0.14,
      ),
      patchPaint,
    );

    // Popping & bowling creases
    final creasePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 1.6;
    final topCreaseY = pitchRect.top + 18;
    final bottomCreaseY = pitchRect.bottom - 18;

    // Top crease (bowler)
    canvas.drawLine(
      Offset(pitchRect.left - 4, topCreaseY),
      Offset(pitchRect.right + 4, topCreaseY),
      creasePaint,
    );
    // Bottom crease (batter)
    canvas.drawLine(
      Offset(pitchRect.left - 4, bottomCreaseY),
      Offset(pitchRect.right + 4, bottomCreaseY),
      creasePaint,
    );
    // Return creases
    canvas.drawLine(
      Offset(pitchRect.left + 3, pitchRect.top + 4),
      Offset(pitchRect.left + 3, topCreaseY),
      creasePaint,
    );
    canvas.drawLine(
      Offset(pitchRect.right - 3, pitchRect.top + 4),
      Offset(pitchRect.right - 3, topCreaseY),
      creasePaint,
    );
    canvas.drawLine(
      Offset(pitchRect.left + 3, bottomCreaseY),
      Offset(pitchRect.left + 3, pitchRect.bottom - 4),
      creasePaint,
    );
    canvas.drawLine(
      Offset(pitchRect.right - 3, bottomCreaseY),
      Offset(pitchRect.right - 3, pitchRect.bottom - 4),
      creasePaint,
    );
  }

  void _drawShotAimWedge(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
    Rect pitchRect,
  ) {
    final origin = Offset(pitchRect.center.dx, pitchRect.bottom - 20);
    // Convert cricket shot angle (0 = straight up toward bowler, -90 = left/off, +90 = right/leg)
    // to canvas radians (-pi/2 = up).
    final rad = (-90 + selectedDirection.angleDeg) * pi / 180;
    final sweep = 28 * pi / 180;
    final reach = min(rx, ry) * (selectedShotType == ShotType.lofted ? 0.85 : 0.62);

    final wedgeColor = switch (selectedShotType) {
      ShotType.lofted => const Color(0xFFF59E0B),
      ShotType.grounded => const Color(0xFF34D399),
      ShotType.defend => const Color(0xFF38BDF8),
    };

    final path = Path()
      ..moveTo(origin.dx, origin.dy)
      ..arcTo(
        Rect.fromCircle(center: origin, radius: reach),
        rad - sweep / 2,
        sweep,
        false,
      )
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [
            wedgeColor.withValues(alpha: 0.34),
            wedgeColor.withValues(alpha: 0.03),
          ],
        ).createShader(Rect.fromCircle(center: origin, radius: reach)),
    );

    // Center direction arrow line
    final tip = Offset(
      origin.dx + cos(rad) * reach * 0.72,
      origin.dy + sin(rad) * reach * 0.72,
    );
    canvas.drawLine(
      origin,
      tip,
      Paint()
        ..color = wedgeColor.withValues(alpha: 0.75)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawBowlingTarget(Canvas canvas, Rect pitchRect) {
    final tx = pitchRect.center.dx + targetLine * (pitchRect.width * 0.48);
    final ty = pitchRect.top + 22 + targetLength * (pitchRect.height - 44);
    final targetPos = Offset(tx, ty);

    final zoneColor = targetLength >= 0.75
        ? const Color(0xFFEF4444)
        : (targetLength <= 0.36
            ? const Color(0xFFF59E0B)
            : const Color(0xFF10B981));

    canvas.drawCircle(
      targetPos,
      13,
      Paint()..color = zoneColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      targetPos,
      11,
      Paint()
        ..color = zoneColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawCircle(targetPos, 3.2, Paint()..color = Colors.white);
  }

  void _drawStumps(
    Canvas canvas,
    Offset baseCenter, {
    required double scale,
    required bool shattered,
    required double shatterProgress,
  }) {
    final stumpPaint = Paint()
      ..color = const Color(0xFFFDF2D0)
      ..strokeWidth = 2.2 * scale
      ..strokeCap = StrokeCap.round;

    final spacing = 4.2 * scale;
    final height = 11.0 * scale;

    for (int i = -1; i <= 1; i++) {
      final x = baseCenter.dx + i * spacing;
      if (shattered) {
        final tilt = i * 0.6 + (i == 0 ? 0.35 : 0.0);
        final fly = shatterProgress.clamp(0.0, 1.0);
        canvas.drawLine(
          Offset(x, baseCenter.dy),
          Offset(x + tilt * 14 * fly, baseCenter.dy - height + 4 * fly),
          stumpPaint,
        );
      } else {
        canvas.drawLine(
          Offset(x, baseCenter.dy),
          Offset(x, baseCenter.dy - height),
          stumpPaint,
        );
      }
    }

    // Bails
    final bailPaint = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 1.8 * scale;
    if (shattered) {
      final fly = shatterProgress.clamp(0.0, 1.0);
      canvas.drawLine(
        Offset(baseCenter.dx - 8 - 10 * fly, baseCenter.dy - height - 10 * fly),
        Offset(baseCenter.dx - 2 - 10 * fly, baseCenter.dy - height - 14 * fly),
        bailPaint,
      );
      canvas.drawLine(
        Offset(baseCenter.dx + 4 + 12 * fly, baseCenter.dy - height - 12 * fly),
        Offset(baseCenter.dx + 10 + 12 * fly, baseCenter.dy - height - 8 * fly),
        bailPaint,
      );
    } else {
      canvas.drawLine(
        Offset(baseCenter.dx - spacing, baseCenter.dy - height),
        Offset(baseCenter.dx + spacing, baseCenter.dy - height),
        bailPaint,
      );
    }
  }

  void _drawFielders(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
    Offset? ballPos,
  ) {
    final jerseyPaint = Paint()..color = bowlingTeamColor;
    final outlinePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final (angleDeg, radiusFrac) in _fielderSeeds) {
      final rad = (-90 + angleDeg) * pi / 180;
      var pos = Offset(
        center.dx + cos(rad) * rx * radiusFrac,
        center.dy + sin(rad) * ry * radiusFrac,
      );

      // Fielders sprint toward ball when ball is in play
      if (ballPos != null && phase == MatchPhase.ballInPlay) {
        final dist = (ballPos - pos).distance;
        if (dist < rx * 0.72) {
          final chaseFactor = (0.45 * phaseProgress).clamp(0.0, 0.55);
          pos = Offset.lerp(pos, ballPos, chaseFactor)!;
        }
      }

      // Shadow
      canvas.drawOval(
        Rect.fromCenter(center: pos.translate(0, 5), width: 10, height: 5),
        Paint()..color = Colors.black.withValues(alpha: 0.28),
      );
      // Body dot
      canvas.drawCircle(pos, 5.2, jerseyPaint);
      canvas.drawCircle(pos, 5.2, outlinePaint);
    }

    // Wicketkeeper behind batter's stumps
    final keeperPos = Offset(center.dx, center.dy + ry * 0.44);
    canvas.drawCircle(keeperPos, 5.5, jerseyPaint);
    canvas.drawCircle(keeperPos, 5.5, outlinePaint);
  }

  void _drawBowler(Canvas canvas, Rect pitchRect) {
    final runUpT = phase == MatchPhase.delivering
        ? (phaseProgress * 3.5).clamp(0.0, 1.0)
        : 0.0;
    final bowlerY = (pitchRect.top - 22) + runUpT * 28;
    final bowlerPos = Offset(pitchRect.center.dx - 5, bowlerY);

    canvas.drawCircle(
      bowlerPos.translate(0, 6),
      6,
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );
    canvas.drawCircle(bowlerPos, 7.0, Paint()..color = bowlingTeamColor);
    canvas.drawCircle(
      bowlerPos,
      7.0,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Head
    canvas.drawCircle(
      bowlerPos.translate(0, -6),
      3.5,
      Paint()..color = const Color(0xFFFDE68A),
    );
  }

  void _drawBatter(Canvas canvas, Rect pitchRect) {
    final bottomY = pitchRect.bottom - 20;
    final topY = pitchRect.top + 20;
    final double t = isActivelyRunning ? runnerProgress.clamp(0.0, 1.0) : 0.0;

    final double strikerY = strikerAtBottomEnd
        ? bottomY + (topY - bottomY) * t
        : topY + (bottomY - topY) * t;
    final double nonStrikerY = strikerAtBottomEnd
        ? topY + (bottomY - topY) * t
        : bottomY + (topY - bottomY) * t;

    final batterPos = Offset(pitchRect.center.dx + 6, strikerY);
    final nonStrikerPos = Offset(pitchRect.center.dx - 7, nonStrikerY);

    // Draw running path glow when running between wickets
    if (phase == MatchPhase.running) {
      canvas.drawLine(
        Offset(pitchRect.center.dx + 6, bottomY),
        Offset(pitchRect.center.dx + 6, topY),
        Paint()
          ..color = const Color(0xFF34D399).withValues(alpha: 0.38)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(pitchRect.center.dx - 7, bottomY),
        Offset(pitchRect.center.dx - 7, topY),
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: 0.28)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // Draw non-striker runner
    if (phase == MatchPhase.running || phase == MatchPhase.ballInPlay) {
      canvas.drawOval(
        Rect.fromCenter(center: nonStrikerPos.translate(0, 6), width: 12, height: 5),
        Paint()..color = Colors.black.withValues(alpha: 0.28),
      );
      canvas.drawCircle(
        nonStrikerPos,
        6.5,
        Paint()..color = battingTeamColor.withValues(alpha: 0.9),
      );
      canvas.drawCircle(
        nonStrikerPos,
        6.5,
        Paint()
          ..color = Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    // Shadow
    canvas.drawOval(
      Rect.fromCenter(center: batterPos.translate(0, 7), width: 14, height: 6),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Jersey body
    canvas.drawCircle(batterPos, 7.8, Paint()..color = battingTeamColor);
    canvas.drawCircle(
      batterPos,
      7.8,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Helmet
    canvas.drawCircle(
      batterPos.translate(0, -6.5),
      4.2,
      Paint()..color = battingTeamColor.withValues(alpha: 0.9),
    );
    canvas.drawCircle(
      batterPos.translate(0, -6.5),
      4.2,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Cricket Bat (swings when ball is hit or swing triggered)
    double batAngle = 0.65; // resting stance
    if (hasSwung || phase == MatchPhase.ballInPlay) {
      final dirSign = selectedDirection.angleDeg >= 0 ? 1.0 : -1.0;
      batAngle = dirSign * -1.4;
    }

    canvas.save();
    canvas.translate(batterPos.dx - 4, batterPos.dy + 1);
    canvas.rotate(batAngle);
    final batRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-2.2, 0, 4.4, 16),
      const Radius.circular(1.5),
    );
    canvas.drawRRect(batRect, Paint()..color = const Color(0xFFE7C790));
    canvas.drawRRect(
      batRect,
      Paint()
        ..color = const Color(0xFF78350F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.restore();
  }

  Offset? _computeBallInPlayPosition(
    Offset center,
    double rx,
    double ry,
    Rect pitchRect,
  ) {
    final event = lastEvent;
    if (event == null || event.shotAngleDeg == null) return null;
    if (phase != MatchPhase.ballInPlay &&
        phase != MatchPhase.running &&
        phase != MatchPhase.ballResult) {
      return null;
    }

    final origin = Offset(pitchRect.center.dx, pitchRect.bottom - 20);
    final rad = (-90 + event.shotAngleDeg!) * pi / 180;
    final maxDistX = rx * 0.98 * event.shotDistanceNorm;
    final maxDistY = ry * 0.98 * event.shotDistanceNorm;
    final outfieldSpot = Offset(
      origin.dx + cos(rad) * maxDistX,
      origin.dy + sin(rad) * maxDistY,
    );

    if (phase == MatchPhase.running) {
      // Fielder gathers and throws ball back to the bottom stumps!
      final throwT = throwProgress.clamp(0.0, 1.0);
      if (throwT < 0.45) {
        return outfieldSpot;
      }
      final flyT = ((throwT - 0.45) / 0.55).clamp(0.0, 1.0);
      return Offset.lerp(outfieldSpot, origin, flyT)!;
    }

    final t = phase == MatchPhase.ballInPlay
        ? Curves.easeOutCubic.transform(phaseProgress.clamp(0.0, 1.0))
        : 1.0;

    return Offset(
      origin.dx + cos(rad) * maxDistX * t,
      origin.dy + sin(rad) * maxDistY * t,
    );
  }

  void _drawBallAndTrail(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
    Rect pitchRect,
  ) {
    final delivery = activeDelivery;

    // 1. Delivering ball down the pitch
    if (phase == MatchPhase.delivering && delivery != null) {
      final start = Offset(pitchRect.center.dx - 3, pitchRect.top + 14);
      final bounceX =
          pitchRect.center.dx + delivery.line * (pitchRect.width * 0.45);
      final bounceY =
          pitchRect.top + 22 + delivery.length * (pitchRect.height - 44);
      final bounce = Offset(bounceX, bounceY);
      final endX = bounceX + delivery.type.swing * (pitchRect.width * 0.35);
      final end = Offset(endX, pitchRect.bottom - 16);

      // Show glowing bounce spot marker & pulsing timing ring near sweet spot
      canvas.drawCircle(
        bounce,
        7.5,
        Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.35),
      );
      canvas.drawCircle(
        bounce,
        3.2,
        Paint()..color = const Color(0xFFFDE68A),
      );

      // Compute current ball position along start -> bounce -> end
      final split = delivery.length.clamp(0.28, 0.82);
      final Offset ballPos;
      final double elevation;
      if (phaseProgress < split) {
        final segT = (phaseProgress / split).clamp(0.0, 1.0);
        ballPos = Offset.lerp(start, bounce, segT)!;
        elevation = sin(segT * pi) * 14 * (1 - segT * 0.4);
      } else {
        final segT = ((phaseProgress - split) / (1.0 - split)).clamp(0.0, 1.0);
        ballPos = Offset.lerp(bounce, end, segT)!;
        elevation = sin(segT * pi) * (delivery.type == DeliveryType.bouncer ? 16 : 8);
      }

      // Timing halo at batter's crease when player is batting
      if (isPlayerBatting) {
        final distToSweet =
            (phaseProgress - MatchViewModel.sweetSpotProgress).abs();
        final inZone = distToSweet <= 0.14;
        final ringRadius = (1.0 - (phaseProgress / 0.85).clamp(0.0, 1.0)) * 28 + 10;
        canvas.drawCircle(
          end,
          ringRadius,
          Paint()
            ..color = inZone
                ? const Color(0xFF10B981).withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = inZone ? 3.2 : 1.6,
        );
      }

      _drawCricketBall(canvas, ballPos, elevation: elevation, radius: 4.8);
      return;
    }

    // 2. Ball hit into outfield / returning throw during running
    if ((phase == MatchPhase.ballInPlay ||
            phase == MatchPhase.running ||
            phase == MatchPhase.ballResult) &&
        lastEvent?.shotAngleDeg != null) {
      final event = lastEvent!;
      final origin = Offset(pitchRect.center.dx, pitchRect.bottom - 20);
      final ballPos = _computeBallInPlayPosition(center, rx, ry, pitchRect);
      if (ballPos == null) return;

      final double arcHeight;
      if (phase == MatchPhase.running) {
        final flyT = ((throwProgress - 0.45) / 0.55).clamp(0.0, 1.0);
        arcHeight = throwProgress >= 0.45 ? sin(flyT * pi) * 18.0 : 0.0;
      } else {
        final t = phase == MatchPhase.ballInPlay ? phaseProgress : 1.0;
        arcHeight = sin(t * pi) * (event.shotLoftHeight * 52.0);
      }

      // Glowing shot / throw trail
      final trailColor = phase == MatchPhase.running
          ? const Color(0xFFEF4444)
          : (event.isBoundarySix
              ? const Color(0xFFF59E0B)
              : (event.isBoundaryFour
                  ? const Color(0xFF34D399)
                  : Colors.white.withValues(alpha: 0.75)));
      canvas.drawLine(
        origin,
        ballPos.translate(0, -arcHeight),
        Paint()
          ..color = trailColor.withValues(alpha: phase == MatchPhase.running ? 0.5 : 0.65)
          ..strokeWidth = event.isBoundarySix ? 3.4 : 2.2
          ..strokeCap = StrokeCap.round,
      );

      _drawCricketBall(
        canvas,
        ballPos,
        elevation: arcHeight,
        radius: 4.5 + (arcHeight / 28.0),
      );
    }
  }

  void _drawCricketBall(
    Canvas canvas,
    Offset groundPos, {
    required double elevation,
    required double radius,
  }) {
    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: groundPos,
        width: radius * 2.1,
        height: radius * 1.1,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    final aerialPos = groundPos.translate(0, -elevation);
    // Bright white/crimson leather ball (white ball T20 style with crisp red seam!)
    canvas.drawCircle(aerialPos, radius, Paint()..color = const Color(0xFFF8FAFC));
    canvas.drawCircle(
      aerialPos,
      radius,
      Paint()
        ..color = const Color(0xFFDC2626)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _drawCelebrationParticles(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
  ) {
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
    const count = 18;
    for (int i = 0; i < count; i++) {
      final angle = (i / count) * 2 * pi;
      final radius = min(rx, ry) * (0.25 + t * 0.72);
      final p = Offset(
        center.dx + cos(angle) * radius,
        center.dy + sin(angle) * radius,
      );
      canvas.drawCircle(
        p,
        (1.0 - t * 0.5) * 4.5,
        Paint()..color = color.withValues(alpha: alpha * 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(covariant StadiumPainter oldDelegate) => true;
}
