import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';
import 'package:cricket_clash/ui/features/match/views/match_screen.dart';

/// Interactive animated Coin Toss screen before Quick Match starts.
class TossScreen extends StatefulWidget {
  const TossScreen({
    super.key,
    required this.playerTeam,
    required this.opponentTeam,
    required this.format,
    required this.difficulty,
    required this.pitch,
    required this.careerRepository,
    this.adService,
  });

  final CricketTeam playerTeam;
  final CricketTeam opponentTeam;
  final MatchFormat format;
  final Difficulty difficulty;
  final PitchType pitch;
  final CareerRepository careerRepository;
  final AdService? adService;

  @override
  State<TossScreen> createState() => _TossScreenState();
}

class _TossScreenState extends State<TossScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _coinController;
  final _rng = Random();

  bool _hasFlipped = false;
  bool _isFlipping = false;
  bool _coinResultHeads = true;
  bool _playerWonToss = false;
  bool? _aiChosePlayerBatsFirst;

  @override
  void initState() {
    super.initState();
    _coinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _coinController.dispose();
    super.dispose();
  }

  Future<void> _callToss({required bool calledHeads}) async {
    if (_isFlipping || _hasFlipped) return;
    setState(() {
      _isFlipping = true;
    });

    await _coinController.forward(from: 0);
    if (!mounted) return;

    final resultHeads = _rng.nextBool();
    final won = resultHeads == calledHeads;
    // If AI wins toss, AI decides based on pitch type (bowls first on Green Seamer, bats first on Batting Paradise).
    final aiBatsFirst = switch (widget.pitch) {
      PitchType.batting => true,
      PitchType.bowling => false,
      PitchType.balanced => _rng.nextBool(),
    };

    setState(() {
      _isFlipping = false;
      _hasFlipped = true;
      _coinResultHeads = resultHeads;
      _playerWonToss = won;
      _aiChosePlayerBatsFirst = won ? null : !aiBatsFirst;
    });
  }

  void _launchMatch({required bool playerBatsFirst}) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => MatchScreen(
          playerTeam: widget.playerTeam,
          opponentTeam: widget.opponentTeam,
          format: widget.format,
          mode: GameMode.quickMatch,
          difficulty: widget.difficulty,
          pitch: widget.pitch,
          playerBatsFirst: playerBatsFirst,
          careerRepository: widget.careerRepository,
          adService: widget.adService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('COIN TOSS')),
      body: MobileResponsiveShell(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Matchup banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.bgCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _TeamMiniPill(team: widget.playerTeam, tag: 'YOU'),
                      const Text(
                        'VS',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppTheme.gold,
                          fontSize: 16,
                        ),
                      ),
                      _TeamMiniPill(team: widget.opponentTeam, tag: 'CPU'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${widget.format.label} • ${widget.pitch.label} • ${widget.difficulty.label}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                // Animated Coin
                AnimatedBuilder(
                  animation: _coinController,
                  builder: (context, _) {
                    final angle = _coinController.value * pi * 6;
                    final scaleX = cos(angle).abs().clamp(0.15, 1.0);
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.diagonal3Values(scaleX, 1.0, 1.0),
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFFDE68A),
                              Color(0xFFF59E0B),
                              Color(0xFFB45309),
                            ],
                          ),
                          border: Border.all(
                            color: const Color(0xFFFEF3C7),
                            width: 4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.gold.withValues(alpha: 0.35),
                              blurRadius: 28,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.sports_cricket,
                              color: Color(0xFF3E1C00),
                              size: 38,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _hasFlipped
                                  ? (_coinResultHeads ? 'HEADS' : 'TAILS')
                                  : 'TOSS',
                              style: const TextStyle(
                                color: Color(0xFF3E1C00),
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 28),
                if (!_hasFlipped) ...[
                  const Text(
                    'Call the coin in the air!',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          key: const Key('toss_heads_btn'),
                          onPressed: _isFlipping
                              ? null
                              : () => _callToss(calledHeads: true),
                          child: const Text('HEADS'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const Key('toss_tails_btn'),
                          onPressed: _isFlipping
                              ? null
                              : () => _callToss(calledHeads: false),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.gold,
                            foregroundColor: Colors.black,
                          ),
                          child: const Text('TAILS'),
                        ),
                      ),
                    ],
                  ),
                ] else if (_playerWonToss) ...[
                  Text(
                    'It\'s ${_coinResultHeads ? 'HEADS' : 'TAILS'} — YOU WON THE TOSS!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.emeraldBright,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'What would you like to do first?',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('choose_bat_btn'),
                          onPressed: () => _launchMatch(playerBatsFirst: true),
                          icon: const Icon(Icons.sports_cricket),
                          label: const Text('BAT FIRST'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('choose_bowl_btn'),
                          onPressed: () => _launchMatch(playerBatsFirst: false),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.sky,
                            foregroundColor: Colors.black,
                          ),
                          icon: const Icon(Icons.sports_baseball),
                          label: const Text('BOWL FIRST'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Text(
                    '${widget.opponentTeam.shortName} won the toss!',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.goldLight,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _aiChosePlayerBatsFirst == true
                        ? '${widget.opponentTeam.name} elected to BOWL first. You are batting!'
                        : '${widget.opponentTeam.name} elected to BAT first. You are bowling!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('start_match_after_toss_btn'),
                      onPressed: () => _launchMatch(
                        playerBatsFirst: _aiChosePlayerBatsFirst ?? true,
                      ),
                      child: const Text('START MATCH'),
                    ),
                  ),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TeamMiniPill extends StatelessWidget {
  const _TeamMiniPill({required this.team, required this.tag});

  final CricketTeam team;
  final String tag;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Color(team.primaryColorHex),
            shape: BoxShape.circle,
            border: Border.all(color: Color(team.accentColorHex), width: 2.5),
          ),
          alignment: Alignment.center,
          child: Text(
            team.emblem,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Colors.white,
              fontSize: 15,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          team.shortName,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        Text(
          tag,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10),
        ),
      ],
    );
  }
}
