import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';
import 'package:cricket_clash/ui/features/match/view_models/match_view_model.dart';

/// Compact interactive prompt asking the player whether to consult the 3rd Umpire (DRS).
class DrsPromptOverlay extends StatelessWidget {
  const DrsPromptOverlay({super.key, required this.vm});

  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final isBowlingAppeal = vm.drsPromptIsBowlingAppeal;
    final event = vm.pendingEvent;
    final timeFrac =
        (vm.drsPromptTimeLeft / MatchViewModel.drsPromptMaxSeconds)
            .clamp(0.0, 1.0);

    final String title = isBowlingAppeal ? 'CLOSE LBW APPEAL!' : 'UMPIRE: OUT!';
    final String subtitle = isBowlingAppeal
        ? 'Ball looked close to the stumps. Go upstairs to the 3rd Umpire?'
        : '${switch (event?.dismissalType) {
            DismissalType.lbw => 'Given LBW',
            DismissalType.caught => 'Given Caught Out',
            DismissalType.stumped => 'Given Stumped',
            DismissalType.runOut => 'Given Run Out',
            _ => 'Given Out',
          }} • Review with the 3rd Umpire?';

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.gold, width: 2.0),
            boxShadow: [
              BoxShadow(
                color: AppTheme.gold.withValues(alpha: 0.25),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.gold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.gold),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.tv, color: AppTheme.gold, size: 15),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '3RD UMPIRE • ${vm.playerReviewsLeft} DRS LEFT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.gold,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: isBowlingAppeal ? AppTheme.sky : AppTheme.crimson,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              // Countdown bar
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: timeFrac,
                  minHeight: 7,
                  backgroundColor: AppTheme.bgDeep,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    timeFrac < 0.35 ? AppTheme.crimson : AppTheme.gold,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${vm.drsPromptTimeLeft.ceil()}s remaining',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('drs_decline_btn'),
                      onPressed: vm.declineThirdUmpire,
                      child: Text(isBowlingAppeal ? 'SKIP' : 'ACCEPT OUT'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const Key('drs_review_btn'),
                      onPressed: vm.requestThirdUmpire,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.gold,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(Icons.live_tv, size: 18),
                      label: const Text('ASK 3RD UMPIRE'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Broadcast Big-Screen TV Replay modal for the 3rd Umpire decision.
class ThirdUmpireReplayOverlay extends StatelessWidget {
  const ThirdUmpireReplayOverlay({super.key, required this.vm});

  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final result = vm.activeDrsResult;
    if (result == null) return const SizedBox.shrink();

    final step = vm.drsRevealStep;
    final verdictReady = step >= 3;

    final bool goodNewsForPlayer = result.originalOut
        ? (result.outcome == DrsOutcome.notOutOverturned)
        : (result.outcome == DrsOutcome.notOutOverturned);

    final Color verdictColor = verdictReady
        ? (goodNewsForPlayer
            ? AppTheme.emeraldBright
            : (result.outcome == DrsOutcome.umpiresCallOut ||
                    result.outcome == DrsOutcome.umpiresCallNotOut
                ? AppTheme.gold
                : AppTheme.crimson))
        : AppTheme.sky;

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.84),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(18),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF081412),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: verdictReady ? verdictColor : AppTheme.sky,
              width: 2.2,
            ),
            boxShadow: [
              BoxShadow(
                color: verdictColor.withValues(alpha: 0.28),
                blurRadius: 28,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.crimson,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '● TV REPLAY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '3RD UMPIRE • ${result.type.techLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.goldLight,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Animated TV visual panel
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 128,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _DrsVisualPainter(
                      result: result,
                      progress: (vm.drsElapsed / 2.55).clamp(0.0, 1.0),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Progressive 3-step checks
              for (int i = 0; i < result.checks.length; i++)
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 250),
                  opacity: step >= i ? 1.0 : 0.22,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppTheme.bgCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: step >= i
                            ? AppTheme.emerald.withValues(alpha: 0.45)
                            : AppTheme.borderSubtle,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          step >= i
                              ? Icons.check_circle_outline
                              : Icons.hourglass_bottom,
                          size: 15,
                          color: step >= i
                              ? AppTheme.emeraldBright
                              : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            result.checks[i],
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              if (verdictReady) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: verdictColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: verdictColor, width: 2),
                  ),
                  child: Column(
                    children: [
                      Text(
                        result.headline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: verdictColor,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        result.detail,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('drs_continue_btn'),
                    onPressed: vm.dismissThirdUmpire,
                    style: FilledButton.styleFrom(
                      backgroundColor: verdictColor,
                      foregroundColor: Colors.black,
                    ),
                    child: const Text('CONTINUE MATCH'),
                  ),
                ),
              ] else ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'DECISION PENDING...',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                      color: AppTheme.gold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DrsVisualPainter extends CustomPainter {
  _DrsVisualPainter({
    required this.result,
    required this.progress,
  });

  final DrsReviewResult result;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // Broadcast monitor background
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0A241A),
    );

    // Subtle scan grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    switch (result.type) {
      case DrsReviewType.caught:
        _drawUltraEdge(canvas, size);
      case DrsReviewType.runOut:
      case DrsReviewType.stumped:
        _drawCreaseReplay(canvas, size);
      case DrsReviewType.lbw:
        _drawBallTracking(canvas, size);
    }
  }

  void _drawUltraEdge(Canvas canvas, Size size) {
    final midY = size.height * 0.55;
    final path = Path();
    const samples = 64;
    final maxIdx = (samples * progress.clamp(0.15, 1.0)).round();

    for (int i = 0; i <= maxIdx; i++) {
      final t = i / samples;
      final x = 16 + t * (size.width - 32);
      final distFromCenter = (t - 0.52).abs();
      double amp = sin(t * 48) * 2.5;
      if (result.hasEdgeSpike && distFromCenter < 0.07) {
        amp = sin((t - 0.52) * 160) * 38 * (1 - distFromCenter / 0.07);
      }
      final y = midY + amp;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawLine(
      Offset(16, midY),
      Offset(size.width - 16, midY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.2)
        ..strokeWidth = 1,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = result.hasEdgeSpike
            ? const Color(0xFFEF4444)
            : const Color(0xFF34D399)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
  }

  void _drawCreaseReplay(Canvas canvas, Size size) {
    final creaseX = size.width * 0.58;
    final groundY = size.height * 0.78;

    // Ground
    canvas.drawRect(
      Rect.fromLTRB(0, groundY, size.width, size.height),
      Paint()..color = const Color(0xFFC7A371),
    );
    // White popping crease line
    canvas.drawLine(
      Offset(creaseX, groundY - 48),
      Offset(creaseX, groundY + 14),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3.5,
    );
    // Stumps behind crease
    final stumpX = creaseX + 42;
    canvas.drawLine(
      Offset(stumpX, groundY),
      Offset(stumpX, groundY - 58),
      Paint()
        ..color = const Color(0xFFFDE68A)
        ..strokeWidth = 5,
    );
    // Flashing bails
    canvas.drawCircle(
      Offset(stumpX, groundY - 60),
      6,
      Paint()..color = const Color(0xFFEF4444),
    );

    // Animated bat sliding toward crease
    final isSafe = result.batMarginNorm >= 0.0;
    final targetTipX = isSafe ? creaseX + 18 : creaseX - 18;
    final tipX = 24 + (targetTipX - 24) * progress.clamp(0.0, 1.0);
    canvas.drawLine(
      Offset(tipX - 58, groundY - 26),
      Offset(tipX, groundY - 3),
      Paint()
        ..color = const Color(0xFFE7C790)
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    // Marker dot on bat tip
    canvas.drawCircle(
      Offset(tipX, groundY - 3),
      5,
      Paint()
        ..color = isSafe ? const Color(0xFF10B981) : const Color(0xFFEF4444),
    );
  }

  void _drawBallTracking(Canvas canvas, Size size) {
    final start = Offset(30, size.height * 0.25);
    final bounce = Offset(size.width * 0.45, size.height * 0.78);
    final endY = result.isBallHittingStumps
        ? size.height * 0.50
        : size.height * 0.20;
    final end = Offset(size.width - 42, endY);

    // Stumps on right
    for (int i = 0; i < 3; i++) {
      final sx = size.width - 46 + i * 7.0;
      canvas.drawLine(
        Offset(sx, size.height * 0.82),
        Offset(sx, size.height * 0.34),
        Paint()
          ..color = const Color(0xFFFDE68A)
          ..strokeWidth = 3.5,
      );
    }

    // Track line
    final seg1End = progress < 0.5
        ? Offset.lerp(start, bounce, progress * 2)!
        : bounce;
    canvas.drawLine(
      start,
      seg1End,
      Paint()
        ..color = const Color(0xFF34D399)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    if (progress >= 0.5) {
      final seg2T = ((progress - 0.5) * 2).clamp(0.0, 1.0);
      final seg2End = Offset.lerp(bounce, end, seg2T)!;
      canvas.drawLine(
        bounce,
        seg2End,
        Paint()
          ..color = result.isBallHittingStumps
              ? const Color(0xFFEF4444)
              : const Color(0xFF38BDF8)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(seg2End, 6, Paint()..color = Colors.white);
    } else {
      canvas.drawCircle(seg1End, 6, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _DrsVisualPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
