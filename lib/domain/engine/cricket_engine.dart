import 'dart:math';

import '../models/cricket_models.dart';

/// Pure, testable cricket physics & rules engine.
class CricketEngine {
  CricketEngine({Random? random}) : _rng = random ?? Random();

  final Random _rng;

  /// Creates the initial state for an innings.
  InningsState createInnings({
    required CricketTeam battingTeam,
    required CricketTeam bowlingTeam,
    required int maxOvers,
    required int maxWickets,
    required bool isPlayerBatting,
    int? target,
    bool endlessPractice = false,
  }) {
    final batterScores = battingTeam.roster.asMap().entries.map((entry) {
      return BatterScore(
        player: entry.value,
        hasBatted: entry.key < 2,
      );
    }).toList();

    // Pick top 5 bowlers sorted by bowling skill (preserving roster order tie-break).
    final sortedBowlers = [...bowlingTeam.roster]
      ..sort((a, b) => b.bowlingSkill.compareTo(a.bowlingSkill));
    final selectedBowlers = sortedBowlers.take(5).toList();
    final bowlerFigures =
        selectedBowlers.map((p) => BowlerFigures(player: p)).toList();

    return InningsState(
      battingTeam: battingTeam,
      bowlingTeam: bowlingTeam,
      maxOvers: maxOvers,
      maxWickets: maxWickets.clamp(1, battingTeam.roster.length - 1),
      isPlayerBatting: isPlayerBatting,
      batterScores: batterScores,
      bowlerFigures: bowlerFigures,
      strikerIndex: 0,
      nonStrikerIndex: 1,
      nextBatterIndex: 2,
      currentBowlerIndex: 0,
      target: target,
      endlessPractice: endlessPractice,
    );
  }

  /// Generates a smart AI delivery for the current bowler.
  DeliveryPlan planAiDelivery({
    required InningsState innings,
    required Difficulty difficulty,
    required PitchType pitch,
  }) {
    final bowler = innings.currentBowler.player;
    final isDeathOver = innings.ballsRemaining <= 6 && !innings.endlessPractice;

    final List<DeliveryType> pool;
    if (bowler.isSpinner) {
      pool = [
        DeliveryType.offSpin,
        DeliveryType.legSpin,
        DeliveryType.slowerBall,
      ];
    } else if (isDeathOver) {
      pool = [
        DeliveryType.yorker,
        DeliveryType.yorker,
        DeliveryType.slowerBall,
        DeliveryType.bouncer,
        DeliveryType.fastStraight,
      ];
    } else {
      pool = [
        DeliveryType.fastStraight,
        DeliveryType.outswinger,
        DeliveryType.inswinger,
        DeliveryType.bouncer,
        DeliveryType.yorker,
        DeliveryType.slowerBall,
      ];
    }

    final type = pool[_rng.nextInt(pool.length)];
    final speedKmh =
        type.minKmh + _rng.nextInt((type.maxKmh - type.minKmh).clamp(1, 30));

    // Slight chance of wide or no-ball (more common on Easy, rare on Hard).
    final extraRoll = _rng.nextDouble();
    final wideProb = switch (difficulty) {
      Difficulty.easy => 0.055,
      Difficulty.medium => 0.03,
      Difficulty.hard => 0.015,
    };
    final noBallProb = switch (difficulty) {
      Difficulty.easy => 0.035,
      Difficulty.medium => 0.02,
      Difficulty.hard => 0.01,
    };

    final isWide = extraRoll < wideProb;
    final isNoBall = !isWide && extraRoll < (wideProb + noBallProb);

    double line;
    if (isWide) {
      line = _rng.nextBool() ? -1.02 : 1.02;
    } else {
      final spread = 0.65 - (difficulty.aiSkill * 0.25);
      line = ((_rng.nextDouble() * 2 - 1) * spread).clamp(-0.75, 0.75);
    }

    final lengthNoise = (_rng.nextDouble() - 0.5) * 0.18;
    final length = (type.defaultLength + lengthNoise).clamp(0.18, 0.92);
    final accuracy = (0.45 +
            (bowler.bowlingSkill / 100.0) * 0.35 +
            difficulty.aiSkill * 0.20 +
            pitch.seamBoost)
        .clamp(0.3, 0.98);

    return DeliveryPlan(
      type: type,
      line: line,
      length: length,
      speedKmh: speedKmh,
      accuracy: accuracy,
      isWide: isWide,
      isNoBall: isNoBall,
    );
  }

