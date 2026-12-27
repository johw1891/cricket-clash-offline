import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/ui/core/ad_banner_bar.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';
import 'package:cricket_clash/ui/features/setup/views/match_setup_screen.dart';
import 'package:cricket_clash/ui/features/stats/views/settings_screen.dart';
import 'package:cricket_clash/ui/features/stats/views/stats_screen.dart';

/// Main menu screen for Cricket Clash Offline.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.careerRepository,
    this.adService,
  });

  final CareerRepository careerRepository;
  final AdService? adService;

  void _openSetup(BuildContext context, GameMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchSetupScreen(
          mode: mode,
          careerRepository: careerRepository,
          adService: adService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar:
          adService != null ? AdBannerBar(adService: adService!) : null,
      body: MobileResponsiveShell(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF0A2E20),
                AppTheme.bgDeep,
                Color(0xFF040B08),
              ],
            ),
          ),
          child: SafeArea(
            child: ListenableBuilder(
              listenable: careerRepository,
              builder: (context, _) {
                final stats = careerRepository.stats;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                  children: [
                    // Top status bar
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.emerald.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppTheme.emerald.withValues(alpha: 0.6),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.offline_bolt,
                                size: 15,
                                color: AppTheme.emeraldBright,
                              ),
                              SizedBox(width: 5),
                              Text(
                                '100% OFFLINE READY',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: AppTheme.emeraldBright,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          key: const Key('settings_nav_btn'),
                          tooltip: 'Settings',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SettingsScreen(
                                careerRepository: careerRepository,
                                adService: adService,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.settings_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Hero Stadium Emblem
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF124633),
                            Color(0xFF0C261D),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppTheme.emerald.withValues(alpha: 0.45),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.emerald.withValues(alpha: 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [AppTheme.emerald, AppTheme.gold],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.gold.withValues(alpha: 0.3),
                                  blurRadius: 18,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.sports_cricket,
                              size: 30,
                              color: Color(0xFF041C13),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'CRICKET CLASH',
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Bat • Bowl • Super Over • Zero Internet Needed',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _HeroMiniStat(
                                label: 'RUNS',
                                value: '${stats.totalRuns}',
                              ),
                              _HeroMiniStat(
                                label: 'WINS',
                                value: '${stats.matchesWon}',
                              ),
                              _HeroMiniStat(
                                label: 'SIXES',
                                value: '${stats.totalSixes}',
                              ),
                              _HeroMiniStat(
                                label: 'WKTS',
                                value: '${stats.totalWicketsTaken}',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Primary Game Modes
                    _ModeActionCard(
                      key: const Key('mode_quick_match'),
                      title: 'QUICK MATCH',
                      subtitle: 'Full 2-innings match • Toss, Bat & Bowl • 2 / 5 / 10 Overs',
                      icon: Icons.stadium_outlined,
                      accentColor: AppTheme.emerald,
                      featured: true,
                      onTap: () => _openSetup(context, GameMode.quickMatch),
                    ),
                    const SizedBox(height: 10),
                    _ModeActionCard(
                      key: const Key('mode_chase_challenge'),
                      title: 'CHASE CHALLENGE',
                      subtitle: 'Jump straight into a nail-biting 2-over target chase!',
                      icon: Icons.bolt,
                      accentColor: AppTheme.gold,
                      onTap: () => _openSetup(context, GameMode.chaseChallenge),
                    ),
                    const SizedBox(height: 10),
                    _ModeActionCard(
                      key: const Key('mode_net_practice'),
                      title: 'NET PRACTICE',
                      subtitle: 'Endless batting practice to master shot timing & build streaks',
                      icon: Icons.track_changes,
                      accentColor: AppTheme.sky,
                      onTap: () => _openSetup(context, GameMode.netPractice),
                    ),
                    const SizedBox(height: 12),
                    // Secondary Navigation Row
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('stats_nav_btn'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => StatsScreen(
                                  careerRepository: careerRepository,
                                  adService: adService,
                                ),
                              ),
                            ),
                            icon: const Icon(
                              Icons.bar_chart_rounded,
                              color: AppTheme.gold,
                            ),
                            label: const Text('CAREER STATS'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SettingsScreen(
                                  careerRepository: careerRepository,
                                  adService: adService,
                                ),
                              ),
                            ),
                            icon: const Icon(
                              Icons.menu_book_outlined,
                              color: AppTheme.emeraldBright,
                            ),
                            label: const Text('HOW TO PLAY'),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  const _HeroMiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: AppTheme.textPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ModeActionCard extends StatelessWidget {
  const _ModeActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
    this.featured = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: featured
              ? accentColor.withValues(alpha: 0.16)
              : AppTheme.bgCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: featured ? accentColor : AppTheme.borderSubtle,
            width: featured ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accentColor, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: featured ? accentColor : AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
