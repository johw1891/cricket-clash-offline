import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';

/// Modal bottom sheet showing full batting/bowling scorecard & visual Wagon Wheel.
class ScorecardSheet extends StatelessWidget {
  const ScorecardSheet({
    super.key,
    required this.currentInnings,
    this.firstInnings,
  });

  final InningsState currentInnings;
  final InningsState? firstInnings;

  @override
  Widget build(BuildContext context) {
    final tabs = <InningsState>[
      if (firstInnings != null && firstInnings != currentInnings) firstInnings!,
      currentInnings,
    ];

    return DefaultTabController(
      length: tabs.length,
      initialIndex: tabs.length - 1,
      child: Container(
        decoration: const BoxDecoration(
          color: AppTheme.bgSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.borderSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.scoreboard_outlined, color: AppTheme.gold),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'MATCH SCORECARD',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (tabs.length > 1)
              TabBar(
                indicatorColor: AppTheme.emerald,
                labelColor: AppTheme.emeraldBright,
                unselectedLabelColor: AppTheme.textSecondary,
                tabs: tabs
                    .map(
                      (inn) => Tab(
                        text:
                            '${inn.battingTeam.shortName} ${inn.runs}/${inn.wickets}',
                      ),
                    )
                    .toList(),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: TabBarView(
                children: tabs
                    .map((inn) => _InningsScorecardTab(innings: inn))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InningsScorecardTab extends StatelessWidget {
  const _InningsScorecardTab({required this.innings});

  final InningsState innings;

  @override
  Widget build(BuildContext context) {
    final activeBatters =
        innings.batterScores.where((b) => b.hasBatted).toList();
    final activeBowlers =
        innings.bowlerFigures.where((b) => b.legalBalls > 0 || b.runsConceded > 0).toList();

    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      innings.battingTeam.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Overs: ${innings.oversText} • Ext: ${innings.extras} • RR: ${innings.runRate.toStringAsFixed(2)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${innings.runs}/${innings.wickets}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.emeraldBright,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'BATTING',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppTheme.gold,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        _headerRow('Batter', 'R', 'B', '4s', '6s', 'SR'),
        const Divider(color: AppTheme.borderSubtle, height: 12),
        for (final b in activeBatters)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.isOut ? b.player.name : '${b.player.name}*',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: b.isOut
                              ? AppTheme.textPrimary
                              : AppTheme.emeraldBright,
                        ),
                      ),
                      Text(
                        b.dismissalText,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                _statCell('${b.runs}', bold: true),
                _statCell('${b.balls}'),
                _statCell('${b.fours}'),
                _statCell('${b.sixes}'),
                _statCell(b.strikeRate.toStringAsFixed(0)),
              ],
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          'BOWLING',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppTheme.gold,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        _headerRow('Bowler', 'O', 'R', 'W', 'Dot', 'Econ'),
        const Divider(color: AppTheme.borderSubtle, height: 12),
        if (activeBowlers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No overs bowled yet.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          for (final bw in activeBowlers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      bw.player.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  _statCell(bw.oversText),
                  _statCell('${bw.runsConceded}'),
                  _statCell('${bw.wickets}', bold: bw.wickets > 0),
                  _statCell('${bw.dots}'),
                  _statCell(bw.economy.toStringAsFixed(1)),
                ],
              ),
            ),
        const SizedBox(height: 18),
        const Text(
          'WAGON WHEEL',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppTheme.gold,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: SizedBox(
            width: 190,
            height: 190,
            child: CustomPaint(
              painter: _WagonWheelPainter(events: innings.events),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _LegendDot(color: Color(0xFFF59E0B), label: 'Sixes'),
            SizedBox(width: 14),
            _LegendDot(color: Color(0xFF34D399), label: 'Fours'),
            SizedBox(width: 14),
            _LegendDot(color: Color(0xFF38BDF8), label: '1s-3s'),
          ],
        ),
      ],
    );
  }

  Widget _headerRow(
    String c1,
    String c2,
    String c3,
    String c4,
    String c5,
    String c6,
  ) {
    const style = TextStyle(
      fontSize: 11,
      color: AppTheme.textSecondary,
      fontWeight: FontWeight.w700,
    );
    return Row(
      children: [
        Expanded(flex: 4, child: Text(c1, style: style)),
        Expanded(child: Text(c2, textAlign: TextAlign.right, style: style)),
        Expanded(child: Text(c3, textAlign: TextAlign.right, style: style)),
        Expanded(child: Text(c4, textAlign: TextAlign.right, style: style)),
        Expanded(child: Text(c5, textAlign: TextAlign.right, style: style)),
        Expanded(child: Text(c6, textAlign: TextAlign.right, style: style)),
      ],
    );
  }

  Widget _statCell(String value, {bool bold = false}) {
    return Expanded(
      child: Text(
        value,
        textAlign: TextAlign.right,
        style: TextStyle(
          fontSize: 12,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

class _WagonWheelPainter extends CustomPainter {
  _WagonWheelPainter({required this.events});

  final List<BallEvent> events;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) * 0.46;

    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF14532D));
    canvas.drawCircle(
      center,
      radius * 0.58,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Mini pitch
    canvas.drawRect(
      Rect.fromCenter(center: center, width: 10, height: 30),
      Paint()..color = const Color(0xFFD6B483),
    );

    for (final e in events) {
      if (e.shotAngleDeg == null || e.runsOffBat == 0) continue;
      final rad = (-90 + e.shotAngleDeg!) * pi / 180;
      final len = radius * e.shotDistanceNorm.clamp(0.25, 1.05);
      final end = Offset(center.dx + cos(rad) * len, center.dy + sin(rad) * len);
      final color = e.isBoundarySix
          ? const Color(0xFFF59E0B)
          : (e.isBoundaryFour
              ? const Color(0xFF34D399)
              : const Color(0xFF38BDF8));
      canvas.drawLine(
        center,
        end,
        Paint()
          ..color = color
          ..strokeWidth = e.isBoundarySix ? 2.6 : 1.8
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(end, 2.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _WagonWheelPainter oldDelegate) =>
      oldDelegate.events.length != events.length;
}