  /// Builds a player-controlled delivery from chosen type, target, and meter precision.
  /// [meterValue] is in [0.0, 1.0], where 0.5 is ideal precision, > 0.93 is a no-ball overstep.
  DeliveryPlan buildPlayerDelivery({
    required DeliveryType type,
    required double targetLine,
    required double targetLength,
    required double meterValue,
    required CricketPlayer bowler,
    required PitchType pitch,
  }) {
    final clampedMeter = meterValue.clamp(0.0, 1.0);
    final distanceFromCenter = (clampedMeter - 0.5).abs(); // 0.0 best .. 0.5 worst
    final accuracy = (1.0 - distanceFromCenter * 1.85).clamp(0.1, 1.0);

    final isNoBall = clampedMeter >= 0.93;
    final drift = (1.0 - accuracy) * (_rng.nextDouble() * 0.42 - 0.21);
    final actualLine = (targetLine + drift).clamp(-1.15, 1.15);
    final isWide = !isNoBall && (actualLine.abs() > 0.92 || clampedMeter <= 0.05);

    final speedSpan = (type.maxKmh - type.minKmh).toDouble();
    final speedKmh = (type.minKmh + speedSpan * (0.4 + accuracy * 0.6)).round();
    final actualLength =
        (targetLength + (1.0 - accuracy) * (_rng.nextDouble() * 0.16 - 0.08))
            .clamp(0.16, 0.94);

    final effectiveAccuracy = (accuracy +
            (bowler.bowlingSkill - 75) * 0.004 +
            (type.isSpin ? pitch.spinBoost : pitch.seamBoost))
        .clamp(0.15, 1.0);

    return DeliveryPlan(
      type: type,
      line: isWide ? (actualLine >= 0 ? 1.02 : -1.02) : actualLine,
      length: actualLength,
      speedKmh: speedKmh,
      accuracy: effectiveAccuracy,
      isWide: isWide,
      isNoBall: isNoBall,
    );
  }

  /// Evaluates a player's batting swing.
  /// [timingOffset] is in [-1.0, 1.0] (0.0 = perfect sweet spot; negative = early; positive = late).
  /// Pass `null` if the batter did not swing (left the ball / missed timing window).
  BallEvent resolvePlayerBatting({
    required InningsState innings,
    required DeliveryPlan delivery,
    required ShotDirection direction,
    required ShotType shotType,
    required double? timingOffset,
    required Difficulty difficulty,
    required PitchType pitch,
  }) {
    final batter = innings.striker.player;
    final bowler = innings.currentBowler.player;
    final isFreeHit = innings.isFreeHitNext;

    // 1. Wide ball left alone (or missed cleanly)
    if (delivery.isWide && (timingOffset == null || timingOffset.abs() > 0.45)) {
      return BallEvent(
        delivery: delivery,
        runsOffBat: 0,
        extraRuns: 1,
        extraType: ExtraType.wide,
        isWicket: false,
        timingGrade: TimingGrade.miss,
        commentary: 'Wide down the ${delivery.line < 0 ? 'off' : 'leg'} side! +1 extra.',
        ballLabel: 'WD',
        batterId: batter.id,
        bowlerId: bowler.id,
        isFreeHitBall: isFreeHit,
      );
    }

    // 2. Grade the timing (adjusted for difficulty & batter skill)
    final TimingGrade grade = _gradeTiming(
      timingOffset: timingOffset,
      difficulty: difficulty,
      batterSkill: batter.battingSkill,
      bowlerAccuracy: delivery.accuracy,
    );

    return _resolveShotOutcome(
      innings: innings,
      delivery: delivery,
      direction: direction,
      shotType: shotType,
      grade: grade,
      pitch: pitch,
      difficulty: difficulty,
    );
  }

  /// Evaluates an AI batter facing a player-bowled delivery.
  BallEvent resolveAiBatting({
    required InningsState innings,
    required DeliveryPlan delivery,
    required Difficulty difficulty,
    required PitchType pitch,
  }) {
    final batter = innings.striker.player;
    final bowler = innings.currentBowler.player;
    final isFreeHit = innings.isFreeHitNext;

    if (delivery.isWide) {
      return BallEvent(
        delivery: delivery,
        runsOffBat: 0,
        extraRuns: 1,
        extraType: ExtraType.wide,
        isWicket: false,
        timingGrade: TimingGrade.miss,
        commentary: 'Wide called by the umpire! Bonus run to ${innings.battingTeam.shortName}.',
        ballLabel: 'WD',
        batterId: batter.id,
        bowlerId: bowler.id,
        isFreeHitBall: isFreeHit,
      );
    }

    // AI chooses shot type based on required run rate, wickets in hand & free hit.
    final reqRr = innings.requiredRunRate ?? 8.5;
    final wicketsInHand = innings.maxWickets - innings.wickets;
    final ShotType shotType;
    if (isFreeHit) {
      shotType = ShotType.lofted;
    } else if (reqRr > 11.5 || innings.ballsRemaining <= 6) {
      shotType = _rng.nextDouble() < 0.72 ? ShotType.lofted : ShotType.grounded;
    } else if (wicketsInHand <= 2 && reqRr < 8.0) {
      shotType = _rng.nextDouble() < 0.45 ? ShotType.defend : ShotType.grounded;
    } else {
      final r = _rng.nextDouble();
      if (r < 0.34) {
        shotType = ShotType.lofted;
      } else if (r < 0.85) {
        shotType = ShotType.grounded;
      } else {
        shotType = ShotType.defend;
      }
    }

    // AI chooses sensible direction based on ball line.
    final ShotDirection direction;
    if (delivery.line < -0.2) {
      direction = _rng.nextBool() ? ShotDirection.cover : ShotDirection.thirdMan;
    } else if (delivery.line > 0.2) {
      direction = _rng.nextBool() ? ShotDirection.midWicket : ShotDirection.squareLeg;
    } else {
      final central = [
        ShotDirection.straight,
        ShotDirection.cover,
        ShotDirection.midWicket,
      ];
      direction = central[_rng.nextInt(central.length)];
    }

    // Simulate AI timing offset influenced by difficulty, batter skill vs player's bowling accuracy.
    final skillEdge = (difficulty.aiSkill * 0.55) +
        (batter.battingSkill / 100.0) * 0.30 -
        (delivery.accuracy * 0.48) -
        (delivery.type == DeliveryType.yorker && delivery.accuracy > 0.8 ? 0.14 : 0.0);

    // Higher skillEdge -> smaller timing spread.
    final sigma = (0.38 - skillEdge * 0.26).clamp(0.11, 0.44);
    final rawOffset = (_rng.nextDouble() + _rng.nextDouble() - 1.0) * sigma * 1.45;

    final grade = _gradeTiming(
      timingOffset: rawOffset,
      difficulty: Difficulty.medium,
      batterSkill: batter.battingSkill,
      bowlerAccuracy: delivery.accuracy,
    );

    return _resolveShotOutcome(
      innings: innings,
      delivery: delivery,
      direction: direction,
      shotType: shotType,
      grade: grade,
      pitch: pitch,
      difficulty: difficulty,
    );
  }

