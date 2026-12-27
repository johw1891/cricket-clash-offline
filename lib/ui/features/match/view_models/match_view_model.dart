import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/domain/engine/cricket_engine.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';

/// Phases of live cricket gameplay.
enum MatchPhase {
  ready, // Waiting for player to trigger next delivery (or aim bowling)
  bowlingMeter, // Player is bowling: power/precision meter oscillates
  delivering, // Ball traveling down pitch toward batter (batting timing window!)
  ballInPlay, // Ball hit across the outfield / fielders chasing
  running, // Interactive running between the wickets (RUN! / STAY)
  drsPrompt, // Prompt to ask the 3rd Umpire (DRS) on a wicket or close LBW appeal
  thirdUmpire, // Animated 3rd Umpire big-screen TV replay & verdict
  ballResult, // Brief celebration banner before next ball
  inningsBreak, // Between 1st and 2nd innings
  superOverIntro, // Tied match -> Super Over!
  matchOver, // Final result screen
}

/// ViewModel orchestrating a complete offline cricket match, running between wickets & 3rd Umpire DRS.
class MatchViewModel extends ChangeNotifier {
  MatchViewModel({
    required this.playerTeam,
    required this.opponentTeam,
    required this.format,
    required this.mode,
    required this.difficulty,
    required this.pitch,
    required bool playerBatsFirst,
    required CareerRepository careerRepository,
    AdService? adService,
    CricketEngine? engine,
  })  : _careerRepository = careerRepository, // ignore: prefer_initializing_formals
        _adService = adService, // ignore: prefer_initializing_formals
        _engine = engine ?? CricketEngine() {
    _initMatch(playerBatsFirst: playerBatsFirst);
  }

  final CricketTeam playerTeam;
  final CricketTeam opponentTeam;
  final MatchFormat format;
  final GameMode mode;
  final Difficulty difficulty;
  final PitchType pitch;
  final CareerRepository _careerRepository;
  final AdService? _adService;
  final CricketEngine _engine;

  late InningsState _currentInnings;
  InningsState get currentInnings => _currentInnings;

  InningsState? _firstInningsSummary;
  InningsState? get firstInningsSummary => _firstInningsSummary;

  InningsState? _secondInningsSummary;
  InningsState? get secondInningsSummary => _secondInningsSummary;

  int _inningsNumber = 1;
  int get inningsNumber => _inningsNumber;

  bool _isSuperOver = false;
  bool get isSuperOver => _isSuperOver;

  MatchPhase _phase = MatchPhase.ready;
  MatchPhase get phase => _phase;

  bool _isPaused = false;
  bool get isPaused => _isPaused;

  // Player batting controls
  ShotDirection _selectedDirection = ShotDirection.straight;
  ShotDirection get selectedDirection => _selectedDirection;

  ShotType _selectedShotType = ShotType.grounded;
  ShotType get selectedShotType => _selectedShotType;

  // Player bowling controls
  DeliveryType _selectedDeliveryType = DeliveryType.fastStraight;
  DeliveryType get selectedDeliveryType => _selectedDeliveryType;

  double _targetLine = 0.0; // -0.9 .. 0.9
  double get targetLine => _targetLine;

  double _targetLength = 0.58; // 0.2 .. 0.9
  double get targetLength => _targetLength;

  // Animation & timing telemetry (normalized 0.0 .. 1.0)
  DeliveryPlan? _activeDelivery;
  DeliveryPlan? get activeDelivery => _activeDelivery;

  BallEvent? _lastEvent;
  BallEvent? get lastEvent => _lastEvent;

  BallEvent? _pendingEvent;
  BallEvent? get pendingEvent => _pendingEvent;

  /// Progress of current phase animation (0.0 -> 1.0).
  double _phaseProgress = 0.0;
  double get phaseProgress => _phaseProgress;

  /// Oscillating bowling precision meter value (0.0 .. 1.0, 0.5 = sweet spot).
  double _bowlingMeterValue = 0.5;
  double get bowlingMeterValue => _bowlingMeterValue;
  double _bowlingMeterDir = 1.0;

  /// During batting delivery, tracks whether the player has already swung.
  bool _hasSwung = false;
  bool get hasSwung => _hasSwung;

  /// Stored player swing offset for visual feedback (-1..1).
  double? _recordedTimingOffset;
  double? get recordedTimingOffset => _recordedTimingOffset;

  /// Sweet spot occurs at 0.78 of the delivery travel animation.
  static const double sweetSpotProgress = 0.78;

  // === Interactive Running Between the Wickets State ===
  int _completedRuns = 0;
  int get completedRuns => _completedRuns;

  /// 0.0 (at crease) -> 1.0 (reached opposite crease).
  double _runnerProgress = 0.0;
  double get runnerProgress => _runnerProgress;

  bool _isActivelyRunning = false;
  bool get isActivelyRunning => _isActivelyRunning;

  /// 0.0 (ball just reached fielder) -> 1.0 (throw hits the stumps).
  double _throwProgress = 0.0;
  double get throwProgress => _throwProgress;

