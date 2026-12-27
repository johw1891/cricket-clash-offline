import 'package:flutter/foundation.dart';

/// Match format options available offline.
enum MatchFormat {
  blitz2(
    label: '2 Overs',
    subtitle: 'Quick Blitz',
    overs: 2,
    maxWickets: 5,
  ),
  super5(
    label: '5 Overs',
    subtitle: 'Super T5',
    overs: 5,
    maxWickets: 7,
  ),
  clash10(
    label: '10 Overs',
    subtitle: 'T10 Clash',
    overs: 10,
    maxWickets: 10,
  );

  const MatchFormat({
    required this.label,
    required this.subtitle,
    required this.overs,
    required this.maxWickets,
  });

  final String label;
  final String subtitle;
  final int overs;
  final int maxWickets;
}

/// Game modes available from the main menu.
enum GameMode {
  quickMatch(label: 'Quick Match', description: 'Full 2-innings match with toss'),
  chaseChallenge(
    label: 'Chase Challenge',
    description: 'Chase down a thrilling target in 2 overs',
  ),
  netPractice(
    label: 'Net Practice',
    description: 'Endless batting practice to master timing',
  );

  const GameMode({required this.label, required this.description});

  final String label;
  final String description;
}

/// AI difficulty level.
enum Difficulty {
  easy(label: 'Street', subtitle: 'Forgiving timing window', aiSkill: 0.38, timingBonus: 0.06),
  medium(label: 'Club', subtitle: 'Balanced competitive play', aiSkill: 0.62, timingBonus: 0.0),
  hard(label: 'Pro', subtitle: 'Tight timing & sharp AI', aiSkill: 0.84, timingBonus: -0.035);

  const Difficulty({
    required this.label,
    required this.subtitle,
    required this.aiSkill,
    required this.timingBonus,
  });

  final String label;
  final String subtitle;
  final double aiSkill;
  final double timingBonus;
}

/// Pitch surface characteristics.
enum PitchType {
  batting(
    label: 'Batting Paradise',
    subtitle: 'True bounce, fast outfield',
    battingBoost: 0.10,
    spinBoost: -0.05,
    seamBoost: -0.05,
  ),
  balanced(
    label: 'Balanced Turf',
    subtitle: 'Fair contest for bat & ball',
    battingBoost: 0.0,
    spinBoost: 0.0,
    seamBoost: 0.0,
  ),
  bowling(
    label: 'Green Seamer',
    subtitle: 'Extra seam, swing & turn',
    battingBoost: -0.08,
    spinBoost: 0.08,
    seamBoost: 0.10,
  );

  const PitchType({
    required this.label,
    required this.subtitle,
    required this.battingBoost,
    required this.spinBoost,
    required this.seamBoost,
  });

  final String label;
  final String subtitle;
  final double battingBoost;
  final double spinBoost;
  final double seamBoost;
}

/// Shot aggression type selected by the batter.
enum ShotType {
  defend(label: 'DEFEND', riskFactor: 0.15, powerMultiplier: 0.35),
  grounded(label: 'GROUND', riskFactor: 0.42, powerMultiplier: 0.82),
  lofted(label: 'LOFT', riskFactor: 0.78, powerMultiplier: 1.24);

  const ShotType({
    required this.label,
    required this.riskFactor,
    required this.powerMultiplier,
  });

  final String label;
  final double riskFactor;
  final double powerMultiplier;
}

/// 6 intuitive batting shot directions around the stadium.
/// Angle is in degrees where 0 = straight down the ground (towards bowler),
/// negative = off-side (left on screen for RHB), positive = leg-side (right on screen).
enum ShotDirection {
  thirdMan(label: 'Cut / Late', shortLabel: 'CUT', angleDeg: -118),
  cover(label: 'Cover Drive', shortLabel: 'COVER', angleDeg: -48),
  straight(label: 'Straight', shortLabel: 'STRAIGHT', angleDeg: 0),
  midWicket(label: 'Mid-Wicket', shortLabel: 'MID-WKT', angleDeg: 46),
  squareLeg(label: 'Pull / Sweep', shortLabel: 'PULL', angleDeg: 95),
  fineLeg(label: 'Fine Leg', shortLabel: 'FINE', angleDeg: 132);