  TimingGrade _gradeTiming({
    required double? timingOffset,
    required Difficulty difficulty,
    required int batterSkill,
    required double bowlerAccuracy,
  }) {
    if (timingOffset == null) return TimingGrade.miss;

    final skillBonus = ((batterSkill - 75) * 0.0012).clamp(-0.02, 0.03);
    final accuracyPenalty = (bowlerAccuracy - 0.65) * 0.04;
    final perfectHalfWindow =
        (0.13 + difficulty.timingBonus + skillBonus - accuracyPenalty)
            .clamp(0.075, 0.21);
    final goodHalfWindow = (perfectHalfWindow + 0.15).clamp(0.20, 0.38);
    final edgeHalfWindow = (goodHalfWindow + 0.18).clamp(0.38, 0.58);

    final absOff = timingOffset.abs();
    if (absOff <= perfectHalfWindow) return TimingGrade.perfect;
    if (absOff <= goodHalfWindow) return TimingGrade.good;
    if (absOff <= edgeHalfWindow) {
      return timingOffset < 0 ? TimingGrade.early : TimingGrade.late;
    }
    return TimingGrade.miss;
  }

  BallEvent _resolveShotOutcome({
    required InningsState innings,
    required DeliveryPlan delivery,
    required ShotDirection direction,
    required ShotType shotType,
    required TimingGrade grade,
    required PitchType pitch,
    required Difficulty difficulty,
  }) {
    final batter = innings.striker.player;
    final bowler = innings.currentBowler.player;
    final isFreeHit = innings.isFreeHitNext;
    final isNoBall = delivery.isNoBall;
    final extraType = isNoBall ? ExtraType.noBall : ExtraType.none;
    final extraRuns = isNoBall ? 1 : 0;
    final canBeOutNormally = !isFreeHit && !isNoBall;

    // Check line/length compatibility with shot direction.
    final lineMatchBonus = _lineCompatibility(delivery.line, direction);
    final isStumpLine = delivery.line.abs() <= 0.30;
    final isYorkerOrFull = delivery.length >= 0.72;
    final isBouncer = delivery.length <= 0.34;
    final batterPower = (batter.battingSkill / 100.0) + pitch.battingBoost;

    // 1. MISSED BALL
    if (grade == TimingGrade.miss) {
      if (canBeOutNormally && isStumpLine && !isBouncer) {
        final wicketProb = isYorkerOrFull
            ? 0.78
            : (0.42 + delivery.accuracy * 0.25);
        if (_rng.nextDouble() < wicketProb) {
          final isBowled = isYorkerOrFull || _rng.nextDouble() < 0.65;
          final dismissal = isBowled ? DismissalType.bowled : DismissalType.lbw;
          return BallEvent(
            delivery: delivery,
            runsOffBat: 0,
            extraRuns: extraRuns,
            extraType: extraType,
            isWicket: true,
            dismissalType: dismissal,
            timingGrade: grade,
            commentary: isBowled
                ? 'TIMBER! ${bowler.name} crashes right through ${batter.name}\'s gate!'
                : 'PLUMB LBW! Umpire raises the finger—${batter.name} has to walk!',
            ballLabel: 'W',
            batterId: batter.id,
            bowlerId: bowler.id,
            isFreeHitBall: isFreeHit,
            shotType: shotType,
          );
        }
      }

      if (canBeOutNormally &&
          delivery.type.isSpin &&
          shotType == ShotType.lofted &&
          _rng.nextDouble() < 0.28) {
        return BallEvent(
          delivery: delivery,
          runsOffBat: 0,
          extraRuns: extraRuns,
          extraType: extraType,
          isWicket: true,
          dismissalType: DismissalType.stumped,
          timingGrade: grade,
          commentary:
              'STUMPED! Beaten in flight by ${bowler.name} and whipped off in a flash!',
          ballLabel: 'W',
          batterId: batter.id,
          bowlerId: bowler.id,
          isFreeHitBall: isFreeHit,
          shotType: shotType,
        );
      }

      return BallEvent(
        delivery: delivery,
        runsOffBat: 0,
        extraRuns: extraRuns,
        extraType: extraType,
        isWicket: false,
        timingGrade: grade,
        commentary: isNoBall
            ? 'No-ball! ${batter.name} misses, Free Hit coming up!'
            : 'Swing and a miss! ${bowler.name} beats the outside edge.',
        ballLabel: isNoBall ? 'NB' : '•',
        batterId: batter.id,
        bowlerId: bowler.id,
        isFreeHitBall: isFreeHit,
        shotType: shotType,
      );
    }

    // 2. EARLY OR LATE MISTIMED SHOT
    if (grade == TimingGrade.early || grade == TimingGrade.late) {
      final catchChance = switch (shotType) {
        ShotType.lofted => (0.56 - batterPower * 0.14 + delivery.accuracy * 0.12)
            .clamp(0.28, 0.74),
        ShotType.grounded => (0.18 + delivery.accuracy * 0.10).clamp(0.10, 0.34),
        ShotType.defend => 0.04,
      };

      if (canBeOutNormally && _rng.nextDouble() < catchChance) {
        final angle = direction.angleDeg + (_rng.nextDouble() * 18 - 9);
        return BallEvent(
          delivery: delivery,
          runsOffBat: 0,
          extraRuns: extraRuns,
          extraType: extraType,
          isWicket: true,
          dismissalType: DismissalType.caught,
          timingGrade: grade,
          commentary: shotType == ShotType.lofted
              ? 'HIGH IN THE AIR... AND TAKEN! Mistimed ${direction.label.toLowerCase()} ends ${batter.name}\'s stay!'
              : 'EDGED AND GONE! Sharp catch off ${bowler.name}!',
          ballLabel: 'W',
          batterId: batter.id,
          bowlerId: bowler.id,
          isFreeHitBall: isFreeHit,
          shotAngleDeg: angle,
          shotDistanceNorm: shotType == ShotType.lofted ? 0.62 : 0.22,
          shotLoftHeight: shotType == ShotType.lofted ? 0.72 : 0.25,
          shotType: shotType,
        );
      }

      // Survived mistime: dot or scrappy single (rarely 2).
      final runs = shotType == ShotType.defend
          ? 0
          : (_rng.nextDouble() < 0.58 ? 1 : 0);
      final angle = direction.angleDeg + (_rng.nextDouble() * 26 - 13);
      return BallEvent(
        delivery: delivery,
        runsOffBat: runs,
        extraRuns: extraRuns,
        extraType: extraType,
        isWicket: false,
        timingGrade: grade,
        commentary: runs == 0
            ? '${grade.label} timing—tapped straight to the fielder for no run.'
            : 'Mistimed ${grade.label.toLowerCase()}, drops safe in the gap for a quick single!',
        ballLabel: _formatBallLabel(runs, extraType),
        batterId: batter.id,
        bowlerId: bowler.id,
        isFreeHitBall: isFreeHit,
        shotAngleDeg: angle,
        shotDistanceNorm: runs == 0 ? 0.34 : 0.54,
        shotLoftHeight: shotType == ShotType.lofted ? 0.42 : 0.08,
        shotType: shotType,
      );
    }

    // 3. GOOD TIMING
    if (grade == TimingGrade.good) {
      if (shotType == ShotType.defend) {
        final runs = _rng.nextDouble() < 0.35 ? 1 : 0;
        return BallEvent(
          delivery: delivery,
          runsOffBat: runs,
          extraRuns: extraRuns,
          extraType: extraType,
          isWicket: false,
          timingGrade: grade,
          commentary: runs == 0
              ? 'Solid defensive block from ${batter.name}.'
              : 'Soft hands into the gap—smart single!',
          ballLabel: _formatBallLabel(runs, extraType),
          batterId: batter.id,
          bowlerId: bowler.id,
          isFreeHitBall: isFreeHit,
          shotAngleDeg: direction.angleDeg,
          shotDistanceNorm: runs == 0 ? 0.22 : 0.46,
          shotLoftHeight: 0.0,
          shotType: shotType,
        );
      }

      if (shotType == ShotType.lofted) {
        // Small boundary-rope catch chance on good (not perfect) loft.
        if (canBeOutNormally && _rng.nextDouble() < 0.16) {
          return BallEvent(
            delivery: delivery,
            runsOffBat: 0,
            extraRuns: extraRuns,
            extraType: extraType,
            isWicket: true,
            dismissalType: DismissalType.caught,
            timingGrade: grade,
            commentary:
                'CAUGHT AT THE BOUNDARY! Just short of the ropes—brilliant grab!',
            ballLabel: 'W',
            batterId: batter.id,
            bowlerId: bowler.id,
            isFreeHitBall: isFreeHit,
            shotAngleDeg: direction.angleDeg,
            shotDistanceNorm: 0.92,
            shotLoftHeight: 0.80,
            shotType: shotType,
          );
        }

        final roll = _rng.nextDouble() + lineMatchBonus + (batterPower - 0.82) * 0.4;
        final int runs;
        if (roll > 0.76) {
          runs = 6;
        } else if (roll > 0.38) {
          runs = 4;
        } else {
          runs = 2;
        }

        return BallEvent(
          delivery: delivery,
          runsOffBat: runs,
          extraRuns: extraRuns,
          extraType: extraType,
          isWicket: false,
          timingGrade: grade,
          commentary: _runsCommentary(runs, batter.name, direction, lofted: true),
          ballLabel: _formatBallLabel(runs, extraType),
          batterId: batter.id,
          bowlerId: bowler.id,
          isFreeHitBall: isFreeHit,
          shotAngleDeg: direction.angleDeg + (_rng.nextDouble() * 12 - 6),
          shotDistanceNorm: runs == 6 ? 1.15 : (runs == 4 ? 1.02 : 0.76),
          shotLoftHeight: runs == 6 ? 0.92 : (runs == 4 ? 0.58 : 0.45),
          shotType: shotType,
        );
      }

      // Good + Grounded
      final roll = _rng.nextDouble() + lineMatchBonus;
      final int runs;
      if (roll > 0.72) {
        runs = 4;
      } else if (roll > 0.35) {
        runs = 2;
      } else {
        runs = 1;
      }

      return BallEvent(
        delivery: delivery,
        runsOffBat: runs,
        extraRuns: extraRuns,
        extraType: extraType,
        isWicket: false,
        timingGrade: grade,
        commentary: _runsCommentary(runs, batter.name, direction, lofted: false),
        ballLabel: _formatBallLabel(runs, extraType),
        batterId: batter.id,
        bowlerId: bowler.id,
        isFreeHitBall: isFreeHit,
        shotAngleDeg: direction.angleDeg + (_rng.nextDouble() * 14 - 7),
        shotDistanceNorm: runs == 4 ? 1.02 : (runs == 2 ? 0.72 : 0.52),
        shotLoftHeight: 0.05,
        shotType: shotType,
      );
    }

    // 4. PERFECT TIMING!
    if (shotType == ShotType.defend) {
      return BallEvent(
        delivery: delivery,
        runsOffBat: 1,
        extraRuns: extraRuns,
        extraType: extraType,
        isWicket: false,
        timingGrade: grade,
        commentary: 'Crisp push into the gap—effortless single for ${batter.name}.',
        ballLabel: _formatBallLabel(1, extraType),
        batterId: batter.id,
        bowlerId: bowler.id,
        isFreeHitBall: isFreeHit,
        shotAngleDeg: direction.angleDeg,
        shotDistanceNorm: 0.50,
        shotLoftHeight: 0.0,
        shotType: shotType,
      );
    }

    if (shotType == ShotType.lofted) {
      final sixChance =
          (0.76 + lineMatchBonus + (batterPower - 0.80) * 0.4).clamp(0.55, 0.95);
      final runs = _rng.nextDouble() < sixChance ? 6 : 4;
      return BallEvent(
        delivery: delivery,
        runsOffBat: runs,
        extraRuns: extraRuns,
        extraType: extraType,
        isWicket: false,
        timingGrade: grade,
        commentary: _runsCommentary(runs, batter.name, direction, lofted: true),
        ballLabel: _formatBallLabel(runs, extraType),
        batterId: batter.id,
        bowlerId: bowler.id,
        isFreeHitBall: isFreeHit,
        shotAngleDeg: direction.angleDeg + (_rng.nextDouble() * 8 - 4),
        shotDistanceNorm: runs == 6 ? 1.24 : 1.04,
        shotLoftHeight: runs == 6 ? 1.0 : 0.62,
        shotType: shotType,
      );
    }

    // Perfect + Grounded -> Racing boundary 4 (or rare 3)
    final fourChance = (0.82 + lineMatchBonus).clamp(0.65, 0.96);
    final runs = _rng.nextDouble() < fourChance ? 4 : 3;
    return BallEvent(
      delivery: delivery,
      runsOffBat: runs,
      extraRuns: extraRuns,
      extraType: extraType,
      isWicket: false,
      timingGrade: grade,
      commentary: _runsCommentary(runs, batter.name, direction, lofted: false),
      ballLabel: _formatBallLabel(runs, extraType),
      batterId: batter.id,
      bowlerId: bowler.id,
      isFreeHitBall: isFreeHit,
      shotAngleDeg: direction.angleDeg + (_rng.nextDouble() * 8 - 4),
      shotDistanceNorm: runs == 4 ? 1.04 : 0.86,
      shotLoftHeight: 0.06,
      shotType: shotType,
    );
  }