  /// Window duration in seconds for fielder to gather and throw back.
  double _runningThrowDuration = 2.6;
  double get runningThrowDuration => _runningThrowDuration;

  /// Tracks which side of the pitch the striker is currently on (flips on each run).
  bool _strikerAtBottomEnd = true;
  bool get strikerAtBottomEnd => _strikerAtBottomEnd;

  /// Negative = caught short of crease (RUN OUT), positive = safely inside.
  double? _lastRunOutMarginNorm;
  double? get lastRunOutMarginNorm => _lastRunOutMarginNorm;

  /// Controls whether player can still call for another run.
  bool get canCallNextRun =>
      _phase == MatchPhase.running &&
      !_isActivelyRunning &&
      _completedRuns < 4 &&
      _throwProgress < 0.92;

  /// Distance remaining for the fielder throw (1.0 -> 0.0).
  double get throwTimeFractionRemaining =>
      (1.0 - _throwProgress).clamp(0.0, 1.0);

  // === 3rd Umpire / DRS Review System State ===
  int _battingReviewsLeft = 2;
  int _bowlingReviewsLeft = 2;

  int get playerReviewsLeft =>
      isPlayerBatting ? _battingReviewsLeft : _bowlingReviewsLeft;

  double _drsPromptTimeLeft = 6.0;
  double get drsPromptTimeLeft => _drsPromptTimeLeft;
  static const double drsPromptMaxSeconds = 6.0;

  bool _drsPromptIsBowlingAppeal = false;
  bool get drsPromptIsBowlingAppeal => _drsPromptIsBowlingAppeal;

  DrsReviewResult? _activeDrsResult;
  DrsReviewResult? get activeDrsResult => _activeDrsResult;

  /// 0..3 progressive reveal step inside the 3rd Umpire TV Replay modal.
  int _drsRevealStep = 0;
  int get drsRevealStep => _drsRevealStep;

  double _drsElapsed = 0.0;
  double get drsElapsed => _drsElapsed;

  /// Current practice streak (consecutive scoring/non-out hits in Net Practice).
  int _practiceStreak = 0;
  int get practiceStreak => _practiceStreak;

  /// Banner text shown after a ball (e.g., "SIX!", "FOUR!", "BOWLED!").
  String _bannerTitle = '';
  String get bannerTitle => _bannerTitle;

  String _bannerSubtitle = '';
  String get bannerSubtitle => _bannerSubtitle;

  String _commentary = 'Welcome to the stadium! Tap BOWL / READY to begin.';
  String get commentary => _commentary;

  String _matchResultHeadline = '';
  String get matchResultHeadline => _matchResultHeadline;

  String _matchResultDetail = '';
  String get matchResultDetail => _matchResultDetail;

  bool _didPlayerWin = false;
  bool get didPlayerWin => _didPlayerWin;

  bool _isMatchTied = false;
  bool get isMatchTied => _isMatchTied;

  bool _statsRecorded = false;

  bool get isPlayerBatting => _currentInnings.isPlayerBatting;

  void _initMatch({required bool playerBatsFirst}) {
    _battingReviewsLeft = 2;
    _bowlingReviewsLeft = 2;
    if (mode == GameMode.netPractice) {
      _inningsNumber = 1;
      _currentInnings = _engine.createInnings(
        battingTeam: playerTeam,
        bowlingTeam: opponentTeam,
        maxOvers: 99,
        maxWickets: 10,
        isPlayerBatting: true,
        endlessPractice: true,
      );
      _commentary =
          'Net Practice ready! Choose your shot direction & time your swing.';
    } else if (mode == GameMode.chaseChallenge) {
      final target = _engine.generateChaseTarget(difficulty: difficulty);
      _inningsNumber = 2;
      _firstInningsSummary = _engine
          .createInnings(
            battingTeam: opponentTeam,
            bowlingTeam: playerTeam,
            maxOvers: 2,
            maxWickets: 5,
            isPlayerBatting: false,
          )
          .copyWith(
            runs: target - 1,
            wickets: 2,
            legalBalls: 12,
            isComplete: true,
          );
      _currentInnings = _engine.createInnings(
        battingTeam: playerTeam,
        bowlingTeam: opponentTeam,
        maxOvers: 2,
        maxWickets: 5,
        isPlayerBatting: true,
        target: target,
      );
      _commentary =
          'CHASE CHALLENGE: ${playerTeam.shortName} need $target runs off 12 balls!';
    } else {
      _inningsNumber = 1;
      _currentInnings = _engine.createInnings(
        battingTeam: playerBatsFirst ? playerTeam : opponentTeam,
        bowlingTeam: playerBatsFirst ? opponentTeam : playerTeam,
        maxOvers: format.overs,
        maxWickets: format.maxWickets,
        isPlayerBatting: playerBatsFirst,
      );
      _commentary = playerBatsFirst
          ? '${playerTeam.shortName} are batting first! Tap FACE BALL to start.'
          : '${playerTeam.shortName} are bowling first! Aim on the pitch and tap BOWL.';
    }
    _syncDefaultDeliveryForCurrentBowler();
    _phase = MatchPhase.ready;
    _phaseProgress = 0.0;
    notifyListeners();
  }

