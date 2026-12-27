import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/ui/core/ad_banner_bar.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';

/// Offline Career Statistics & Recent Match History screen.
class StatsScreen extends StatelessWidget {
  const StatsScreen({
    super.key,
    required this.careerRepository,
    this.adService,
  });

  final CareerRepository careerRepository;
  final AdService? adService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('CAREER STATS')),
      bottomNavigationBar:
          adService != null ? AdBannerBar(adService: adService!) : null,
      body: MobileResponsiveShell(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: careerRepository,
            builder: (context, _) {
              final stats = careerRepository.stats;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Top Win Rate Summary
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0E3E2D), Color(0xFF132E25)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _BigStat(
                          value: '${stats.matchesPlayed}',
                          label: 'MATCHES',
                        ),
                        _BigStat(
                          value: '${stats.matchesWon}',
                          label: 'WINS',
                          color: AppTheme.emeraldBright,
                        ),
                        _BigStat(
                          value: '${stats.winRate.toStringAsFixed(0)}%',
                          label: 'WIN RATE',
                          color: AppTheme.gold,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.1,
                    children: [
                      _MetricCard(
                        label: 'TOTAL RUNS',
                        value: '${stats.totalRuns}',
                        icon: Icons.sports_cricket,
                      ),
                      _MetricCard(
                        label: 'WICKETS TAKEN',
                        value: '${stats.totalWicketsTaken}',
                        icon: Icons.sports_baseball,
                      ),
                      _MetricCard(
                        label: 'BOUNDARIES (4s / 6s)',
                        value: '${stats.totalFours} / ${stats.totalSixes}',
                        icon: Icons.bolt,
                      ),
                      _MetricCard(
                        label: 'HIGHEST SCORE',
                        value: '${stats.highestTeamScore}',
                        icon: Icons.emoji_events_outlined,
                      ),
                      _MetricCard(
                        label: 'BEST BATTER KNOCK',
                        value: '${stats.highestIndividualScore}*',
                        icon: Icons.star_outline,
                      ),
                      _MetricCard(
                        label: 'PRACTICE STREAK',
                        value: '${stats.bestPracticeStreak}',
                        icon: Icons.local_fire_department_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'RECENT MATCHES (SAVED OFFLINE)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppTheme.gold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (stats.recentMatches.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppTheme.bgCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: const Text(
                        'No completed matches yet. Play a Quick Match or Chase Challenge to record your career history offline!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  else
                    for (final m in stats.recentMatches)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.bgCard,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: m.didPlayerWin
                                ? AppTheme.emerald.withValues(alpha: 0.5)
                                : AppTheme.borderSubtle,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${m.playerTeamShort} ${m.playerScore}  vs  ${m.opponentTeamShort} ${m.opponentScore}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: m.didPlayerWin
                                        ? AppTheme.emerald
                                            .withValues(alpha: 0.2)
                                        : AppTheme.crimson
                                            .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    m.didPlayerWin ? 'WIN' : 'LOSS',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      color: m.didPlayerWin
                                          ? AppTheme.emeraldBright
                                          : AppTheme.crimson,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${m.resultSummary} • ${m.formatLabel}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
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

class _BigStat extends StatelessWidget {
  const _BigStat({
    required this.value,
    required this.label,
    this.color = AppTheme.textPrimary,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textSecondary,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
