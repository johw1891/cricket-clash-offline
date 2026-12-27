import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';
import '../view_models/match_view_model.dart';
import 'broadcast_3d_painter.dart';
import 'scorecard_sheet.dart';
import 'stadium_painter.dart';
import 'third_umpire_overlay.dart';

/// Main interactive match screen supporting Batting, Bowling, Running Between Wickets & 3rd Umpire DRS.
class MatchScreen extends StatefulWidget {
  const MatchScreen({
    super.key,
    required this.playerTeam,
    required this.opponentTeam,
    required this.format,
    required this.mode,
    required this.difficulty,
    required this.pitch,
    required this.playerBatsFirst,
    required this.careerRepository,
    this.adService,
  });

  final CricketTeam playerTeam;
  final CricketTeam opponentTeam;
  final MatchFormat format;
  final GameMode mode;
  final Difficulty difficulty;
  final PitchType pitch;
  final bool playerBatsFirst;
  final CareerRepository careerRepository;
  final AdService? adService;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen>
    with SingleTickerProviderStateMixin {
  late MatchViewModel _vm;
  late Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _use3dCamera = true;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _createMatchVm();
  }

  void _createMatchVm() {
    _vm = MatchViewModel(
      playerTeam: widget.playerTeam,
      opponentTeam: widget.opponentTeam,
      format: widget.format,
      mode: widget.mode,
      difficulty: widget.difficulty,
      pitch: widget.pitch,
      playerBatsFirst: widget.playerBatsFirst,
      careerRepository: widget.careerRepository,
      adService: widget.adService,
    );
    _vm.addListener(_syncTickerState);
    _syncTickerState();
  }

  bool get _needsAnimationTicker =>
      !_vm.isPaused &&
      (_vm.phase == MatchPhase.bowlingMeter ||
          _vm.phase == MatchPhase.delivering ||
          _vm.phase == MatchPhase.ballInPlay ||
          _vm.phase == MatchPhase.running ||
          _vm.phase == MatchPhase.drsPrompt ||
          _vm.phase == MatchPhase.thirdUmpire ||
          _vm.phase == MatchPhase.ballResult);