  void _syncDefaultDeliveryForCurrentBowler() {
    final bowler = _currentInnings.currentBowler.player;
    if (bowler.isSpinner) {
      _selectedDeliveryType = DeliveryType.offSpin;
    } else {
      _selectedDeliveryType = DeliveryType.fastStraight;
    }
    _targetLength = _selectedDeliveryType.defaultLength;
  }

  void selectDirection(ShotDirection direction) {
    if (_selectedDirection == direction) return;
    _selectedDirection = direction;
    notifyListeners();
  }

  void selectShotType(ShotType type) {
    if (_selectedShotType == type) return;
    _selectedShotType = type;
    notifyListeners();
  }

  void selectDeliveryType(DeliveryType type) {
    _selectedDeliveryType = type;
    _targetLength = type.defaultLength;
    notifyListeners();
  }

  void setPitchTarget({required double line, required double length}) {
    _targetLine = line.clamp(-0.92, 0.92);
    _targetLength = length.clamp(0.18, 0.92);
    notifyListeners();
  }

  void selectLinePreset(PitchLine preset) {
    _targetLine = preset.value;
    notifyListeners();
  }

  void selectLengthPreset(PitchLength preset) {
    _targetLength = preset.value;
    notifyListeners();
  }

  void togglePause() {
    if (_phase == MatchPhase.matchOver || _phase == MatchPhase.inningsBreak) {
      return;
    }
    _isPaused = !_isPaused;
    notifyListeners();
  }

  /// Primary action button when phase is `ready`, `bowlingMeter`, or `delivering`.
  void onPrimaryAction() {
    if (_isPaused) return;

    if (isPlayerBatting) {
      if (_phase == MatchPhase.ready) {
        startBattingDelivery();
      } else if (_phase == MatchPhase.delivering) {
        triggerBattingSwing();
      } else if (_phase == MatchPhase.running) {
        triggerRun();
      }
    } else {
      if (_phase == MatchPhase.ready) {
        startBowlingMeter();
      } else if (_phase == MatchPhase.bowlingMeter) {
        releasePlayerBowl();
      }
    }
  }

  /// Starts the AI bowler's run-up and ball delivery towards the player batter.
  void startBattingDelivery() {
    if (_phase != MatchPhase.ready || !isPlayerBatting) return;
    _activeDelivery = _engine.planAiDelivery(
      innings: _currentInnings,
      difficulty: difficulty,
      pitch: pitch,
    );
    _hasSwung = false;
    _recordedTimingOffset = null;
    _lastRunOutMarginNorm = null;
    _phase = MatchPhase.delivering;
    _phaseProgress = 0.0;
    _commentary =
        '${_currentInnings.currentBowler.player.name} runs in... ${_activeDelivery!.type.label} (${_activeDelivery!.speedKmh} km/h)';
    notifyListeners();
  }

  /// Evaluates the player's bat swing at the current delivery progress.
  void triggerBattingSwing() {
    if (_phase != MatchPhase.delivering || !isPlayerBatting || _hasSwung) {
      return;
    }
    _hasSwung = true;
    final rawDiff = _phaseProgress - sweetSpotProgress;
    _recordedTimingOffset = (rawDiff / 0.32).clamp(-1.2, 1.2);
    _completeDeliveryAndResolve(timingOffset: _recordedTimingOffset);
  }

  /// Calls for another run between the wickets!
  void triggerRun() {
    if (_phase != MatchPhase.running || _isActivelyRunning || _completedRuns >= 4) {
      return;
    }
    _isActivelyRunning = true;
    _runnerProgress = 0.0;
    _commentary = _completedRuns == 0
        ? 'RUNNING! Sprint for the single!'
        : 'PUSHING FOR ${_completedRuns + 1}! Hurry before the throw!';
    notifyListeners();
  }

  /// Stops running safely at the crease and banks the completed runs.
  void stopRunning() {
    if (_phase != MatchPhase.running || _isActivelyRunning) return;
    _finishRunningPlay(isRunOut: false);
  }

  /// Requests the 3rd Umpire (DRS) review when prompted.
  void requestThirdUmpire() {
    if (_phase != MatchPhase.drsPrompt || _pendingEvent == null) return;
    final event = _pendingEvent!;
    final originalOut = !_drsPromptIsBowlingAppeal;
    _activeDrsResult = _engine.evaluateDrsReview(
      event: event,
      originalOut: originalOut,
      runOutMarginNorm: _lastRunOutMarginNorm,
    );
    _drsRevealStep = 0;
    _drsElapsed = 0.0;
    _phase = MatchPhase.thirdUmpire;
    _commentary =
        '3RD UMPIRE: Going upstairs for ${_activeDrsResult!.type.techLabel}...';
    HapticFeedback.mediumImpact();
    notifyListeners();
  }

  /// Declines the 3rd Umpire review and accepts the on-field umpire's decision.
  void declineThirdUmpire() {
    if (_phase != MatchPhase.drsPrompt || _pendingEvent == null) return;
    _commitPendingEvent(_pendingEvent!);
  }

