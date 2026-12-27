import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/domain/engine/cricket_engine.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';

/// Phases of live cricket gameplay.
enum MatchPhase {
  ready, // Waiting for player to trigger next delivery (or aim bowling)
  bowlingMeter, // Player is bowling: power/precision meter oscillates
  delivering, // Ball traveling down pitch toward batter (batting timing window!)
  ballInPlay, // Ball hit across the outfield / fielders chasing
  ballResult, // Brief celebration banner before next ball
  inningsBreak, // Between 1st and 2nd innings
  superOverIntro, // Tied match -> Super Over!
  matchOver, // Final result screen
}

/// ViewModel orchestrating a complete offline cricket match & 60fps ball animation.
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
    CricketEngine? engine,
  })  : _careerRepository = careerRepository, // ignore: prefer_initializing_formals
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
      _firstInningsSummary = _engine.createInnings(
        battingTeam: opponentTeam,
        bowlingTeam: playerTeam,
        maxOvers: 2,
        maxWickets: 5,
        isPlayerBatting: false,
      ).copyWith(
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
    // Timing offset normalized around sweetSpotProgress (0.78).
    // Span ±0.35 -> [-1.0, +1.0].
    final rawDiff = _phaseProgress - sweetSpotProgress;
    _recordedTimingOffset = (rawDiff / 0.32).clamp(-1.2, 1.2);
    _completeDeliveryAndResolve(timingOffset: _recordedTimingOffset);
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
        // Total delivery duration ~0.95s - 1.45s so timing feels responsive and readable!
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
          // AI batter meets the ball right around sweetSpotProgress.
          if (_phaseProgress >= sweetSpotProgress) {
            _completeDeliveryAndResolve(timingOffset: null);
            return;
          }
        }
        notifyListeners();
      case MatchPhase.ballInPlay:
        const inPlayDuration = 1.25;
        _phaseProgress += dt / inPlayDuration;
        if (_phaseProgress >= 1.0) {
          _phaseProgress = 1.0;
          _enterBallResultPhase();
          return;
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

    _lastEvent = event;
    _commentary = event.commentary;

    // Update Net Practice streak.
    if (mode == GameMode.netPractice) {
      if (event.isWicket) {
        _practiceStreak = 0;
      } else if (event.runsOffBat > 0) {
        _practiceStreak++;
        _careerRepository.recordPracticeStreak(_practiceStreak);
      }
    }

    // Apply cricket rules to innings state.
    final prevBowlerId = _currentInnings.currentBowler.player.id;
    _currentInnings = _engine.applyBallEvent(_currentInnings, event);
    if (_currentInnings.currentBowler.player.id != prevBowlerId) {
      _syncDefaultDeliveryForCurrentBowler();
    }

    _triggerHapticsForEvent(event);

    // Build celebration banner text.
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
      _bannerSubtitle = event.timingGrade.label;
    } else {
      _bannerTitle = 'DOT BALL';
      _bannerSubtitle = event.timingGrade.label;
    }

    // If the ball was hit into the outfield, animate the ball flight first!
    if (event.shotAngleDeg != null && event.shotDistanceNorm > 0.05) {
      _phase = MatchPhase.ballInPlay;
      _phaseProgress = 0.0;
    } else {
      _enterBallResultPhase();
    }
    notifyListeners();
  }

  void _enterBallResultPhase() {
    _phase = MatchPhase.ballResult;
    _phaseProgress = 0.0;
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
      notifyListeners();
    } else {
      _secondInningsSummary = _currentInnings;
      final firstRuns = _firstInningsSummary?.runs ?? 0;
      final secondRuns = _currentInnings.runs;

      // Trigger thrilling Super Over if tied and not already in Super Over!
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
    _currentInnings = _engine.createInnings(
      battingTeam: first.bowlingTeam,
      bowlingTeam: first.battingTeam,
      maxOvers: _isSuperOver ? 1 : format.overs,
      maxWickets: _isSuperOver ? 2 : format.maxWickets,
      isPlayerBatting: !first.isPlayerBatting,
      target: first.runs + 1,
    );
    _lastEvent = null;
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
    notifyListeners();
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