  void _syncTickerState() {
    if (_needsAnimationTicker) {
      if (!_ticker.isActive) {
        _lastElapsed = Duration.zero;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) {
        _ticker.stop();
      }
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    if (dt > 0) {
      _vm.tick(dt);
    }
  }

  void _rematch() {
    _vm.removeListener(_syncTickerState);
    _vm.dispose();
    setState(() {
      _createMatchVm();
    });
  }

  void _openScorecard() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.82,
        child: ScorecardSheet(
          currentInnings: _vm.currentInnings,
          firstInnings: _vm.firstInningsSummary,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _vm.removeListener(_syncTickerState);
    _ticker.dispose();
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MobileResponsiveShell(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: _vm,
            builder: (context, _) {
              final innings = _vm.currentInnings;
              return Stack(
                children: [
                  Column(
                    children: [
                      _BroadcastScoreboardBar(
                        vm: _vm,
                        onOpenScorecard: _openScorecard,
                        onTogglePause: _vm.togglePause,
                      ),
                      // Over pills + camera toggle + DRS + commentary strip
                      _OverAndCommentaryStrip(
                        vm: _vm,
                        use3dCamera: _use3dCamera,
                        onToggleCamera: () =>
                            setState(() => _use3dCamera = !_use3dCamera),
                      ),
                      // Interactive 3D Broadcast / Top-Down Stadium Canvas
                      Expanded(
                        child: _StadiumInteractiveCanvas(
                          vm: _vm,
                          use3dCamera: _use3dCamera,
                        ),
                      ),
                      // Live Timing / Bowling Precision Meter
                      _TimingPrecisionMeter(vm: _vm),
                      // Player Controls Deck (Running / Batting / Bowling)
                      if (_vm.phase == MatchPhase.running)
                        _RunningControlDeck(vm: _vm)
                      else if (innings.isPlayerBatting)
                        _BattingControlDeck(vm: _vm)
                      else
                        _BowlingControlDeck(vm: _vm),
                    ],
                  ),
                  // DRS Prompt Overlay
                  if (_vm.phase == MatchPhase.drsPrompt)
                    DrsPromptOverlay(vm: _vm),
                  // 3rd Umpire TV Replay Overlay
                  if (_vm.phase == MatchPhase.thirdUmpire)
                    ThirdUmpireReplayOverlay(vm: _vm),
                  // Celebration Banner Overlay (6!, 4!, WICKET!, etc.)
                  if (_vm.phase == MatchPhase.ballResult)
                    _BallResultBanner(vm: _vm),
                  // Innings Break Modal
                  if (_vm.phase == MatchPhase.inningsBreak)
                    _InningsBreakOverlay(vm: _vm),
                  // Super Over Intro Modal
                  if (_vm.phase == MatchPhase.superOverIntro)
                    _SuperOverOverlay(vm: _vm),
                  // Match Over Summary Modal
                  if (_vm.phase == MatchPhase.matchOver)
                    _MatchOverOverlay(
                      vm: _vm,
                      onRematch: _rematch,
                      onScorecard: _openScorecard,
                      onHome: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    ),
                  // Pause Modal
                  if (_vm.isPaused)
                    _PauseOverlay(
                      onResume: _vm.togglePause,
                      onScorecard: () {
                        _vm.togglePause();
                        _openScorecard();
                      },
                      onQuit: () =>
                          Navigator.of(context).popUntil((r) => r.isFirst),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BroadcastScoreboardBar extends StatelessWidget {
  const _BroadcastScoreboardBar({
    required this.vm,
    required this.onOpenScorecard,
    required this.onTogglePause,
  });

  final MatchViewModel vm;
  final VoidCallback onOpenScorecard;
  final VoidCallback onTogglePause;

  @override
  Widget build(BuildContext context) {
    final inn = vm.currentInnings;
    final teamColor = Color(inn.battingTeam.primaryColorHex);

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Team Badge + Score
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: teamColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  inn.battingTeam.shortName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${inn.runs}/${inn.wickets}',
                key: const Key('score_display'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.textPrimary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                inn.endlessPractice
                    ? '(${inn.oversText} ov)'
                    : '(${inn.oversText}/${inn.maxOvers})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              if (inn.isFreeHitNext)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.gold,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'FREE HIT',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                    ),
                  ),
                ),
              if (vm.mode == GameMode.netPractice)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.emerald.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppTheme.emerald),
                  ),
                  child: Text(
                    'STREAK ${vm.practiceStreak}',
                    style: const TextStyle(
                      color: AppTheme.emeraldBright,
                      fontWeight: FontWeight.w800,
                      fontSize: 10,
                    ),
                  ),
                ),
              InkWell(
                key: const Key('scorecard_btn'),
                onTap: onOpenScorecard,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.all(5),
                  child: Icon(
                    Icons.scoreboard_outlined,
                    size: 20,
                    color: AppTheme.gold,
                  ),
                ),
              ),
              InkWell(
                key: const Key('pause_btn'),
                onTap: onTogglePause,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.all(5),
                  child: Icon(
                    Icons.pause_circle_outline,
                    size: 21,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${inn.striker.player.name}* ${inn.striker.runs}(${inn.striker.balls})',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.emeraldBright,
                  ),
                ),
              ),
              if (inn.target != null)
                Text(
                  'Need ${inn.runsNeeded} off ${inn.ballsRemaining}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.goldLight,
                  ),
                )
              else
                Text(
                  'CRR ${inn.runRate.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${inn.currentBowler.player.name} ${inn.currentBowler.wickets}-${inn.currentBowler.runsConceded}',
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverAndCommentaryStrip extends StatelessWidget {
  const _OverAndCommentaryStrip({
    required this.vm,
    required this.use3dCamera,
    required this.onToggleCamera,
  });

  final MatchViewModel vm;
  final bool use3dCamera;
  final VoidCallback onToggleCamera;

  @override
  Widget build(BuildContext context) {
    final labels = vm.currentInnings.currentOverLabels;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                vm.isPlayerBatting ? 'BATTING' : 'BOWLING',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  color: vm.isPlayerBatting
                      ? AppTheme.emeraldBright
                      : AppTheme.sky,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (labels.isEmpty)
                        const Text(
                          'New Over',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        )
                      else
                        for (final lbl in labels) _OverBallPill(label: lbl),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                key: const Key('camera_toggle_btn'),
                onTap: onToggleCamera,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: use3dCamera
                        ? AppTheme.emerald.withValues(alpha: 0.22)
                        : AppTheme.bgElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: use3dCamera
                          ? AppTheme.emeraldBright
                          : AppTheme.borderSubtle,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.videocam_outlined,
                        size: 11,
                        color: use3dCamera
                            ? AppTheme.emeraldBright
                            : AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        use3dCamera ? '3D' : 'TOP',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: use3dCamera
                              ? AppTheme.emeraldBright
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (vm.mode != GameMode.netPractice) ...[
                const SizedBox(width: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.bgElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: vm.playerReviewsLeft > 0
                          ? AppTheme.gold.withValues(alpha: 0.7)
                          : AppTheme.borderSubtle,
                    ),
                  ),
                  child: Text(
                    'DRS: ${vm.playerReviewsLeft}',
                    style: TextStyle(
                      color: vm.playerReviewsLeft > 0
                          ? AppTheme.goldLight
                          : AppTheme.textSecondary,
                      fontWeight: FontWeight.w800,
                      fontSize: 9.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Text(
            vm.commentary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverBallPill extends StatelessWidget {
  const _OverBallPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    Color bg = AppTheme.bgElevated;
    Color fg = AppTheme.textPrimary;
    if (label == 'W') {
      bg = AppTheme.crimson;
      fg = Colors.white;
    } else if (label == '6' || label.endsWith('+6')) {
      bg = AppTheme.gold;
      fg = Colors.black;
    } else if (label == '4' || label.endsWith('+4')) {
      bg = AppTheme.emerald;
      fg = Colors.black;
    } else if (label.startsWith('WD') || label.startsWith('NB')) {
      bg = AppTheme.sky.withValues(alpha: 0.25);
      fg = AppTheme.sky;
    }

    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class _StadiumInteractiveCanvas extends StatelessWidget {
  const _StadiumInteractiveCanvas({
    required this.vm,
    required this.use3dCamera,
  });
  final MatchViewModel vm;
  final bool use3dCamera;

  void _handleCanvasTapOrDrag(Offset localPos, Size size) {
    if (vm.isPlayerBatting) {
      // Tap anywhere on the field during delivery to swing!
      if (vm.phase == MatchPhase.delivering) {
        vm.triggerBattingSwing();
      }
      return;
    }

    // When bowling, allow tapping/dragging directly on the pitch to aim bounce spot!
    if (vm.phase != MatchPhase.ready) return;
    if (use3dCamera) {
      final horizonY = size.height * 0.34;
      final nearY = size.height * 0.90;
      final normLen =
          ((localPos.dy - horizonY) / (nearY - horizonY)).clamp(0.18, 0.92);
      final p = pow(normLen, 0.65).toDouble();
      final halfPitchW = size.width * (0.06 + 0.20 * p);
      final normLine =
          ((localPos.dx - size.width * 0.5) / halfPitchW).clamp(-0.9, 0.9);
      vm.setPitchTarget(line: normLine, length: normLen);
      return;
    }

    final centerX = size.width / 2;
    final centerY = size.height * 0.52;
    final halfPitchW = size.width * 0.14;
    final pitchTop = centerY - size.height * 0.16;
    final pitchBottom = centerY + size.height * 0.16;

    final normLine = ((localPos.dx - centerX) / halfPitchW).clamp(-0.9, 0.9);
    final normLen =
        ((localPos.dy - pitchTop) / (pitchBottom - pitchTop)).clamp(0.18, 0.92);
    vm.setPitchTarget(line: normLine, length: normLen);
  }

  @override
  Widget build(BuildContext context) {
    final inn = vm.currentInnings;
    // Subtle broadcast camera shake on big impact (SIX / FOUR / WICKET)
    double shakeX = 0.0;
    double shakeY = 0.0;
    if (vm.phase == MatchPhase.ballInPlay && vm.phaseProgress < 0.22) {
      final power = vm.lastEvent?.isBoundarySix == true
          ? 6.0
          : (vm.lastEvent?.isBoundaryFour == true || vm.lastEvent?.isWicket == true
              ? 4.0
              : 0.0);
      if (power > 0) {
        final decay = 1.0 - (vm.phaseProgress / 0.22);
        shakeX = sin(vm.phaseProgress * 110) * power * decay;
        shakeY = cos(vm.phaseProgress * 95) * power * 0.6 * decay;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final CustomPainter painter = use3dCamera
            ? Broadcast3dPainter(
                phase: vm.phase,
                phaseProgress: vm.phaseProgress,
                isPlayerBatting: vm.isPlayerBatting,
                battingTeamColor: Color(inn.battingTeam.primaryColorHex),
                bowlingTeamColor: Color(inn.bowlingTeam.primaryColorHex),
                battingAccentColor: Color(inn.battingTeam.accentColorHex),
                bowlingAccentColor: Color(inn.bowlingTeam.accentColorHex),
                selectedDirection: vm.selectedDirection,
                selectedShotType: vm.selectedShotType,
                targetLine: vm.targetLine,
                targetLength: vm.targetLength,
                activeDelivery: vm.activeDelivery,
                lastEvent: vm.lastEvent,
                hasSwung: vm.hasSwung,
                runnerProgress: vm.runnerProgress,
                isActivelyRunning: vm.isActivelyRunning,
                throwProgress: vm.throwProgress,
                strikerAtBottomEnd: vm.strikerAtBottomEnd,
              )
            : StadiumPainter(
                phase: vm.phase,
                phaseProgress: vm.phaseProgress,
                isPlayerBatting: vm.isPlayerBatting,
                battingTeamColor: Color(inn.battingTeam.primaryColorHex),
                bowlingTeamColor: Color(inn.bowlingTeam.primaryColorHex),
                selectedDirection: vm.selectedDirection,
                selectedShotType: vm.selectedShotType,
                targetLine: vm.targetLine,
                targetLength: vm.targetLength,
                activeDelivery: vm.activeDelivery,
                lastEvent: vm.lastEvent,
                hasSwung: vm.hasSwung,
                runnerProgress: vm.runnerProgress,
                isActivelyRunning: vm.isActivelyRunning,
                throwProgress: vm.throwProgress,
                strikerAtBottomEnd: vm.strikerAtBottomEnd,
              );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _handleCanvasTapOrDrag(d.localPosition, size),
          onPanUpdate: (d) {
            if (!vm.isPlayerBatting && vm.phase == MatchPhase.ready) {
              _handleCanvasTapOrDrag(d.localPosition, size);
            }
          },
          child: ClipRect(
            child: Transform.translate(
              offset: Offset(shakeX, shakeY),
              child: CustomPaint(
                size: size,
                painter: painter,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TimingPrecisionMeter extends StatelessWidget {
  const _TimingPrecisionMeter({required this.vm});
  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final isBattingDelivering =
        vm.isPlayerBatting && vm.phase == MatchPhase.delivering;
    final isBowlingActive =
        !vm.isPlayerBatting && vm.phase == MatchPhase.bowlingMeter;

    final double markerPos = isBattingDelivering
        ? vm.phaseProgress.clamp(0.0, 1.0)
        : (isBowlingActive ? vm.bowlingMeterValue.clamp(0.0, 1.0) : 0.5);

    final double sweetCenter =
        vm.isPlayerBatting ? MatchViewModel.sweetSpotProgress : 0.5;

    final String hint = vm.isPlayerBatting
        ? (isBattingDelivering
            ? 'TAP SWING WHEN MARKER HITS GREEN!'
            : 'TIMING METER • PICK DIRECTION & SHOT')
        : (isBowlingActive
            ? 'TAP RELEASE IN GREEN • AVOID RED NO-BALL!'
            : 'PRECISION METER • AIM ON PITCH & BOWL');

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              if (vm.activeDelivery != null && vm.phase == MatchPhase.delivering) ...[
                const SizedBox(width: 8),
                Text(
                  '${vm.activeDelivery!.type.shortLabel} • ${vm.activeDelivery!.speedKmh} km/h',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.goldLight,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final sweetLeft = ((sweetCenter - 0.09) * w).clamp(0.0, w);
              final sweetWidth = (0.18 * w).clamp(10.0, w);
              final goodLeft = ((sweetCenter - 0.19) * w).clamp(0.0, w);
              final goodWidth = (0.38 * w).clamp(20.0, w - goodLeft);

              return SizedBox(
                height: 16,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    // Base bar
                    Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppTheme.bgDeep,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    // Good timing yellow zone
                    Positioned(
                      left: goodLeft,
                      width: goodWidth,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppTheme.gold.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    // Perfect green sweet spot
                    Positioned(
                      left: sweetLeft,
                      width: sweetWidth,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppTheme.emerald,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    // No-ball danger zone when bowling
                    if (!vm.isPlayerBatting)
                      Positioned(
                        right: 0,
                        width: w * 0.08,
                        child: Container(
                          height: 10,
                          decoration: const BoxDecoration(
                            color: AppTheme.crimson,
                            borderRadius: BorderRadius.horizontal(
                              right: Radius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    // Moving needle
                    if (isBattingDelivering || isBowlingActive)
                      Positioned(
                        left: (markerPos * (w - 8)).clamp(0.0, w - 8),
                        child: Container(
                          width: 8,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: const [
                              BoxShadow(color: Colors.black54, blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RunningControlDeck extends StatelessWidget {
  const _RunningControlDeck({required this.vm});
  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final throwLeft = vm.throwTimeFractionRemaining;
    final canRun = vm.canCallNextRun;
    final canStay = !vm.isActivelyRunning;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        color: AppTheme.bgSurface,
        border: Border(top: BorderSide(color: AppTheme.gold, width: 1.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.directions_run, color: AppTheme.gold, size: 17),
              const SizedBox(width: 6),
              Text(
                'RUNS TAKEN: ${vm.completedRuns}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.goldLight,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(),
              Text(
                throwLeft < 0.35 ? 'THROW INCOMING!' : 'FIELDER CHASING',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: throwLeft < 0.35 ? AppTheme.crimson : AppTheme.sky,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: throwLeft,
              minHeight: 7,
              backgroundColor: AppTheme.bgDeep,
              valueColor: AlwaysStoppedAnimation<Color>(
                throwLeft < 0.35 ? AppTheme.crimson : AppTheme.emeraldBright,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const Key('stay_safe_btn'),
                    onPressed: canStay ? vm.stopRunning : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.textPrimary,
                      side: const BorderSide(color: AppTheme.sky, width: 1.5),
                    ),
                    icon: const Icon(Icons.shield_outlined, size: 18),
                    label: Text(
                      vm.completedRuns == 0 ? 'NO RUN' : 'STAY (${vm.completedRuns})',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 6,
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    key: const Key('run_btn'),
                    onPressed: canRun ? vm.triggerRun : null,
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          vm.isActivelyRunning ? AppTheme.emerald : AppTheme.gold,
                      foregroundColor: Colors.black,
                    ),
                    icon: const Icon(Icons.directions_run, size: 22),
                    label: Text(
                      vm.isActivelyRunning
                          ? 'SPRINTING...'
                          : 'RUN! (#${vm.completedRuns + 1})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BattingControlDeck extends StatelessWidget {
  const _BattingControlDeck({required this.vm});
  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final canAct =
        vm.phase == MatchPhase.ready || vm.phase == MatchPhase.delivering;
    final isDelivering = vm.phase == MatchPhase.delivering;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: const BoxDecoration(
        color: AppTheme.bgSurface,
        border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 6 Shot Direction Chips (compact single-row / wrap)
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ShotDirection.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, idx) {
                final dir = ShotDirection.values[idx];
                final selected = vm.selectedDirection == dir;
                return ChoiceChip(
                  label: Text(
                    dir.shortLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.black : AppTheme.textPrimary,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppTheme.emeraldBright,
                  backgroundColor: AppTheme.bgCard,
                  side: BorderSide(
                    color: selected
                        ? AppTheme.emeraldBright
                        : AppTheme.borderSubtle,
                  ),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => vm.selectDirection(dir),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Shot Type Toggle (DEFEND / GROUND / LOFT)
              Expanded(
                flex: 6,
                child: Row(
                  children: [
                    for (final type in ShotType.values)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: _ShotTypeButton(
                            type: type,
                            selected: vm.selectedShotType == type,
                            onTap: () => vm.selectShotType(type),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              // Primary FACE BALL / SWING button
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const Key('primary_action_btn'),
                    onPressed: canAct ? vm.onPrimaryAction : null,
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          isDelivering ? AppTheme.gold : AppTheme.emerald,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      isDelivering
                          ? 'SWING!'
                          : (vm.phase == MatchPhase.ready
                              ? 'FACE BALL'
                              : 'WAIT...'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShotTypeButton extends StatelessWidget {
  const _ShotTypeButton({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final ShotType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = switch (type) {
      ShotType.defend => AppTheme.sky,
      ShotType.grounded => AppTheme.emerald,
      ShotType.lofted => AppTheme.gold,
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.22)
              : AppTheme.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? activeColor : AppTheme.borderSubtle,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Text(
          type.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: selected ? activeColor : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _BowlingControlDeck extends StatelessWidget {
  const _BowlingControlDeck({required this.vm});
  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final bowler = vm.currentInnings.currentBowler.player;
    final availableDeliveries = bowler.isSpinner
        ? const [
            DeliveryType.offSpin,
            DeliveryType.legSpin,
            DeliveryType.slowerBall,
            DeliveryType.yorker,
          ]
        : const [
            DeliveryType.fastStraight,
            DeliveryType.yorker,
            DeliveryType.bouncer,
            DeliveryType.outswinger,
            DeliveryType.inswinger,
            DeliveryType.slowerBall,
          ];

    final isMeterActive = vm.phase == MatchPhase.bowlingMeter;
    final canAct = vm.phase == MatchPhase.ready || isMeterActive;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: const BoxDecoration(
        color: AppTheme.bgSurface,
        border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Delivery Type Selector
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: availableDeliveries.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, idx) {
                final dt = availableDeliveries[idx];
                final selected = vm.selectedDeliveryType == dt;
                return ChoiceChip(
                  label: Text(
                    dt.shortLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.black : AppTheme.textPrimary,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppTheme.sky,
                  backgroundColor: AppTheme.bgCard,
                  side: BorderSide(
                    color: selected ? AppTheme.sky : AppTheme.borderSubtle,
                  ),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: vm.phase == MatchPhase.ready
                      ? (_) => vm.selectDeliveryType(dt)
                      : null,
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Quick Line presets + Sim Over
              Expanded(
                flex: 5,
                child: Row(
                  children: [
                    for (final preset in PitchLine.values)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: OutlinedButton(
                            onPressed: vm.phase == MatchPhase.ready
                                ? () => vm.selectLinePreset(preset)
                                : null,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(
                                color: (vm.targetLine - preset.value).abs() < 0.2
                                    ? AppTheme.sky
                                    : AppTheme.borderSubtle,
                              ),
                            ),
                            child: Text(
                              preset.label,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              // Quick Sim Over button
              IconButton.outlined(
                tooltip: 'Simulate current over',
                onPressed:
                    vm.phase == MatchPhase.ready ? vm.quickSimCurrentOver : null,
                icon: const Icon(Icons.fast_forward, size: 20),
              ),
              const SizedBox(width: 6),
              // Primary BOWL / RELEASE button
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const Key('primary_action_btn'),
                    onPressed: canAct ? vm.onPrimaryAction : null,
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          isMeterActive ? AppTheme.gold : AppTheme.sky,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      isMeterActive
                          ? 'RELEASE!'
                          : (vm.phase == MatchPhase.ready
                              ? 'BOWL'
                              : 'WAIT...'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BallResultBanner extends StatelessWidget {
  const _BallResultBanner({required this.vm});
  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final event = vm.lastEvent;
    final Color accent;
    if (event?.isWicket == true) {
      accent = AppTheme.crimson;
    } else if (event?.isBoundarySix == true) {
      accent = AppTheme.gold;
    } else if (event?.isBoundaryFour == true) {
      accent = AppTheme.emeraldBright;
    } else {
      accent = AppTheme.sky;
    }

    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
            decoration: BoxDecoration(
              color: AppTheme.bgDeep.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.35),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  vm.bannerTitle,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: accent,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  vm.bannerSubtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InningsBreakOverlay extends StatelessWidget {
  const _InningsBreakOverlay({required this.vm});
  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    final first = vm.firstInningsSummary!;
    final target = first.runs + 1;
    final chasingTeam = first.bowlingTeam;
    final oversLimit = vm.isSuperOver ? 1 : vm.format.overs;

    return _BackdropModal(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sports_cricket, color: AppTheme.gold, size: 42),
          const SizedBox(height: 8),
          const Text(
            'INNINGS BREAK',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppTheme.gold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${first.battingTeam.shortName}: ${first.runs}/${first.wickets}',
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            '${chasingTeam.name} need $target runs in $oversLimit ${oversLimit == 1 ? 'over' : 'overs'} to win!',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('start_second_innings_btn'),
              onPressed: vm.startSecondInnings,
              child: Text(
                first.isPlayerBatting
                    ? 'START BOWLING (DEFEND $target)'
                    : 'START CHASING $target',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuperOverOverlay extends StatelessWidget {
  const _SuperOverOverlay({required this.vm});
  final MatchViewModel vm;

  @override
  Widget build(BuildContext context) {
    return _BackdropModal(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt, color: AppTheme.gold, size: 46),
          const SizedBox(height: 8),
          const Text(
            'SCORES LEVEL!',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: AppTheme.gold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'We are heading to a thrilling 1-Over SUPER OVER! 6 balls, 2 wickets to decide the winner.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: vm.startSuperOver,
              child: const Text('PLAY SUPER OVER'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchOverOverlay extends StatelessWidget {
  const _MatchOverOverlay({
    required this.vm,
    required this.onRematch,
    required this.onScorecard,
    required this.onHome,
  });

  final MatchViewModel vm;
  final VoidCallback onRematch;
  final VoidCallback onScorecard;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final first = vm.firstInningsSummary!;
    final second = vm.secondInningsSummary!;

    return _BackdropModal(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            vm.didPlayerWin
                ? Icons.emoji_events
                : (vm.isMatchTied ? Icons.handshake : Icons.sports_cricket),
            color: vm.didPlayerWin ? AppTheme.gold : AppTheme.sky,
            size: 50,
          ),
          const SizedBox(height: 8),
          Text(
            vm.matchResultHeadline,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: vm.didPlayerWin
                  ? AppTheme.emeraldBright
                  : AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            vm.matchResultDetail,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.goldLight,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.bgDeep,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _summaryRow(
                  first.battingTeam.name,
                  '${first.runs}/${first.wickets} (${first.oversText})',
                ),
                const Divider(color: AppTheme.borderSubtle, height: 14),
                _summaryRow(
                  second.battingTeam.name,
                  '${second.runs}/${second.wickets} (${second.oversText})',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onScorecard,
                  child: const Text('SCORECARD'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onRematch,
                  child: const Text('REMATCH'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onHome,
            child: const Text('Back to Main Menu'),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String team, String score) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            team,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        Text(
          score,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.onResume,
    required this.onScorecard,
    required this.onQuit,
  });

  final VoidCallback onResume;
  final VoidCallback onScorecard;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    return _BackdropModal(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'MATCH PAUSED',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onResume,
              child: const Text('RESUME MATCH'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onScorecard,
              child: const Text('VIEW SCORECARD'),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onQuit,
            style: TextButton.styleFrom(foregroundColor: AppTheme.crimson),
            child: const Text('Quit to Main Menu'),
          ),
        ],
      ),
    );
  }
}

class _BackdropModal extends StatelessWidget {
  const _BackdropModal({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.borderSubtle, width: 1.5),
          ),
          child: child,
        ),
      ),
    );
  }
}