  /// Advances past the 3rd Umpire replay screen once the verdict is revealed.
  void dismissThirdUmpire() {
    if (_phase != MatchPhase.thirdUmpire ||
        _pendingEvent == null ||
        _activeDrsResult == null) {
      return;
    }
    final result = _activeDrsResult!;
    final originalEvent = _pendingEvent!;

    // Consume a review ONLY if it wasn't overturned or umpire's call.
    if (result.outcome == DrsOutcome.outConfirmed) {
      if (isPlayerBatting) {
        _battingReviewsLeft = (_battingReviewsLeft - 1).clamp(0, 2);
      } else {
        _bowlingReviewsLeft = (_bowlingReviewsLeft - 1).clamp(0, 2);
      }
    }

    BallEvent finalEvent = originalEvent;
    if (result.originalOut) {
      // Batting team reviewed a WICKET decision
      if (result.outcome == DrsOutcome.notOutOverturned) {
        // Wicket OVERTURNED! Batter survives!
        final safeRuns = originalEvent.dismissalType == DismissalType.runOut
            ? _completedRuns
            : 0;
        finalEvent = originalEvent.copyWith(
          isWicket: false,
          clearDismissal: true,
          runsOffBat: safeRuns,
          ballLabel: originalEvent.extraType == ExtraType.noBall
              ? (safeRuns > 0 ? 'NB+$safeRuns' : 'NB')
              : (safeRuns == 0 ? '•' : '$safeRuns'),
          commentary: '3RD UMPIRE: ${result.headline} Batter survives!',
        );
      } else {
        finalEvent = originalEvent.copyWith(
          commentary: '3RD UMPIRE: ${result.headline} ${originalEvent.commentary}',
        );
      }
    } else {
      // Bowling team reviewed a NOT OUT LBW appeal
      if (result.outcome == DrsOutcome.notOutOverturned) {
        finalEvent = originalEvent.copyWith(
          isWicket: true,
          dismissalType: DismissalType.lbw,
          runsOffBat: 0,
          ballLabel: 'W',
          commentary: '3RD UMPIRE: OUT! THREE REDS! Brilliant review!',
        );
      } else {
        finalEvent = originalEvent.copyWith(
          commentary: '3RD UMPIRE: ${result.headline} Decision stays NOT OUT.',
        );
      }
    }

    _activeDrsResult = null;
    _commitPendingEvent(finalEvent);
  }

  /// Starts the oscillating precision meter when the player is bowling.
  void startBowlingMeter() {
    if (_phase != MatchPhase.ready || isPlayerBatting) return;
    _bowlingMeterValue = 0.15;
    _bowlingMeterDir = 1.0;
    _phase = MatchPhase.bowlingMeter;
    _commentary = 'Tap RELEASE in the green zone for maximum accuracy!';
    notifyListeners();
  }

  /// Releases the ball at the current meter value and animates delivery to AI batter.
  void releasePlayerBowl() {
    if (_phase != MatchPhase.bowlingMeter || isPlayerBatting) return;
    _activeDelivery = _engine.buildPlayerDelivery(
      type: _selectedDeliveryType,
      targetLine: _targetLine,
      targetLength: _targetLength,
      meterValue: _bowlingMeterValue,
      bowler: _currentInnings.currentBowler.player,
      pitch: pitch,
    );
    _phase = MatchPhase.delivering;
    _phaseProgress = 0.0;
    _commentary =
        '${_currentInnings.currentBowler.player.name} bowls ${_activeDelivery!.type.label} at ${_activeDelivery!.speedKmh} km/h!';
    notifyListeners();
  }