  const ShotDirection({
    required this.label,
    required this.shortLabel,
    required this.angleDeg,
  });

  final String label;
  final String shortLabel;
  final double angleDeg;
}

/// Delivery types available when bowling (both player & AI).
enum DeliveryType {
  fastStraight(
    label: 'Fast',
    shortLabel: 'FAST',
    minKmh: 134,
    maxKmh: 148,
    swing: 0.0,
    isSpin: false,
    defaultLength: 0.55,
  ),
  yorker(
    label: 'Yorker',
    shortLabel: 'YORKER',
    minKmh: 138,
    maxKmh: 151,
    swing: 0.06,
    isSpin: false,
    defaultLength: 0.86,
  ),
  bouncer(
    label: 'Bouncer',
    shortLabel: 'BOUNCE',
    minKmh: 136,
    maxKmh: 149,
    swing: -0.04,
    isSpin: false,
    defaultLength: 0.25,
  ),
  outswinger(
    label: 'Outswing',
    shortLabel: 'OUT-SW',
    minKmh: 128,
    maxKmh: 141,
    swing: -0.22,
    isSpin: false,
    defaultLength: 0.62,
  ),
  inswinger(
    label: 'Inswing',
    shortLabel: 'IN-SW',
    minKmh: 128,
    maxKmh: 141,
    swing: 0.22,
    isSpin: false,
    defaultLength: 0.65,
  ),
  offSpin(
    label: 'Off-Spin',
    shortLabel: 'OFF-SP',
    minKmh: 82,
    maxKmh: 94,
    swing: 0.26,
    isSpin: true,
    defaultLength: 0.60,
  ),
  legSpin(
    label: 'Leg-Spin',
    shortLabel: 'LEG-SP',
    minKmh: 78,
    maxKmh: 91,
    swing: -0.28,
    isSpin: true,
    defaultLength: 0.58,
  ),
  slowerBall(
    label: 'Slower',
    shortLabel: 'SLOWER',
    minKmh: 108,
    maxKmh: 120,
    swing: 0.08,
    isSpin: false,
    defaultLength: 0.66,
  );

  const DeliveryType({
    required this.label,
    required this.shortLabel,
    required this.minKmh,
    required this.maxKmh,
    required this.swing,
    required this.isSpin,
    required this.defaultLength,
  });

  final String label;
  final String shortLabel;
  final int minKmh;
  final int maxKmh;
  final double swing;
  final bool isSpin;
  final double defaultLength;
}

/// Horizontal line on the pitch (-1.0 wide off, 0.0 middle stump, +1.0 wide leg).
enum PitchLine {
  off(label: 'OFF', value: -0.45),
  middle(label: 'MID', value: 0.0),
  leg(label: 'LEG', value: 0.45);

  const PitchLine({required this.label, required this.value});
  final String label;
  final double value;
}

/// Pitch length zone (0.0 very short -> 1.0 full toss/yorker).
enum PitchLength {
  short(label: 'SHORT', value: 0.26),
  good(label: 'GOOD', value: 0.58),
  yorker(label: 'FULL', value: 0.85);

  const PitchLength({required this.label, required this.value});
  final String label;
  final double value;
}

enum TimingGrade {
  early('EARLY'),
  good('GOOD'),
  perfect('PERFECT!'),
  late('LATE'),
  miss('MISSED');

  const TimingGrade(this.label);
  final String label;
}

enum DismissalType {
  bowled('b'),
  caught('c'),
  lbw('lbw'),
  stumped('st'),
  runOut('run out');

  const DismissalType(this.shortText);
  final String shortText;
}

enum ExtraType {
  none,
  wide,
  noBall,
}

