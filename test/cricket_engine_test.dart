import 'dart:math';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/local_storage_service.dart';
import 'package:cricket_clash/domain/engine/cricket_engine.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/domain/models/teams_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('CricketEngine rules & physics', () {
    late CricketEngine engine;
    late CricketTeam pak;
    late CricketTeam ind;

    setUp(() {
      engine = CricketEngine(random: Random(42));
      pak = TeamsCatalog.byId('pak');
      ind = TeamsCatalog.byId('ind');
    });

    test('createInnings initializes batters and top 5 bowlers properly', () {
      final innings = engine.createInnings(
        battingTeam: pak,
        bowlingTeam: ind,
        maxOvers: 5,
        maxWickets: 7,
        isPlayerBatting: true,
      );

      expect(innings.runs, 0);
      expect(innings.wickets, 0);
      expect(innings.legalBalls, 0);
      expect(innings.oversText, '0.0');
      expect(innings.batterScores.length, 11);
      expect(innings.batterScores[0].hasBatted, isTrue);
      expect(innings.batterScores[1].hasBatted, isTrue);
      expect(innings.batterScores[2].hasBatted, isFalse);
      expect(innings.bowlerFigures.length, 5);
    });

    test('wide delivery awards 1 extra without counting as a legal ball or ball faced', () {
      final innings = engine.createInnings(
        battingTeam: pak,
        bowlingTeam: ind,
        maxOvers: 2,
        maxWickets: 5,
        isPlayerBatting: true,
      );

      const wideDelivery = DeliveryPlan(
        type: DeliveryType.fastStraight,
        line: 1.05,
        length: 0.55,
        speedKmh: 140,
        accuracy: 0.4,
        isWide: true,
      );

      final event = engine.resolvePlayerBatting(
        innings: innings,
        delivery: wideDelivery,
        direction: ShotDirection.straight,
        shotType: ShotType.grounded,
        timingOffset: null,
        difficulty: Difficulty.medium,
        pitch: PitchType.balanced,
      );

      expect(event.extraType, ExtraType.wide);
      expect(event.extraRuns, 1);
      expect(event.isLegalDelivery, isFalse);

      final next = engine.applyBallEvent(innings, event);
      expect(next.runs, 1);
      expect(next.extras, 1);
      expect(next.legalBalls, 0);
      expect(next.striker.balls, 0);
      expect(next.currentBowler.runsConceded, 1);
    });

    test('no-ball sets Free Hit and Free Hit protects against normal dismissals', () {
      final innings = engine.createInnings(
        battingTeam: pak,
        bowlingTeam: ind,
        maxOvers: 2,
        maxWickets: 5,
        isPlayerBatting: true,
      );

      const noBallDelivery = DeliveryPlan(
        type: DeliveryType.yorker,
        line: 0.0,
        length: 0.85,
        speedKmh: 145,
        accuracy: 0.9,
        isNoBall: true,
      );

      final nbEvent = engine.resolvePlayerBatting(
        innings: innings,
        delivery: noBallDelivery,
        direction: ShotDirection.straight,
        shotType: ShotType.lofted,
        timingOffset: null,
        difficulty: Difficulty.hard,
        pitch: PitchType.bowling,
      );

      expect(nbEvent.extraType, ExtraType.noBall);
      expect(nbEvent.isWicket, isFalse);

      final afterNb = engine.applyBallEvent(innings, nbEvent);
      expect(afterNb.isFreeHitNext, isTrue);
      expect(afterNb.legalBalls, 0);

      // Even a missed yorker on middle stump on a Free Hit cannot dismiss the batter.
      const freeHitYorker = DeliveryPlan(
        type: DeliveryType.yorker,
        line: 0.0,
        length: 0.85,
        speedKmh: 148,
        accuracy: 0.98,
      );

      final fhEvent = engine.resolvePlayerBatting(
        innings: afterNb,
        delivery: freeHitYorker,
        direction: ShotDirection.straight,
        shotType: ShotType.lofted,
        timingOffset: null,
        difficulty: Difficulty.hard,
        pitch: PitchType.bowling,
      );

      expect(fhEvent.isWicket, isFalse);
      final afterFh = engine.applyBallEvent(afterNb, fhEvent);
      expect(afterFh.isFreeHitNext, isFalse);
      expect(afterFh.legalBalls, 1);
    });

    test('strike rotates on odd runs and swaps + rotates bowler at over end', () {
      var innings = engine.createInnings(
        battingTeam: pak,
        bowlingTeam: ind,
        maxOvers: 2,
        maxWickets: 5,
        isPlayerBatting: true,
      );

      const legalDelivery = DeliveryPlan(
        type: DeliveryType.fastStraight,
        line: 0.0,
        length: 0.55,
        speedKmh: 138,
        accuracy: 0.7,
      );

      BallEvent singleEvent(InningsState st) => BallEvent(
            delivery: legalDelivery,
            runsOffBat: 1,
            extraRuns: 0,
            extraType: ExtraType.none,
            isWicket: false,
            timingGrade: TimingGrade.good,
            commentary: 'Single',
            ballLabel: '1',
            batterId: st.striker.player.id,
            bowlerId: st.currentBowler.player.id,
            isFreeHitBall: false,
          );

      final initialStriker = innings.strikerIndex;
      final initialNonStriker = innings.nonStrikerIndex;
      final initialBowler = innings.currentBowlerIndex;

      // Ball 1: single rotates strike
      innings = engine.applyBallEvent(innings, singleEvent(innings));
      expect(innings.strikerIndex, initialNonStriker);
      expect(innings.nonStrikerIndex, initialStriker);

      // Complete over (5 more dot balls)
      for (int i = 0; i < 5; i++) {
        final dot = BallEvent(
          delivery: legalDelivery,
          runsOffBat: 0,
          extraRuns: 0,
          extraType: ExtraType.none,
          isWicket: false,
          timingGrade: TimingGrade.good,
          commentary: 'Dot',
          ballLabel: '•',
          batterId: innings.striker.player.id,
          bowlerId: innings.currentBowler.player.id,
          isFreeHitBall: false,
        );
        innings = engine.applyBallEvent(innings, dot);
      }

      expect(innings.legalBalls, 6);
      expect(innings.oversText, '1.0');
      // At over end, ends swap back and bowler rotates
      expect(innings.strikerIndex, initialStriker);
      expect(innings.currentBowlerIndex, isNot(initialBowler));
    });

    test('chasing innings completes immediately when target is reached', () {
      var innings = engine.createInnings(
        battingTeam: pak,
        bowlingTeam: ind,
        maxOvers: 2,
        maxWickets: 5,
        isPlayerBatting: true,
        target: 6,
      );

      const delivery = DeliveryPlan(
        type: DeliveryType.fastStraight,
        line: 0.0,
        length: 0.55,
        speedKmh: 135,
        accuracy: 0.5,
      );

      final sixEvent = BallEvent(
        delivery: delivery,
        runsOffBat: 6,
        extraRuns: 0,
        extraType: ExtraType.none,
        isWicket: false,
        timingGrade: TimingGrade.perfect,
        commentary: 'Six!',
        ballLabel: '6',
        batterId: innings.striker.player.id,
        bowlerId: innings.currentBowler.player.id,
        isFreeHitBall: false,
        shotAngleDeg: 0,
        shotDistanceNorm: 1.2,
        shotLoftHeight: 1.0,
      );

      innings = engine.applyBallEvent(innings, sixEvent);
      expect(innings.runs, 6);
      expect(innings.isComplete, isTrue);
      expect(innings.runsNeeded, 0);
    });

    test('player bowling meter triggers No-Ball on overstep >= 0.93', () {
      final bowler = pak.roster.last;
      final nbPlan = engine.buildPlayerDelivery(
        type: DeliveryType.yorker,
        targetLine: 0.0,
        targetLength: 0.85,
        meterValue: 0.96,
        bowler: bowler,
        pitch: PitchType.balanced,
      );
      expect(nbPlan.isNoBall, isTrue);

      final goodPlan = engine.buildPlayerDelivery(
        type: DeliveryType.yorker,
        targetLine: 0.0,
        targetLength: 0.85,
        meterValue: 0.50,
        bowler: bowler,
        pitch: PitchType.balanced,
      );
      expect(goodPlan.isNoBall, isFalse);
      expect(goodPlan.isWide, isFalse);
      expect(goodPlan.accuracy, greaterThan(0.8));
    });
  });

  group('Offline CareerRepository persistence', () {
    test('saves, reloads, and resets career stats and settings offline', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = LocalStorageService();
      final repo = CareerRepository(storage: storage);
      await repo.load();

      expect(repo.stats.matchesPlayed, 0);

      await repo.recordMatchResult(
        record: const MatchRecord(
          timestampIso: '2026-12-27T14:00:00Z',
          playerTeamShort: 'PAK',
          opponentTeamShort: 'IND',
          playerScore: '52/2',
          opponentScore: '48/4',
          resultSummary: 'PAK WON! • Won by 4 runs',
          didPlayerWin: true,
          formatLabel: '5 Overs',
          modeLabel: 'Quick Match',
        ),
        playerRuns: 52,
        playerFours: 4,
        playerSixes: 3,
        playerWicketsTaken: 4,
        highestBatterScore: 28,
        isTie: false,
      );

      await repo.updateSettings(
        repo.settings.copyWith(
          hapticsEnabled: false,
          defaultDifficulty: Difficulty.hard,
        ),
      );

      // Re-instantiate repository from scratch to prove offline persistence
      final reloadedRepo = CareerRepository(storage: storage);
      await reloadedRepo.load();
      expect(reloadedRepo.stats.matchesPlayed, 1);
      expect(reloadedRepo.stats.matchesWon, 1);
      expect(reloadedRepo.stats.totalRuns, 52);
      expect(reloadedRepo.stats.totalSixes, 3);
      expect(reloadedRepo.stats.recentMatches.length, 1);
      expect(reloadedRepo.settings.hapticsEnabled, isFalse);
      expect(reloadedRepo.settings.defaultDifficulty, Difficulty.hard);

      await reloadedRepo.resetStats();
      expect(reloadedRepo.stats.matchesPlayed, 0);
    });
  });

  group('Third Umpire (DRS) Review Engine', () {
    late CricketEngine engine;

    setUp(() {
      engine = CricketEngine(random: Random(7));
    });

    test('isReviewableWicket excludes clean bowled and includes LBW, Caught, Run Out, Stumped', () {
      const delivery = DeliveryPlan(
        type: DeliveryType.fastStraight,
        line: 0.0,
        length: 0.65,
        speedKmh: 140,
        accuracy: 0.8,
      );

      BallEvent makeWicket(DismissalType type) => BallEvent(
            delivery: delivery,
            runsOffBat: 0,
            extraRuns: 0,
            extraType: ExtraType.none,
            isWicket: true,
            dismissalType: type,
            timingGrade: TimingGrade.miss,
            commentary: 'out',
            ballLabel: 'W',
            batterId: 'b1',
            bowlerId: 'bw1',
            isFreeHitBall: false,
          );

      expect(engine.isReviewableWicket(makeWicket(DismissalType.bowled)), isFalse);
      expect(engine.isReviewableWicket(makeWicket(DismissalType.lbw)), isTrue);
      expect(engine.isReviewableWicket(makeWicket(DismissalType.caught)), isTrue);
      expect(engine.isReviewableWicket(makeWicket(DismissalType.runOut)), isTrue);
      expect(engine.isReviewableWicket(makeWicket(DismissalType.stumped)), isTrue);
    });

    test('evaluateDrsReview returns accurate Run Out margin verdict', () {
      const delivery = DeliveryPlan(
        type: DeliveryType.fastStraight,
        line: 0.1,
        length: 0.55,
        speedKmh: 138,
        accuracy: 0.7,
      );
      const runOutEvent = BallEvent(
        delivery: delivery,
        runsOffBat: 1,
        extraRuns: 0,
        extraType: ExtraType.none,
        isWicket: true,
        dismissalType: DismissalType.runOut,
        timingGrade: TimingGrade.good,
        commentary: 'Run out!',
        ballLabel: 'W',
        batterId: 'b1',
        bowlerId: 'bw1',
        isFreeHitBall: false,
      );

      final safeResult = engine.evaluateDrsReview(
        event: runOutEvent,
        originalOut: true,
        runOutMarginNorm: 0.12,
      );
      expect(safeResult.type, DrsReviewType.runOut);
      expect(safeResult.outcome, DrsOutcome.notOutOverturned);
      expect(safeResult.checks.length, 3);

      final outResult = engine.evaluateDrsReview(
        event: runOutEvent,
        originalOut: true,
        runOutMarginNorm: -0.15,
      );
      expect(outResult.outcome, DrsOutcome.outConfirmed);
    });

    test('evaluateDrsReview generates 3 progressive checks for LBW and Caught UltraEdge', () {
      const delivery = DeliveryPlan(
        type: DeliveryType.yorker,
        line: 0.05,
        length: 0.75,
        speedKmh: 142,
        accuracy: 0.85,
      );
      const lbwEvent = BallEvent(
        delivery: delivery,
        runsOffBat: 0,
        extraRuns: 0,
        extraType: ExtraType.none,
        isWicket: true,
        dismissalType: DismissalType.lbw,
        timingGrade: TimingGrade.miss,
        commentary: 'LBW!',
        ballLabel: 'W',
        batterId: 'b1',
        bowlerId: 'bw1',
        isFreeHitBall: false,
      );
      const caughtEvent = BallEvent(
        delivery: delivery,
        runsOffBat: 0,
        extraRuns: 0,
        extraType: ExtraType.none,
        isWicket: true,
        dismissalType: DismissalType.caught,
        timingGrade: TimingGrade.early,
        commentary: 'Caught!',
        ballLabel: 'W',
        batterId: 'b1',
        bowlerId: 'bw1',
        isFreeHitBall: false,
      );

      final lbwDrs = engine.evaluateDrsReview(event: lbwEvent, originalOut: true);
      expect(lbwDrs.type, DrsReviewType.lbw);
      expect(lbwDrs.checks.length, 3);

      final caughtDrs = engine.evaluateDrsReview(event: caughtEvent, originalOut: true);
      expect(caughtDrs.type, DrsReviewType.caught);
      expect(caughtDrs.checks.length, 3);
    });
  });
}