  /// Frame-rate independent animation step called from Ticker.
  void tick(double dtSeconds) {
    if (_isPaused) return;
    final dt = dtSeconds.clamp(0.0, 0.05);

    switch (_phase) {
      case MatchPhase.bowlingMeter:
        final speed = switch (difficulty) {
          Difficulty.easy => 1.25,
          Difficulty.medium => 1.65,
          Difficulty.hard => 2.15,
        };
        _bowlingMeterValue += _bowlingMeterDir * speed * dt;
        if (_bowlingMeterValue >= 1.0) {
          _bowlingMeterValue = 1.0;
          _bowlingMeterDir = -1.0;
        } else if (_bowlingMeterValue <= 0.0) {
          _bowlingMeterValue = 0.0;
          _bowlingMeterDir = 1.0;
        }
        notifyListeners();
      case MatchPhase.delivering:
        final delivery = _activeDelivery;
        final speedFactor = delivery == null
            ? 1.0
            : (delivery.speedKmh / 128.0).clamp(0.68, 1.25);
        final duration = (1.28 / speedFactor).clamp(0.92, 1.55);
        _phaseProgress += dt / duration;

        if (isPlayerBatting) {
          if (_phaseProgress >= 1.0 && !_hasSwung) {
            _hasSwung = true;
            _recordedTimingOffset = null;
            _completeDeliveryAndResolve(timingOffset: null);
            return;
          }
        } else {
          if (_phaseProgress >= sweetSpotProgress) {
            _completeDeliveryAndResolve(timingOffset: null);
            return;
          }
        }
        notifyListeners();
      case MatchPhase.ballInPlay:
        final isRunningShot = _shouldEnterRunningPhase(_pendingEvent);
        final inPlayDuration = isRunningShot ? 0.65 : 1.15;
        _phaseProgress += dt / inPlayDuration;
        if (_phaseProgress >= 1.0) {
          _phaseProgress = 1.0;
          if (isRunningShot) {
            _enterRunningPhase();
          } else {
            _handlePostBallFlight();
          }
          return;
        }
        notifyListeners();
      case MatchPhase.running:
        _throwProgress += dt / _runningThrowDuration;

        if (_isActivelyRunning) {
          // Each run takes ~0.78s across the pitch
          _runnerProgress += dt / 0.78;
          if (_runnerProgress >= 1.0) {
            _runnerProgress = 0.0;
            _isActivelyRunning = false;
            _completedRuns++;
            _strikerAtBottomEnd = !_strikerAtBottomEnd;
            _commentary =
                '$_completedRuns ${_completedRuns == 1 ? 'run' : 'runs'} completed! Tap RUN! for another or STAY.';
            HapticFeedback.lightImpact();

            // Stop automatically at 4 run-out-free runs or if target achieved
            final target = _currentInnings.target;
            final extra = _pendingEvent?.extraRuns ?? 0;
            if (_completedRuns >= 4 ||
                (target != null &&
                    (_currentInnings.runs + _completedRuns + extra) >= target)) {
              _finishRunningPlay(isRunOut: false);
              return;
            }
          }
        }

        // Fielder's throw hits the stumps!
        if (_throwProgress >= 1.0) {
          _throwProgress = 1.0;
          if (_isActivelyRunning) {
            // Close call check: if runner was >= 0.86 across, very tight call!
            final margin = _runnerProgress - 0.90;
            _lastRunOutMarginNorm = margin;
            final isRunOut = margin < 0.0;
            if (!isRunOut) {
              _completedRuns++;
              _strikerAtBottomEnd = !_strikerAtBottomEnd;
            }
            _finishRunningPlay(
              isRunOut: isRunOut,
              isCloseCall: margin.abs() < 0.16,
            );
          } else {
            _finishRunningPlay(isRunOut: false);
          }
          return;
        }
        notifyListeners();
      case MatchPhase.drsPrompt:
        _drsPromptTimeLeft -= dt;
        if (_drsPromptTimeLeft <= 0) {
          _drsPromptTimeLeft = 0;
          declineThirdUmpire();
          return;
        }
        notifyListeners();
      case MatchPhase.thirdUmpire:
        _drsElapsed += dt;
        final newStep = (_drsElapsed / 0.85).floor().clamp(0, 3);
        if (newStep != _drsRevealStep) {
          _drsRevealStep = newStep;
          if (_drsRevealStep == 3) {
            HapticFeedback.heavyImpact();
          } else {
            HapticFeedback.selectionClick();
          }
        }
        notifyListeners();
      case MatchPhase.ballResult:
        const resultDuration = 1.35;
        _phaseProgress += dt / resultDuration;
        if (_phaseProgress >= 1.0) {
          _advanceAfterBallResult();
          return;
        }
        notifyListeners();
      case MatchPhase.ready:
      case MatchPhase.inningsBreak:
      case MatchPhase.superOverIntro:
      case MatchPhase.matchOver:
        break;
    }
  }

  bool _shouldEnterRunningPhase(BallEvent? event) {
    if (event == null || !isPlayerBatting) return false;
    if (event.isWicket || event.extraType == ExtraType.wide) return false;
    if (event.isBoundaryFour || event.isBoundarySix) return false;
    if (event.shotAngleDeg == null || event.shotDistanceNorm < 0.25) {
      return false;
    }
    return true;
  }

  void _enterRunningPhase() {
    final event = _pendingEvent!;
    _completedRuns = 0;
    _runnerProgress = 0.0;
    _isActivelyRunning = false;
    _throwProgress = 0.0;
    _strikerAtBottomEnd = true;
    _lastRunOutMarginNorm = null;

    // Deeper hits give more time to run 2s and 3s!
    _runningThrowDuration =
        (1.65 + event.shotDistanceNorm * 2.25).clamp(1.75, 3.65);

    _phase = MatchPhase.running;
    _commentary = 'BALL IN THE GAP! Tap RUN! to sprint or STAY safe!';
    notifyListeners();
  }