enum DrsReviewType {
  lbw('BALL TRACKING'),
  caught('ULTRAEDGE'),
  runOut('RUN OUT REPLAY'),
  stumped('STUMPING REPLAY');

  const DrsReviewType(this.techLabel);
  final String techLabel;
}

enum DrsOutcome {
  notOutOverturned('NOT OUT!'),
  outConfirmed('OUT!'),
  umpiresCallOut('UMPIRE\'S CALL — OUT'),
  umpiresCallNotOut('UMPIRE\'S CALL — NOT OUT');

  const DrsOutcome(this.label);
  final String label;

  bool get isOut =>
      this == DrsOutcome.outConfirmed || this == DrsOutcome.umpiresCallOut;

  bool get losesReview => this == DrsOutcome.outConfirmed;
}

@immutable
class DrsReviewResult {
  const DrsReviewResult({
    required this.type,
    required this.originalOut,
    required this.outcome,
    required this.headline,
    required this.checks,
    required this.detail,
    this.isBallHittingStumps = false,
    this.hasEdgeSpike = false,
    this.batMarginNorm = 0.0,
  });

  final DrsReviewType type;
  final bool originalOut;
  final DrsOutcome outcome;
  final String headline;
  final List<String> checks; // 3 progressive TV replay checks
  final String detail;
  final bool isBallHittingStumps;
  final bool hasEdgeSpike;
  /// Negative = short of crease (OUT), Positive = safely inside crease (NOT OUT).
  final double batMarginNorm;
}

enum PlayerRole { batter, allRounder, bowler, keeper }

@immutable
class CricketPlayer {
  const CricketPlayer({
    required this.id,
    required this.name,
    required this.role,
    required this.battingSkill,
    required this.bowlingSkill,
    this.isSpinner = false,
  });

  final String id;
  final String name;
  final PlayerRole role;
  final int battingSkill; // 1-100
  final int bowlingSkill; // 1-100
  final bool isSpinner;
}

@immutable
class CricketTeam {
  const CricketTeam({
    required this.id,
    required this.name,
    required this.shortName,
    required this.primaryColorHex,
    required this.accentColorHex,
    required this.emblem,
    required this.roster,
  });

  final String id;
  final String name;
  final String shortName;
  final int primaryColorHex;
  final int accentColorHex;
  final String emblem;
  final List<CricketPlayer> roster;

  int get battingRating {
    final top7 = roster.take(7).map((p) => p.battingSkill);
    return (top7.reduce((a, b) => a + b) / top7.length).round();
  }

  int get bowlingRating {
    final bowlers = [...roster]..sort((a, b) => b.bowlingSkill.compareTo(a.bowlingSkill));
    final top5 = bowlers.take(5).map((p) => p.bowlingSkill);
    return (top5.reduce((a, b) => a + b) / top5.length).round();
  }
}

/// Represents a planned delivery before contact.
@immutable
class DeliveryPlan {
  const DeliveryPlan({
    required this.type,
    required this.line,
    required this.length,
    required this.speedKmh,
    required this.accuracy,
    this.isWide = false,
    this.isNoBall = false,
  });

  final DeliveryType type;
  final double line; // -1.2 .. 1.2 (stumps are roughly -0.25 .. 0.25)
  final double length; // 0.15 (very short) .. 0.95 (full toss)
  final int speedKmh;
  final double accuracy; // 0.0 .. 1.0
  final bool isWide;
  final bool isNoBall;
}

/// Complete outcome of a single ball bowled.
@immutable
class BallEvent {
  const BallEvent({
    required this.delivery,
    required this.runsOffBat,
    required this.extraRuns,
    required this.extraType,
    required this.isWicket,
    required this.timingGrade,
    required this.commentary,
    required this.ballLabel,
    required this.batterId,
    required this.bowlerId,
    required this.isFreeHitBall,
    this.dismissalType,
    this.shotAngleDeg,
    this.shotDistanceNorm = 0.0,
    this.shotLoftHeight = 0.0,
    this.shotType,
  });