  double _lineCompatibility(double ballLine, ShotDirection direction) {
    final isOffBall = ballLine < -0.15;
    final isLegBall = ballLine > 0.15;
    final isOffShot = direction.angleDeg < -20;
    final isLegShot = direction.angleDeg > 20;

    if ((isOffBall && isOffShot) || (isLegBall && isLegShot)) return 0.10;
    if (direction == ShotDirection.straight && ballLine.abs() <= 0.35) return 0.10;
    if ((isOffBall && isLegShot) || (isLegBall && isOffShot)) return -0.09;
    return 0.0;
  }

  String _formatBallLabel(int runsOffBat, ExtraType extraType) {
    if (extraType == ExtraType.wide) {
      return runsOffBat == 0 ? 'WD' : 'WD+$runsOffBat';
    }
    if (extraType == ExtraType.noBall) {
      return runsOffBat == 0 ? 'NB' : 'NB+$runsOffBat';
    }
    return runsOffBat == 0 ? '•' : '$runsOffBat';
  }

  String _runsCommentary(
    int runs,
    String batterName,
    ShotDirection direction, {
    required bool lofted,
  }) {
    final zone = direction.label.toLowerCase();
    return switch (runs) {
      6 => 'MASSIVE SIX! $batterName launches a monster $zone into the stands!',
      4 => lofted
          ? 'BOUNCES OVER THE ROPE—FOUR! Cracking $zone by $batterName!'
          : 'CRACKING FOUR! Pierces the field through $zone like a bullet!',
      3 => 'Superb placement into the deep—they sprint back for THREE!',
      2 => 'Driven cleanly through $zone, comfortable two runs.',
      1 => 'Worked neatly into the gap for a single.',
      _ => 'Dot ball, tight fielding.',
    };
  }