  void _finishRunningPlay({
    required bool isRunOut,
    bool isCloseCall = false,
  }) {
    final base = _pendingEvent!;
    final finalRuns = _completedRuns;
    final BallEvent updated;

    if (isRunOut) {
      updated = base.copyWith(
        runsOffBat: finalRuns,
        isWicket: true,
        dismissalType: DismissalType.runOut,
        ballLabel: finalRuns > 0 ? 'W+$finalRuns' : 'W',
        commentary:
            'RUN OUT! Caught short of the crease going for run #${finalRuns + 1}!',
      );
    } else {
      updated = base.copyWith(
        runsOffBat: finalRuns,
        isWicket: false,
        clearDismissal: true,
        ballLabel: base.extraType == ExtraType.noBall
            ? (finalRuns > 0 ? 'NB+$finalRuns' : 'NB')
            : (finalRuns == 0 ? '•' : '$finalRuns'),
        commentary: finalRuns == 0
            ? 'Safe inside the crease — dot ball.'
            : 'Quick running! Completed $finalRuns ${finalRuns == 1 ? 'run' : 'runs'} safely!',
      );
    }

    _pendingEvent = updated;
    _lastEvent = updated;

    // Offer 3rd Umpire replay on Run Outs or close calls!
    if ((isRunOut && _battingReviewsLeft > 0) ||
        (isCloseCall && isRunOut)) {
      _enterDrsPrompt(isBowlingAppeal: false);
      return;
    }

    _commitPendingEvent(updated);
  }

  void _completeDeliveryAndResolve({required double? timingOffset}) {
    final delivery = _activeDelivery;
    if (delivery == null) return;

    final BallEvent event;
    if (isPlayerBatting) {
      event = _engine.resolvePlayerBatting(
        innings: _currentInnings,
        delivery: delivery,
        direction: _selectedDirection,
        shotType: _selectedShotType,
        timingOffset: timingOffset,
        difficulty: difficulty,
        pitch: pitch,
      );
    } else {
      event = _engine.resolveAiBatting(
        innings: _currentInnings,
        delivery: delivery,
        difficulty: difficulty,
        pitch: pitch,
      );
    }

    _pendingEvent = event;
    _lastEvent = event;
    _commentary = event.commentary;

    // If ball was hit into outfield, animate ball flight first!
    if (event.shotAngleDeg != null && event.shotDistanceNorm > 0.05) {
      _phase = MatchPhase.ballInPlay;
      _phaseProgress = 0.0;
      notifyListeners();
      return;
    }

    _handlePostBallFlight();
  }

  void _handlePostBallFlight() {
    final event = _pendingEvent;
    if (event == null) return;

    // 1. Player is BATTING and given OUT on a reviewable decision (LBW / Caught / Stumped)
    if (isPlayerBatting &&
        _engine.isReviewableWicket(event) &&
        _battingReviewsLeft > 0 &&
        mode != GameMode.netPractice) {
      _enterDrsPrompt(isBowlingAppeal: false);
      return;
    }

    // 2. Player is BOWLING and a close LBW appeal was given NOT OUT
    if (!isPlayerBatting &&
        _engine.isCloseLbwAppeal(event) &&
        _bowlingReviewsLeft > 0) {
      _enterDrsPrompt(isBowlingAppeal: true);
      return;
    }

    _commitPendingEvent(event);
  }

  void _enterDrsPrompt({required bool isBowlingAppeal}) {
    _drsPromptIsBowlingAppeal = isBowlingAppeal;
    _drsPromptTimeLeft = drsPromptMaxSeconds;
    _phase = MatchPhase.drsPrompt;
    _commentary = isBowlingAppeal
        ? 'CLOSE APPEAL! Ask the 3rd Umpire (DRS)?'
        : 'OUT! Review the decision with the 3rd Umpire (DRS)?';
    HapticFeedback.mediumImpact();
    notifyListeners();
  }

  void _commitPendingEvent(BallEvent event) {
    _pendingEvent = null;
    _lastEvent = event;
    _commentary = event.commentary;

    if (mode == GameMode.netPractice) {
      if (event.isWicket) {
        _practiceStreak = 0;
      } else if (event.runsOffBat > 0) {
        _practiceStreak++;
        _careerRepository.recordPracticeStreak(_practiceStreak);
      }
    }

    final prevBowlerId = _currentInnings.currentBowler.player.id;
    _currentInnings = _engine.applyBallEvent(_currentInnings, event);
    if (_currentInnings.currentBowler.player.id != prevBowlerId) {
      _syncDefaultDeliveryForCurrentBowler();
    }

    _triggerHapticsForEvent(event);

    if (event.isWicket) {
      _bannerTitle = switch (event.dismissalType) {
        DismissalType.bowled => 'BOWLED!',
        DismissalType.caught => 'CAUGHT OUT!',
        DismissalType.lbw => 'OUT! LBW',
        DismissalType.stumped => 'STUMPED!',
        DismissalType.runOut => 'RUN OUT!',
        null => 'WICKET!',
      };
      _bannerSubtitle = event.timingGrade.label;
    } else if (event.extraType == ExtraType.wide) {
      _bannerTitle = 'WIDE BALL';
      _bannerSubtitle = '+1 Extra Run';
    } else if (event.extraType == ExtraType.noBall) {
      _bannerTitle =
          event.runsOffBat > 0 ? 'NO BALL + ${event.runsOffBat}!' : 'NO BALL!';
      _bannerSubtitle = 'FREE HIT NEXT BALL';
    } else if (event.runsOffBat == 6) {
      _bannerTitle = 'MASSIVE SIX!';
      _bannerSubtitle = event.timingGrade.label;
    } else if (event.runsOffBat == 4) {
      _bannerTitle = 'CRACKING FOUR!';
      _bannerSubtitle = event.timingGrade.label;
    } else if (event.runsOffBat > 0) {
      _bannerTitle =
          '${event.runsOffBat} ${event.runsOffBat == 1 ? 'RUN' : 'RUNS'}';
      _bannerSubtitle = 'SAFE & COMPLETED';
    } else {
      _bannerTitle = 'DOT BALL';
      _bannerSubtitle = event.timingGrade.label;
    }

    _phase = MatchPhase.ballResult;
    _phaseProgress = 0.0;
    if (event.isBoundaryFour || event.isBoundarySix) {
      // Smart-capped commercial: only every 4th boundary & respecting 90s cooldown!
      _adService?.onBoundaryHit();
    }
    notifyListeners();
  }