  final DeliveryPlan delivery;
  final int runsOffBat;
  final int extraRuns;
  final ExtraType extraType;
  final bool isWicket;
  final DismissalType? dismissalType;
  final TimingGrade timingGrade;
  final String commentary;
  final String ballLabel; // e.g., '0', '1', '4', '6', 'W', 'WD', 'NB+4'
  final String batterId;
  final String bowlerId;
  final bool isFreeHitBall;
  final double? shotAngleDeg;
  final double shotDistanceNorm; // 0.0 (at crease) .. 1.0 (boundary) .. 1.22 (six)
  final double shotLoftHeight; // 0.0 (ground) .. 1.0 (towering six)
  final ShotType? shotType;

  int get totalRuns => runsOffBat + extraRuns;
  bool get isLegalDelivery => extraType == ExtraType.none;
  bool get isBoundaryFour => runsOffBat == 4;
  bool get isBoundarySix => runsOffBat == 6;

  BallEvent copyWith({
    int? runsOffBat,
    int? extraRuns,
    ExtraType? extraType,
    bool? isWicket,
    DismissalType? dismissalType,
    bool clearDismissal = false,
    String? commentary,
    String? ballLabel,
  }) {
    return BallEvent(
      delivery: delivery,
      runsOffBat: runsOffBat ?? this.runsOffBat,
      extraRuns: extraRuns ?? this.extraRuns,
      extraType: extraType ?? this.extraType,
      isWicket: isWicket ?? this.isWicket,
      dismissalType: clearDismissal ? null : (dismissalType ?? this.dismissalType),
      timingGrade: timingGrade,
      commentary: commentary ?? this.commentary,
      ballLabel: ballLabel ?? this.ballLabel,
      batterId: batterId,
      bowlerId: bowlerId,
      isFreeHitBall: isFreeHitBall,
      shotAngleDeg: shotAngleDeg,
      shotDistanceNorm: shotDistanceNorm,
      shotLoftHeight: shotLoftHeight,
      shotType: shotType,
    );
  }
}

@immutable
class BatterScore {
  const BatterScore({
    required this.player,
    this.runs = 0,
    this.balls = 0,
    this.fours = 0,
    this.sixes = 0,
    this.isOut = false,
    this.dismissalText = 'not out',
    this.hasBatted = false,
  });

  final CricketPlayer player;
  final int runs;
  final int balls;
  final int fours;
  final int sixes;
  final bool isOut;
  final String dismissalText;
  final bool hasBatted;

  double get strikeRate => balls == 0 ? 0.0 : (runs * 100.0) / balls;

  BatterScore copyWith({
    int? runs,
    int? balls,
    int? fours,
    int? sixes,
    bool? isOut,
    String? dismissalText,
    bool? hasBatted,
  }) {
    return BatterScore(
      player: player,
      runs: runs ?? this.runs,
      balls: balls ?? this.balls,
      fours: fours ?? this.fours,
      sixes: sixes ?? this.sixes,
      isOut: isOut ?? this.isOut,
      dismissalText: dismissalText ?? this.dismissalText,
      hasBatted: hasBatted ?? this.hasBatted,
    );
  }
}

@immutable
class BowlerFigures {
  const BowlerFigures({
    required this.player,
    this.legalBalls = 0,
    this.runsConceded = 0,
    this.wickets = 0,
    this.dots = 0,
  });

  final CricketPlayer player;
  final int legalBalls;
  final int runsConceded;
  final int wickets;
  final int dots;

  String get oversText => '${legalBalls ~/ 6}.${legalBalls % 6}';
  double get economy => legalBalls == 0 ? 0.0 : (runsConceded * 6.0) / legalBalls;

  BowlerFigures copyWith({
    int? legalBalls,
    int? runsConceded,
    int? wickets,
    int? dots,
  }) {
    return BowlerFigures(
      player: player,
      legalBalls: legalBalls ?? this.legalBalls,
      runsConceded: runsConceded ?? this.runsConceded,
      wickets: wickets ?? this.wickets,
      dots: dots ?? this.dots,
    );
  }
}