  /// Applies a resolved [BallEvent] to an [InningsState], returning the updated immutable state.
  InningsState applyBallEvent(InningsState innings, BallEvent event) {
    if (innings.isComplete) return innings;

    final wasNewOverStart =
        innings.legalBalls > 0 &&
        innings.legalBalls % 6 == 0 &&
        innings.currentOverLabels.length >= 6;
    final updatedOverLabels = wasNewOverStart
        ? <String>[event.ballLabel]
        : <String>[...innings.currentOverLabels, event.ballLabel];

    final newRuns = innings.runs + event.totalRuns;
    final newExtras = innings.extras + event.extraRuns;
    final newLegalBalls = innings.legalBalls + (event.isLegalDelivery ? 1 : 0);

    // Update striker batting figures.
    final updatedBatters = [...innings.batterScores];
    final currentStriker = updatedBatters[innings.strikerIndex];
    final countsAsBallFaced = event.extraType != ExtraType.wide;
    final bowlerName = innings.currentBowler.player.name;

    String dismissalText = currentStriker.dismissalText;
    if (event.isWicket) {
      dismissalText = switch (event.dismissalType) {
        DismissalType.bowled => 'b $bowlerName',
        DismissalType.caught => 'c fielder b $bowlerName',
        DismissalType.lbw => 'lbw b $bowlerName',
        DismissalType.stumped => 'st keeper b $bowlerName',
        DismissalType.runOut => 'run out',
        null => 'out',
      };
    }

    updatedBatters[innings.strikerIndex] = currentStriker.copyWith(
      runs: currentStriker.runs + event.runsOffBat,
      balls: currentStriker.balls + (countsAsBallFaced ? 1 : 0),
      fours: currentStriker.fours + (event.isBoundaryFour ? 1 : 0),
      sixes: currentStriker.sixes + (event.isBoundarySix ? 1 : 0),
      isOut: event.isWicket && !innings.endlessPractice,
      dismissalText: event.isWicket && !innings.endlessPractice
          ? dismissalText
          : 'not out',
      hasBatted: true,
    );

    // Update bowler figures.
    final updatedBowlers = [...innings.bowlerFigures];
    final currentBowler = updatedBowlers[innings.currentBowlerIndex];
    final bowlerWicket =
        event.isWicket && event.dismissalType != DismissalType.runOut;
    updatedBowlers[innings.currentBowlerIndex] = currentBowler.copyWith(
      legalBalls: currentBowler.legalBalls + (event.isLegalDelivery ? 1 : 0),
      runsConceded: currentBowler.runsConceded + event.totalRuns,
      wickets: currentBowler.wickets + (bowlerWicket ? 1 : 0),
      dots: currentBowler.dots +
          (event.isLegalDelivery && event.totalRuns == 0 ? 1 : 0),
    );

    int newWickets = innings.wickets + (event.isWicket ? 1 : 0);
    int strikerIdx = innings.strikerIndex;
    int nonStrikerIdx = innings.nonStrikerIndex;
    int nextBatterIdx = innings.nextBatterIndex;

    // Bring in next batter on wicket (unless endlessPractice or all out).
    if (event.isWicket && !innings.endlessPractice) {
      if (newWickets < innings.maxWickets &&
          nextBatterIdx < updatedBatters.length) {
        strikerIdx = nextBatterIdx;
        updatedBatters[strikerIdx] =
            updatedBatters[strikerIdx].copyWith(hasBatted: true);
        nextBatterIdx++;
      }
    } else if (event.runsOffBat.isOdd) {
      // Rotate strike on odd runs off the bat.
      final tmp = strikerIdx;
      strikerIdx = nonStrikerIdx;
      nonStrikerIdx = tmp;
    }

    // Handle over completion (every 6 legal balls).
    int bowlerIdx = innings.currentBowlerIndex;
    final overJustCompleted =
        event.isLegalDelivery && newLegalBalls > 0 && newLegalBalls % 6 == 0;
    if (overJustCompleted) {
      // Swap ends at over change.
      final tmp = strikerIdx;
      strikerIdx = nonStrikerIdx;
      nonStrikerIdx = tmp;

      // Rotate bowler (never bowl consecutive overs).
      bowlerIdx = (bowlerIdx + 1) % updatedBowlers.length;
    }

    // Free Hit state tracking.
    final bool nextFreeHit;
    if (event.extraType == ExtraType.noBall) {
      nextFreeHit = true;
    } else if (event.extraType == ExtraType.wide) {
      nextFreeHit = innings.isFreeHitNext;
    } else {
      nextFreeHit = false;
    }

    // Check innings completion conditions.
    bool isComplete = false;
    if (!innings.endlessPractice) {
      final reachedTarget = innings.target != null && newRuns >= innings.target!;
      final allOut = newWickets >= innings.maxWickets;
      final oversFinished = newLegalBalls >= innings.totalBallsLimit;
      isComplete = reachedTarget || allOut || oversFinished;
    }

    return innings.copyWith(
      batterScores: updatedBatters,
      bowlerFigures: updatedBowlers,
      strikerIndex: strikerIdx,
      nonStrikerIndex: nonStrikerIdx,
      nextBatterIndex: nextBatterIdx,
      currentBowlerIndex: bowlerIdx,
      runs: newRuns,
      wickets: newWickets,
      legalBalls: newLegalBalls,
      extras: newExtras,
      isFreeHitNext: nextFreeHit,
      events: [...innings.events, event],
      currentOverLabels: updatedOverLabels,
      isComplete: isComplete,
    );
  }