  void _advanceAfterBallResult() {
    if (_currentInnings.isComplete) {
      _handleInningsComplete();
      return;
    }

    _phase = MatchPhase.ready;
    _phaseProgress = 0.0;
    if (_currentInnings.isFreeHitNext) {
      _commentary =
          'FREE HIT! ${_currentInnings.striker.player.name} can swing freely!';
    }
    notifyListeners();
  }

  void _handleInningsComplete() {
    if (mode == GameMode.chaseChallenge) {
      _secondInningsSummary = _currentInnings;
      _finalizeMatch();
      return;
    }

    if (_inningsNumber == 1) {
      _firstInningsSummary = _currentInnings;
      _phase = MatchPhase.inningsBreak;
      _phaseProgress = 0.0;
      _commentary =
          'Innings complete! ${_currentInnings.battingTeam.shortName} posted ${_currentInnings.runs}/${_currentInnings.wickets}.';
      _adService?.showInterstitialIfAllowed(reason: 'innings_break');
      notifyListeners();
    } else {
      _secondInningsSummary = _currentInnings;
      final firstRuns = _firstInningsSummary?.runs ?? 0;
      final secondRuns = _currentInnings.runs;

      if (firstRuns == secondRuns && !_isSuperOver) {
        _isSuperOver = true;
        _phase = MatchPhase.superOverIntro;
        _commentary = 'SCORES LEVEL! Get ready for a thrilling 1-Over SUPER OVER!';
        notifyListeners();
        return;
      }

      _finalizeMatch();
    }
  }

  /// Starts the 2nd innings after the innings break.
  void startSecondInnings() {
    if (_phase != MatchPhase.inningsBreak) return;
    final first = _firstInningsSummary!;
    _inningsNumber = 2;
    _battingReviewsLeft = 2;
    _bowlingReviewsLeft = 2;
    _currentInnings = _engine.createInnings(
      battingTeam: first.bowlingTeam,
      bowlingTeam: first.battingTeam,
      maxOvers: _isSuperOver ? 1 : format.overs,
      maxWickets: _isSuperOver ? 2 : format.maxWickets,
      isPlayerBatting: !first.isPlayerBatting,
      target: first.runs + 1,
    );
    _lastEvent = null;
    _pendingEvent = null;
    _activeDelivery = null;
    _syncDefaultDeliveryForCurrentBowler();
    _phase = MatchPhase.ready;
    _phaseProgress = 0.0;
    _commentary =
        '2nd Innings: ${_currentInnings.battingTeam.shortName} need ${_currentInnings.target} runs to win!';
    notifyListeners();
  }

  /// Starts a 1-over Super Over tie-breaker!
  void startSuperOver() {
    if (_phase != MatchPhase.superOverIntro) return;
    _inningsNumber = 1;
    _battingReviewsLeft = 1;
    _bowlingReviewsLeft = 1;
    _firstInningsSummary = null;
    _secondInningsSummary = null;
    _currentInnings = _engine.createInnings(
      battingTeam: playerTeam,
      bowlingTeam: opponentTeam,
      maxOvers: 1,
      maxWickets: 2,
      isPlayerBatting: true,
    );
    _lastEvent = null;
    _pendingEvent = null;
    _activeDelivery = null;
    _syncDefaultDeliveryForCurrentBowler();
    _phase = MatchPhase.ready;
    _phaseProgress = 0.0;
    _commentary =
        'SUPER OVER! 6 balls, 2 wickets — ${playerTeam.shortName} bat first!';
    notifyListeners();
  }