@immutable
class InningsState {
  const InningsState({
    required this.battingTeam,
    required this.bowlingTeam,
    required this.maxOvers,
    required this.maxWickets,
    required this.isPlayerBatting,
    required this.batterScores,
    required this.bowlerFigures,
    required this.strikerIndex,
    required this.nonStrikerIndex,
    required this.nextBatterIndex,
    required this.currentBowlerIndex,
    this.runs = 0,
    this.wickets = 0,
    this.legalBalls = 0,
    this.extras = 0,
    this.target,
    this.isFreeHitNext = false,
    this.events = const [],
    this.currentOverLabels = const [],
    this.isComplete = false,
    this.endlessPractice = false,
  });

  final CricketTeam battingTeam;
  final CricketTeam bowlingTeam;
  final int maxOvers;
  final int maxWickets;
  final bool isPlayerBatting;
  final List<BatterScore> batterScores;
  final List<BowlerFigures> bowlerFigures;
  final int strikerIndex;
  final int nonStrikerIndex;
  final int nextBatterIndex;
  final int currentBowlerIndex;
  final int runs;
  final int wickets;
  final int legalBalls;
  final int extras;
  final int? target;
  final bool isFreeHitNext;
  final List<BallEvent> events;
  final List<String> currentOverLabels;
  final bool isComplete;
  final bool endlessPractice;

  int get totalBallsLimit => maxOvers * 6;
  int get ballsRemaining => (totalBallsLimit - legalBalls).clamp(0, totalBallsLimit);
  String get oversText => '${legalBalls ~/ 6}.${legalBalls % 6}';
  double get runRate => legalBalls == 0 ? 0.0 : (runs * 6.0) / legalBalls;

  int? get runsNeeded => target == null ? null : (target! - runs).clamp(0, 9999);
  double? get requiredRunRate {
    if (target == null || ballsRemaining == 0) return null;
    final needed = runsNeeded ?? 0;
    return (needed * 6.0) / ballsRemaining;
  }

  BatterScore get striker => batterScores[strikerIndex];
  BatterScore get nonStriker => batterScores[nonStrikerIndex];
  BowlerFigures get currentBowler => bowlerFigures[currentBowlerIndex];

  int get totalFours => events.where((e) => e.isBoundaryFour).length;
  int get totalSixes => events.where((e) => e.isBoundarySix).length;

  InningsState copyWith({
    List<BatterScore>? batterScores,
    List<BowlerFigures>? bowlerFigures,
    int? strikerIndex,
    int? nonStrikerIndex,
    int? nextBatterIndex,
    int? currentBowlerIndex,
    int? runs,
    int? wickets,
    int? legalBalls,
    int? extras,
    int? target,
    bool? isFreeHitNext,
    List<BallEvent>? events,
    List<String>? currentOverLabels,
    bool? isComplete,
  }) {
    return InningsState(
      battingTeam: battingTeam,
      bowlingTeam: bowlingTeam,
      maxOvers: maxOvers,
      maxWickets: maxWickets,
      isPlayerBatting: isPlayerBatting,
      batterScores: batterScores ?? this.batterScores,
      bowlerFigures: bowlerFigures ?? this.bowlerFigures,
      strikerIndex: strikerIndex ?? this.strikerIndex,
      nonStrikerIndex: nonStrikerIndex ?? this.nonStrikerIndex,
      nextBatterIndex: nextBatterIndex ?? this.nextBatterIndex,
      currentBowlerIndex: currentBowlerIndex ?? this.currentBowlerIndex,
      runs: runs ?? this.runs,
      wickets: wickets ?? this.wickets,
      legalBalls: legalBalls ?? this.legalBalls,
      extras: extras ?? this.extras,
      target: target ?? this.target,
      isFreeHitNext: isFreeHitNext ?? this.isFreeHitNext,
      events: events ?? this.events,
      currentOverLabels: currentOverLabels ?? this.currentOverLabels,
      isComplete: isComplete ?? this.isComplete,
      endlessPractice: endlessPractice,
    );
  }
}