  /// Generates a realistic Chase Challenge target for a 2-over chase.
  int generateChaseTarget({required Difficulty difficulty}) {
    return switch (difficulty) {
      Difficulty.easy => 18 + _rng.nextInt(7), // 18-24 off 12 balls
      Difficulty.medium => 24 + _rng.nextInt(8), // 24-31 off 12 balls
      Difficulty.hard => 30 + _rng.nextInt(9), // 30-38 off 12 balls
    };
  }

  /// Returns true when a wicket decision can be challenged with the 3rd Umpire.
  bool isReviewableWicket(BallEvent event) {
    if (!event.isWicket) return false;
    return event.dismissalType != DismissalType.bowled;
  }

  /// Returns true when a dot/missed ball on stump line looks close enough for a bowling LBW appeal review.
  bool isCloseLbwAppeal(BallEvent event) {
    if (event.isWicket || event.extraType != ExtraType.none) return false;
    return event.timingGrade == TimingGrade.miss &&
        event.delivery.line.abs() <= 0.34 &&
        event.delivery.length >= 0.42;
  }

  /// Runs a realistic 3rd Umpire (DRS) check producing 3 progressive broadcast checks and the final verdict.
  DrsReviewResult evaluateDrsReview({
    required BallEvent event,
    required bool originalOut,
    double? runOutMarginNorm,
  }) {
    // 1. RUN OUT REPLAY (Side-on Crease Camera)
    if (event.dismissalType == DismissalType.runOut ||
        runOutMarginNorm != null) {
      final margin = runOutMarginNorm ?? (originalOut ? -0.18 : 0.14);
      final isOut = margin < 0.0;
      final cm = (margin.abs() * 110).round().clamp(1, 95);
      return DrsReviewResult(
        type: DrsReviewType.runOut,
        originalOut: originalOut,
        outcome: isOut ? DrsOutcome.outConfirmed : DrsOutcome.notOutOverturned,
        headline: isOut ? 'OUT! RUN OUT' : 'SAFE! NOT OUT!',
        checks: [
          'STUMPS: Bails dislodged — checking side-on camera',
          'BAT POSITION: ${isOut ? 'Bat on/behind the line' : 'Bat grounded inside crease'}',
          'MARGIN: ${isOut ? '${cm}cm short of crease' : '${cm}cm safely inside'}',
        ],
        detail: isOut
            ? '3rd Umpire: No part of the bat crossed the popping crease in time.'
            : '3rd Umpire: Batter made their ground safely before the bails lit up!',
        batMarginNorm: margin,
      );
    }

    // 2. STUMPING REPLAY
    if (event.dismissalType == DismissalType.stumped) {
      final isSafe = _rng.nextDouble() < 0.32;
      final margin = isSafe ? 0.08 : -0.14;
      return DrsReviewResult(
        type: DrsReviewType.stumped,
        originalOut: originalOut,
        outcome: isSafe ? DrsOutcome.notOutOverturned : DrsOutcome.outConfirmed,
        headline: isSafe ? 'NOT OUT! STUMPING OVERTURNED' : 'OUT! STUMPED',
        checks: [
          'ULTRAEDGE: Flat line — no bat involved',
          'BACK FOOT: ${isSafe ? 'Heel grounded on the line' : 'Foot dragged outside crease'}',
          'BAILS: ${isSafe ? 'Safely back in time!' : 'Clearly out of ground'}',
        ],
        detail: isSafe
            ? '3rd Umpire: Foot slid back inside the crease before the bails came off.'
            : '3rd Umpire: Foot clearly in the air as the keeper broke the stumps.',
        batMarginNorm: margin,
      );
    }

    // 3. CAUGHT / ULTRAEDGE REVIEW
    if (event.dismissalType == DismissalType.caught) {
      final roll = _rng.nextDouble();
      final bool isOut;
      final bool hasSpike;
      if (roll < 0.30) {
        // Not out! No spike (or grassed catch)
        isOut = false;
        hasSpike = false;
      } else {
        isOut = true;
        hasSpike = true;
      }
      return DrsReviewResult(
        type: DrsReviewType.caught,
        originalOut: originalOut,
        outcome: isOut ? DrsOutcome.outConfirmed : DrsOutcome.notOutOverturned,
        headline: isOut ? 'OUT! SPIKE CONFIRMED' : 'NOT OUT! OVERTURNED',
        checks: [
          'DELIVERY: Fair delivery — no overstep',
          'ULTRAEDGE: ${hasSpike ? 'Clear spike as ball passes bat!' : 'Flat line — clear gap between bat & ball'}',
          'CATCH CHECK: ${isOut ? 'Fingers cleanly underneath the ball' : 'No edge — batter survives!'}',
        ],
        detail: isOut
            ? '3rd Umpire: UltraEdge confirms clear contact. On-field decision stands.'
            : '3rd Umpire: Daylight between bat and ball — please reverse your decision!',
        hasEdgeSpike: hasSpike,
      );
    }

    // 4. LBW / BALL TRACKING REVIEW (handles both batting reviews & bowling appeal reviews)
    final lineAbs = event.delivery.line.abs();
    final isPitchingInLine = lineAbs <= 0.33;
    final isImpactInLine = lineAbs <= 0.29;
    final roll = _rng.nextDouble();

    final bool hittingStumps;
    final DrsOutcome outcome;
    if (originalOut) {
      if (!isPitchingInLine || !isImpactInLine || roll < 0.32) {
        hittingStumps = false;
        outcome = DrsOutcome.notOutOverturned;
      } else if (roll < 0.48) {
        hittingStumps = true;
        outcome = DrsOutcome.umpiresCallOut;
      } else {
        hittingStumps = true;
        outcome = DrsOutcome.outConfirmed;
      }
    } else {
      // Bowling team reviewing a NOT OUT LBW appeal
      if (isPitchingInLine && isImpactInLine && roll < 0.36) {
        hittingStumps = true;
        outcome = DrsOutcome.notOutOverturned; // Flipping to OUT for bowling team!
      } else if (isPitchingInLine && roll < 0.56) {
        hittingStumps = true;
        outcome = DrsOutcome.umpiresCallNotOut;
      } else {
        hittingStumps = false;
        outcome = DrsOutcome.outConfirmed; // Actually means original NOT OUT stands (bad review)
      }
    }

    final bool finalIsOut = originalOut
        ? (outcome != DrsOutcome.notOutOverturned)
        : (outcome == DrsOutcome.notOutOverturned);

    final String headline;
    if (originalOut) {
      headline = switch (outcome) {
        DrsOutcome.notOutOverturned => 'NOT OUT! OVERTURNED',
        DrsOutcome.umpiresCallOut => 'UMPIRE\'S CALL — OUT',
        _ => 'OUT! THREE REDS',
      };
    } else {
      headline = switch (outcome) {
        DrsOutcome.notOutOverturned => 'OUT! THREE REDS!',
        DrsOutcome.umpiresCallNotOut => 'UMPIRE\'S CALL — NOT OUT',
        _ => 'NOT OUT — MISSING STUMPS',
      };
    }

    return DrsReviewResult(
      type: DrsReviewType.lbw,
      originalOut: originalOut,
      outcome: outcome,
      headline: headline,
      checks: [
        'PITCHING: ${isPitchingInLine ? 'IN LINE (GREEN)' : 'OUTSIDE LEG (RED)'}',
        'IMPACT: ${isImpactInLine ? 'IN LINE (GREEN)' : 'OUTSIDE (AMBER)'}',
        'WICKETS: ${hittingStumps ? (outcome == DrsOutcome.umpiresCallOut || outcome == DrsOutcome.umpiresCallNotOut ? 'UMPIRE\'S CALL' : 'HITTING STUMPS (RED)') : 'MISSING STUMPS (GREEN)'}',
      ],
      detail: finalIsOut
          ? '3rd Umpire: Ball Tracking shows ball hitting the stumps — OUT!'
          : '3rd Umpire: Not hitting cleanly — batter stays NOT OUT!',
      isBallHittingStumps: hittingStumps,
    );
  }
}
