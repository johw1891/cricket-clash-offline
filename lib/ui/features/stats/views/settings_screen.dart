import 'package:material_ui/material_ui.dart';

import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/ui/core/ad_banner_bar.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';

/// Settings & How-to-Play guide screen.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.careerRepository,
    this.adService,
  });

  final CareerRepository careerRepository;
  final AdService? adService;

  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        title: const Text('Reset Career Stats?'),
        content: const Text(
          'This will permanently clear your offline career stats and match history on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.crimson,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await careerRepository.resetStats();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Career statistics cleared.')),
        );
      }
    }
  }

  Future<void> _watchAdFreePass(BuildContext context) async {
    final ads = adService;
    if (ads == null) return;
    final earned = await ads.showRewardedAd(
      onRewardEarned: () => ads.grantAdFreePass(),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          earned
              ? 'Ad-Free Pass activated for 30 minutes!'
              : 'Ad unavailable right now (offline or loading). Play uninterrupted!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS & GUIDE')),
      bottomNavigationBar:
          adService != null ? AdBannerBar(adService: adService!) : null,
      body: MobileResponsiveShell(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: careerRepository,
            builder: (context, _) {
              final settings = careerRepository.settings;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'PREFERENCES',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppTheme.gold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text(
                            'Haptic Feedback',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text(
                            'Vibrate on boundaries, wickets, and shots',
                            style: TextStyle(fontSize: 12),
                          ),
                          value: settings.hapticsEnabled,
                          onChanged: (v) => careerRepository.updateSettings(
                            settings.copyWith(hapticsEnabled: v),
                          ),
                        ),
                        const Divider(height: 1, color: AppTheme.borderSubtle),
                        ListTile(
                          title: const Text(
                            'Default Match Format',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          trailing: DropdownButton<MatchFormat>(
                            value: settings.defaultFormat,
                            underline: const SizedBox.shrink(),
                            dropdownColor: AppTheme.bgElevated,
                            items: MatchFormat.values
                                .map(
                                  (f) => DropdownMenuItem(
                                    value: f,
                                    child: Text(f.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (f) {
                              if (f != null) {
                                careerRepository.updateSettings(
                                  settings.copyWith(defaultFormat: f),
                                );
                              }
                            },
                          ),
                        ),
                        const Divider(height: 1, color: AppTheme.borderSubtle),
                        ListTile(
                          title: const Text(
                            'Default Difficulty',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          trailing: DropdownButton<Difficulty>(
                            value: settings.defaultDifficulty,
                            underline: const SizedBox.shrink(),
                            dropdownColor: AppTheme.bgElevated,
                            items: Difficulty.values
                                .map(
                                  (d) => DropdownMenuItem(
                                    value: d,
                                    child: Text(d.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (d) {
                              if (d != null) {
                                careerRepository.updateSettings(
                                  settings.copyWith(defaultDifficulty: d),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (adService != null) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'COMMERCIALS & REWARDS (ADMOB)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppTheme.gold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListenableBuilder(
                      listenable: adService!,
                      builder: (context, _) {
                        final active = adService!.isAdFreePassActive;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      active
                                          ? Icons.verified_user
                                          : Icons.ondemand_video,
                                      color: active
                                          ? AppTheme.emeraldBright
                                          : AppTheme.gold,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        active
                                            ? 'Ad-Free Pass Active (${adService!.adFreeMinutesRemaining}m left)'
                                            : '30 Min Ad-Free Pass',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  AdConfig.usingTestIds
                                      ? 'AdMob ready (Test Ads active). Watch 1 short video to pause commercials for 30 min. Offline play always works without ads!'
                                      : 'Watch 1 short video to pause commercials for 30 min. Offline play always works without ads!',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    key: const Key('ad_free_pass_btn'),
                                    onPressed: active
                                        ? null
                                        : () => _watchAdFreePass(context),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.gold,
                                      foregroundColor: Colors.black,
                                    ),
                                    icon: const Icon(Icons.play_circle_outline),
                                    label: Text(
                                      active
                                          ? 'PASS ACTIVE'
                                          : 'WATCH AD FOR 30 MIN AD-FREE',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 20),
                  const Text(
                    'HOW TO PLAY',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppTheme.gold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _GuideRow(
                            icon: Icons.sports_cricket,
                            title: 'Batting',
                            body:
                                'Pick your shot direction (Cut, Cover, Straight, Mid-Wicket, Pull, Fine) and shot power (Defend, Ground, Loft). Tap FACE BALL, then tap SWING (or anywhere on the field) right as the needle enters the green sweet spot!',
                          ),
                          SizedBox(height: 12),
                          _GuideRow(
                            icon: Icons.sports_baseball,
                            title: 'Bowling',
                            body:
                                'Choose a delivery (Fast, Yorker, Bouncer, Swing, Spin), tap or drag on the pitch to aim your bounce spot, tap BOWL, and tap RELEASE in the green zone. Avoid the red zone or you\'ll bowl a No-Ball + Free Hit!',
                          ),
                          SizedBox(height: 12),
                          _GuideRow(
                            icon: Icons.directions_run,
                            title: 'Running Between Wickets',
                            body:
                                'On non-boundary hits into the gap, tap RUN! to sprint between the creases for 1, 2, or 3 runs, or tap STAY to stay safely grounded before the fielder\'s throw arrives!',
                          ),
                          SizedBox(height: 12),
                          _GuideRow(
                            icon: Icons.live_tv,
                            title: '3rd Umpire (DRS)',
                            body:
                                'You get 2 DRS reviews per innings! Challenge close LBW, Caught (UltraEdge), Stumped, or Run Out decisions with the TV replay big screen.',
                          ),
                          SizedBox(height: 12),
                          _GuideRow(
                            icon: Icons.wifi_off,
                            title: '100% Offline',
                            body:
                                'No internet connection required. All teams, gameplay, career stats, and match history are stored right on your phone.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () => _confirmReset(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.crimson,
                      side: const BorderSide(color: AppTheme.crimson),
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('RESET CAREER STATS'),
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

class _GuideRow extends StatelessWidget {
  const _GuideRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppTheme.emeraldBright, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