@immutable
class MatchRecord {
  const MatchRecord({
    required this.timestampIso,
    required this.playerTeamShort,
    required this.opponentTeamShort,
    required this.playerScore,
    required this.opponentScore,
    required this.resultSummary,
    required this.didPlayerWin,
    required this.formatLabel,
    required this.modeLabel,
  });

  final String timestampIso;
  final String playerTeamShort;
  final String opponentTeamShort;
  final String playerScore;
  final String opponentScore;
  final String resultSummary;
  final bool didPlayerWin;
  final String formatLabel;
  final String modeLabel;

  Map<String, dynamic> toJson() => {
        'timestampIso': timestampIso,
        'playerTeamShort': playerTeamShort,
        'opponentTeamShort': opponentTeamShort,
        'playerScore': playerScore,
        'opponentScore': opponentScore,
        'resultSummary': resultSummary,
        'didPlayerWin': didPlayerWin,
        'formatLabel': formatLabel,
        'modeLabel': modeLabel,
      };

  factory MatchRecord.fromJson(Map<String, dynamic> json) => MatchRecord(
        timestampIso: json['timestampIso'] as String? ?? '',
        playerTeamShort: json['playerTeamShort'] as String? ?? 'YOU',
        opponentTeamShort: json['opponentTeamShort'] as String? ?? 'CPU',
        playerScore: json['playerScore'] as String? ?? '0/0',
        opponentScore: json['opponentScore'] as String? ?? '0/0',
        resultSummary: json['resultSummary'] as String? ?? '',
        didPlayerWin: json['didPlayerWin'] as bool? ?? false,
        formatLabel: json['formatLabel'] as String? ?? '5 Overs',
        modeLabel: json['modeLabel'] as String? ?? 'Quick Match',
      );
}

@immutable
class CareerStats {
  const CareerStats({
    this.matchesPlayed = 0,
    this.matchesWon = 0,
    this.matchesLost = 0,
    this.matchesTied = 0,
    this.totalRuns = 0,
    this.totalFours = 0,
    this.totalSixes = 0,
    this.totalWicketsTaken = 0,
    this.highestTeamScore = 0,
    this.highestIndividualScore = 0,
    this.bestPracticeStreak = 0,
    this.recentMatches = const [],
  });

  final int matchesPlayed;
  final int matchesWon;
  final int matchesLost;
  final int matchesTied;
  final int totalRuns;
  final int totalFours;
  final int totalSixes;
  final int totalWicketsTaken;
  final int highestTeamScore;
  final int highestIndividualScore;
  final int bestPracticeStreak;
  final List<MatchRecord> recentMatches;

  double get winRate => matchesPlayed == 0 ? 0.0 : (matchesWon * 100.0) / matchesPlayed;

  CareerStats copyWith({
    int? matchesPlayed,
    int? matchesWon,
    int? matchesLost,
    int? matchesTied,
    int? totalRuns,
    int? totalFours,
    int? totalSixes,
    int? totalWicketsTaken,
    int? highestTeamScore,
    int? highestIndividualScore,
    int? bestPracticeStreak,
    List<MatchRecord>? recentMatches,
  }) {
    return CareerStats(
      matchesPlayed: matchesPlayed ?? this.matchesPlayed,
      matchesWon: matchesWon ?? this.matchesWon,
      matchesLost: matchesLost ?? this.matchesLost,
      matchesTied: matchesTied ?? this.matchesTied,
      totalRuns: totalRuns ?? this.totalRuns,
      totalFours: totalFours ?? this.totalFours,
      totalSixes: totalSixes ?? this.totalSixes,
      totalWicketsTaken: totalWicketsTaken ?? this.totalWicketsTaken,
      highestTeamScore: highestTeamScore ?? this.highestTeamScore,
      highestIndividualScore: highestIndividualScore ?? this.highestIndividualScore,
      bestPracticeStreak: bestPracticeStreak ?? this.bestPracticeStreak,
      recentMatches: recentMatches ?? this.recentMatches,
    );
  }

