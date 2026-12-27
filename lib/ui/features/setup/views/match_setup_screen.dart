import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/domain/models/teams_catalog.dart';
import 'package:cricket_clash/ui/core/ad_banner_bar.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';
import 'package:cricket_clash/ui/features/match/views/match_screen.dart';
import 'toss_screen.dart';

/// Team, format, pitch, and difficulty selection screen.
class MatchSetupScreen extends StatefulWidget {
  const MatchSetupScreen({
    super.key,
    required this.mode,
    required this.careerRepository,
    this.adService,
  });

  final GameMode mode;
  final CareerRepository careerRepository;
  final AdService? adService;

  @override
  State<MatchSetupScreen> createState() => _MatchSetupScreenState();
}

class _MatchSetupScreenState extends State<MatchSetupScreen> {
  late CricketTeam _playerTeam;
  late CricketTeam _opponentTeam;
  late MatchFormat _format;
  late Difficulty _difficulty;
  late PitchType _pitch;

  @override
  void initState() {
    super.initState();
    final settings = widget.careerRepository.settings;
    _playerTeam = TeamsCatalog.teams[0]; // PAK
    _opponentTeam = TeamsCatalog.teams[1]; // IND
    _format = settings.defaultFormat;
    _difficulty = settings.defaultDifficulty;
    _pitch = settings.defaultPitch;
  }

  void _proceed() {
    if (widget.mode == GameMode.quickMatch) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TossScreen(
            playerTeam: _playerTeam,
            opponentTeam: _opponentTeam,
            format: _format,
            difficulty: _difficulty,
            pitch: _pitch,
            careerRepository: widget.careerRepository,
            adService: widget.adService,
          ),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MatchScreen(
            playerTeam: _playerTeam,
            opponentTeam: _opponentTeam,
            format: widget.mode == GameMode.chaseChallenge
                ? MatchFormat.blitz2
                : _format,
            mode: widget.mode,
            difficulty: _difficulty,
            pitch: _pitch,
            playerBatsFirst: true,
            careerRepository: widget.careerRepository,
            adService: widget.adService,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.mode.label.toUpperCase())),
      bottomNavigationBar: widget.adService != null
          ? AdBannerBar(adService: widget.adService!)
          : null,
      body: MobileResponsiveShell(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    _SectionHeader(title: 'YOUR SQUAD'),
                    const SizedBox(height: 8),
                    _TeamHorizontalPicker(
                      selected: _playerTeam,
                      disabledId: _opponentTeam.id,
                      onSelect: (t) => setState(() => _playerTeam = t),
                    ),
                    const SizedBox(height: 18),
                    _SectionHeader(title: 'OPPONENT SQUAD'),
                    const SizedBox(height: 8),
                    _TeamHorizontalPicker(
                      selected: _opponentTeam,
                      disabledId: _playerTeam.id,
                      onSelect: (t) => setState(() => _opponentTeam = t),
                    ),
                    if (widget.mode == GameMode.quickMatch) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(title: 'MATCH FORMAT'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (final f in MatchFormat.values)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _SelectableOptionCard(
                                  title: f.label,
                                  subtitle: f.subtitle,
                                  selected: _format == f,
                                  onTap: () => setState(() => _format = f),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    _SectionHeader(title: 'DIFFICULTY'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final d in Difficulty.values)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _SelectableOptionCard(
                                title: d.label,
                                subtitle: d == Difficulty.easy
                                    ? 'Relaxed'
                                    : (d == Difficulty.medium
                                        ? 'Balanced'
                                        : 'Hardcore'),
                                selected: _difficulty == d,
                                onTap: () => setState(() => _difficulty = d),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _SectionHeader(title: 'PITCH CONDITIONS'),
                    const SizedBox(height: 8),
                    for (final p in PitchType.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _PitchTile(
                          pitch: p,
                          selected: _pitch == p,
                          onTap: () => setState(() => _pitch = p),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    key: const Key('proceed_to_match_btn'),
                    onPressed: _proceed,
                    icon: Icon(
                      widget.mode == GameMode.quickMatch
                          ? Icons.toll
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      widget.mode == GameMode.quickMatch
                          ? 'GO TO COIN TOSS'
                          : 'START ${widget.mode.label.toUpperCase()}',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.0,
        color: AppTheme.gold,
      ),
    );
  }
}

class _TeamHorizontalPicker extends StatelessWidget {
  const _TeamHorizontalPicker({
    required this.selected,
    required this.disabledId,
    required this.onSelect,
  });

  final CricketTeam selected;
  final String disabledId;
  final ValueChanged<CricketTeam> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 126,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: TeamsCatalog.teams.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, idx) {
          final team = TeamsCatalog.teams[idx];
          final isSelected = team.id == selected.id;
          final isDisabled = team.id == disabledId;

          return Opacity(
            opacity: isDisabled ? 0.35 : 1.0,
            child: InkWell(
              onTap: isDisabled ? null : () => onSelect(team),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 114,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Color(team.primaryColorHex).withValues(alpha: 0.30)
                      : AppTheme.bgCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.emeraldBright
                        : AppTheme.borderSubtle,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Color(team.primaryColorHex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Color(team.accentColorHex),
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        team.emblem,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      team.shortName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      'BAT ${team.battingRating} • BWL ${team.bowlingRating}',
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SelectableOptionCard extends StatelessWidget {
  const _SelectableOptionCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.emerald.withValues(alpha: 0.18)
              : AppTheme.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.emeraldBright : AppTheme.borderSubtle,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: selected ? AppTheme.emeraldBright : AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PitchTile extends StatelessWidget {
  const _PitchTile({
    required this.pitch,
    required this.selected,
    required this.onTap,
  });

  final PitchType pitch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.emerald.withValues(alpha: 0.16)
              : AppTheme.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.emeraldBright : AppTheme.borderSubtle,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              pitch == PitchType.batting
                  ? Icons.wb_sunny_outlined
                  : (pitch == PitchType.bowling
                      ? Icons.grass
                      : Icons.balance),
              color: selected ? AppTheme.emeraldBright : AppTheme.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pitch.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    pitch.subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: AppTheme.emeraldBright),
          ],
        ),
      ),
    );
  }
}