  void _finalizeMatch() {
    _phase = MatchPhase.matchOver;
    final first = _firstInningsSummary!;
    final second = _secondInningsSummary!;

    final playerInnings = first.isPlayerBatting ? first : second;
    final opponentInnings = first.isPlayerBatting ? second : first;

    if (playerInnings.runs > opponentInnings.runs) {
      _didPlayerWin = true;
      _isMatchTied = false;
      if (second.isPlayerBatting) {
        final wicketsLeft = second.maxWickets - second.wickets;
        _matchResultHeadline = '${playerTeam.shortName} WON!';
        _matchResultDetail =
            'Won by $wicketsLeft ${wicketsLeft == 1 ? 'wicket' : 'wickets'} (${second.ballsRemaining} balls left)';
      } else {
        final margin = playerInnings.runs - opponentInnings.runs;
        _matchResultHeadline = '${playerTeam.shortName} WON!';
        _matchResultDetail =
            'Won by $margin ${margin == 1 ? 'run' : 'runs'}';
      }
    } else if (opponentInnings.runs > playerInnings.runs) {
      _didPlayerWin = false;
      _isMatchTied = false;
      if (!second.isPlayerBatting) {
        final wicketsLeft = second.maxWickets - second.wickets;
        _matchResultHeadline = '${opponentTeam.shortName} WON';
        _matchResultDetail =
            '${opponentTeam.shortName} won by $wicketsLeft ${wicketsLeft == 1 ? 'wicket' : 'wickets'}';
      } else {
        final margin = opponentInnings.runs - playerInnings.runs;
        _matchResultHeadline = '${opponentTeam.shortName} WON';
        _matchResultDetail =
            'Fell short by $margin ${margin == 1 ? 'run' : 'runs'}';
      }
    } else {
      _didPlayerWin = false;
      _isMatchTied = true;
      _matchResultHeadline = 'MATCH TIED!';
      _matchResultDetail = 'Even after the Super Over — what a thriller!';
    }

    if (!_statsRecorded && mode != GameMode.netPractice) {
      _statsRecorded = true;
      final highestIndividual = playerInnings.batterScores
          .map((b) => b.runs)
          .fold<int>(0, max);

      final record = MatchRecord(
        timestampIso: DateTime.now().toIso8601String(),
        playerTeamShort: playerTeam.shortName,
        opponentTeamShort: opponentTeam.shortName,
        playerScore: '${playerInnings.runs}/${playerInnings.wickets}',
        opponentScore: '${opponentInnings.runs}/${opponentInnings.wickets}',
        resultSummary: '$_matchResultHeadline • $_matchResultDetail',
        didPlayerWin: _didPlayerWin,
        formatLabel: mode == GameMode.chaseChallenge
            ? 'Chase 2 Ov'
            : (_isSuperOver ? '${format.label} (SO)' : format.label),
        modeLabel: mode.label,
      );

      _careerRepository.recordMatchResult(
        record: record,
        playerRuns: playerInnings.runs,
        playerFours: playerInnings.totalFours,
        playerSixes: playerInnings.totalSixes,
        playerWicketsTaken: opponentInnings.wickets,
        highestBatterScore: highestIndividual,
        isTie: _isMatchTied,
      );
    }
    _adService?.showInterstitialIfAllowed(reason: 'match_over');
    notifyListeners();
  }

  /// Lets the player voluntarily watch a Rewarded Video Ad to earn +1 extra DRS review.
  Future<bool> watchAdForExtraDrsReview() async {
    final ads = _adService;
    if (ads == null) return false;
    return ads.showRewardedAd(
      onRewardEarned: () {
        if (isPlayerBatting) {
          _battingReviewsLeft++;
        } else {
          _bowlingReviewsLeft++;
        }
        _commentary = 'REWARD EARNED! +1 Extra 3rd Umpire (DRS) Review added!';
        notifyListeners();
      },
    );
  }

  /// Quickly simulates the remainder of the current bowling innings if the player wants to jump back to batting.
  void quickSimCurrentOver() {
    if (_phase != MatchPhase.ready || isPlayerBatting || _currentInnings.isComplete) {
      return;
    }
    final remainingInOver = 6 - (_currentInnings.legalBalls % 6);
    int bowled = 0;
    while (bowled < remainingInOver && !_currentInnings.isComplete) {
      final delivery = _engine.planAiDelivery(
        innings: _currentInnings,
        difficulty: difficulty,
        pitch: pitch,
      );
      final event = _engine.resolveAiBatting(
        innings: _currentInnings,
        delivery: delivery,
        difficulty: difficulty,
        pitch: pitch,
      );
      _lastEvent = event;
      _currentInnings = _engine.applyBallEvent(_currentInnings, event);
      if (event.isLegalDelivery) bowled++;
    }
    _syncDefaultDeliveryForCurrentBowler();
    if (_currentInnings.isComplete) {
      _handleInningsComplete();
    } else {
      _commentary =
          'Over simulated! ${_currentInnings.battingTeam.shortName} are ${_currentInnings.runs}/${_currentInnings.wickets} (${_currentInnings.oversText}).';
      notifyListeners();
    }
  }

  void _triggerHapticsForEvent(BallEvent event) {
    if (!_careerRepository.settings.hapticsEnabled) return;
    if (event.isWicket || event.isBoundarySix) {
      HapticFeedback.heavyImpact();
    } else if (event.isBoundaryFour) {
      HapticFeedback.mediumImpact();
    } else if (event.runsOffBat > 0) {
      HapticFeedback.lightImpact();
    }
  }
}