  Map<String, dynamic> toJson() => {
        'matchesPlayed': matchesPlayed,
        'matchesWon': matchesWon,
        'matchesLost': matchesLost,
        'matchesTied': matchesTied,
        'totalRuns': totalRuns,
        'totalFours': totalFours,
        'totalSixes': totalSixes,
        'totalWicketsTaken': totalWicketsTaken,
        'highestTeamScore': highestTeamScore,
        'highestIndividualScore': highestIndividualScore,
        'bestPracticeStreak': bestPracticeStreak,
        'recentMatches': recentMatches.map((r) => r.toJson()).toList(),
      };

  factory CareerStats.fromJson(Map<String, dynamic> json) => CareerStats(
        matchesPlayed: json['matchesPlayed'] as int? ?? 0,
        matchesWon: json['matchesWon'] as int? ?? 0,
        matchesLost: json['matchesLost'] as int? ?? 0,
        matchesTied: json['matchesTied'] as int? ?? 0,
        totalRuns: json['totalRuns'] as int? ?? 0,
        totalFours: json['totalFours'] as int? ?? 0,
        totalSixes: json['totalSixes'] as int? ?? 0,
        totalWicketsTaken: json['totalWicketsTaken'] as int? ?? 0,
        highestTeamScore: json['highestTeamScore'] as int? ?? 0,
        highestIndividualScore: json['highestIndividualScore'] as int? ?? 0,
        bestPracticeStreak: json['bestPracticeStreak'] as int? ?? 0,
        recentMatches: (json['recentMatches'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(MatchRecord.fromJson)
            .toList(),
      );
}

@immutable
class GameSettings {
  const GameSettings({
    this.hapticsEnabled = true,
    this.commentaryEnabled = true,
    this.defaultDifficulty = Difficulty.medium,
    this.defaultPitch = PitchType.balanced,
    this.defaultFormat = MatchFormat.super5,
  });

  final bool hapticsEnabled;
  final bool commentaryEnabled;
  final Difficulty defaultDifficulty;
  final PitchType defaultPitch;
  final MatchFormat defaultFormat;

  GameSettings copyWith({
    bool? hapticsEnabled,
    bool? commentaryEnabled,
    Difficulty? defaultDifficulty,
    PitchType? defaultPitch,
    MatchFormat? defaultFormat,
  }) {
    return GameSettings(
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      commentaryEnabled: commentaryEnabled ?? this.commentaryEnabled,
      defaultDifficulty: defaultDifficulty ?? this.defaultDifficulty,
      defaultPitch: defaultPitch ?? this.defaultPitch,
      defaultFormat: defaultFormat ?? this.defaultFormat,
    );
  }

  Map<String, dynamic> toJson() => {
        'hapticsEnabled': hapticsEnabled,
        'commentaryEnabled': commentaryEnabled,
        'defaultDifficulty': defaultDifficulty.index,
        'defaultPitch': defaultPitch.index,
        'defaultFormat': defaultFormat.index,
      };

  factory GameSettings.fromJson(Map<String, dynamic> json) {
    final diffIdx = (json['defaultDifficulty'] as int? ?? 1)
        .clamp(0, Difficulty.values.length - 1);
    final pitchIdx =
        (json['defaultPitch'] as int? ?? 1).clamp(0, PitchType.values.length - 1);
    final formatIdx = (json['defaultFormat'] as int? ?? 1)
        .clamp(0, MatchFormat.values.length - 1);
    return GameSettings(
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      commentaryEnabled: json['commentaryEnabled'] as bool? ?? true,
      defaultDifficulty: Difficulty.values[diffIdx],
      defaultPitch: PitchType.values[pitchIdx],
      defaultFormat: MatchFormat.values[formatIdx],
    );
  }
}
