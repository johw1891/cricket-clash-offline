import 'package:cricket_clash/data/repositories/career_repository.dart';
import 'package:cricket_clash/data/services/ad_service.dart';
import 'package:cricket_clash/data/services/local_storage_service.dart';
import 'package:cricket_clash/domain/models/cricket_models.dart';
import 'package:cricket_clash/domain/models/teams_catalog.dart';
import 'package:cricket_clash/main.dart';
import 'package:cricket_clash/ui/core/app_theme.dart';
import 'package:cricket_clash/ui/features/match/views/match_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<CareerRepository> buildRepo() async {
    final repo = CareerRepository(storage: LocalStorageService());
    await repo.load();
    return repo;
  }

  testWidgets('Splash screen displays branding and transitions smoothly to HomeScreen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await buildRepo();
    final adService = AdService(enabled: false);
    await tester.pumpWidget(
      CricketClashApp(careerRepository: repo, adService: adService),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('CRICKET CLASH'), findsOneWidget);
    expect(find.text('3D • DRS • 100% OFFLINE PLAY'), findsOneWidget);
    expect(find.text('Loading Stadium...'), findsOneWidget);

    // Advance past splash timer and fade transition
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();

    expect(find.text('100% OFFLINE READY'), findsOneWidget);
    expect(find.byKey(const Key('mode_quick_match')), findsOneWidget);

    // Verify Ad-Free Pass helper
    expect(adService.isAdFreePassActive, isFalse);
    adService.grantAdFreePass();
    expect(adService.isAdFreePassActive, isTrue);
    expect(adService.adFreeMinutesRemaining, greaterThan(0));
  });

  testWidgets('Home screen renders offline badge and navigates across all menus on mobile viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await buildRepo();
    await tester.pumpWidget(CricketClashApp(careerRepository: repo, skipSplash: true));
    await tester.pumpAndSettle();

    expect(find.text('CRICKET CLASH'), findsOneWidget);
    expect(find.text('100% OFFLINE READY'), findsOneWidget);
    expect(find.byKey(const Key('mode_quick_match')), findsOneWidget);
    expect(find.byKey(const Key('mode_chase_challenge')), findsOneWidget);
    expect(find.byKey(const Key('mode_net_practice')), findsOneWidget);

    // Navigate to Career Stats
    await tester.tap(find.byKey(const Key('stats_nav_btn')));
    await tester.pumpAndSettle();
    expect(find.text('CAREER STATS'), findsOneWidget);

    // Go back to Home
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Navigate to Settings
    await tester.tap(find.byKey(const Key('settings_nav_btn')));
    await tester.pumpAndSettle();
    expect(find.text('SETTINGS & GUIDE'), findsOneWidget);
    expect(find.text('Haptic Feedback'), findsOneWidget);

    // Toggle Haptics switch
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(repo.settings.hapticsEnabled, isFalse);
  });

  testWidgets('Full Batting flow works on compact mobile screen (360x640) with zero overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await buildRepo();
    await tester.pumpWidget(CricketClashApp(careerRepository: repo, skipSplash: true));
    await tester.pumpAndSettle();

    // Enter Chase Challenge -> Setup -> Start Match
    await tester.tap(find.byKey(const Key('mode_chase_challenge')));
    await tester.pumpAndSettle();
    expect(find.text('YOUR SQUAD'), findsOneWidget);

    await tester.tap(find.byKey(const Key('proceed_to_match_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verify scoreboard, 3D camera toggle, DRS badge, and FACE BALL button
    expect(find.byKey(const Key('score_display')), findsOneWidget);
    expect(find.text('3D'), findsOneWidget);
    expect(find.text('DRS: 2'), findsOneWidget);
    expect(find.text('FACE BALL'), findsOneWidget);

    // Toggle camera from 3D to TOP and back to 3D
    await tester.tap(find.byKey(const Key('camera_toggle_btn')));
    await tester.pump();
    expect(find.text('TOP'), findsOneWidget);
    await tester.tap(find.byKey(const Key('camera_toggle_btn')));
    await tester.pump();
    expect(find.text('3D'), findsOneWidget);

    // Select LOFT shot and tap FACE BALL
    await tester.tap(find.text('LOFT'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('primary_action_btn')));
    await tester.pump();

    // Advance delivery ~780ms toward sweet spot and tap SWING!
    await tester.pump(const Duration(milliseconds: 780));
    expect(find.text('SWING!'), findsOneWidget);
    await tester.tap(find.byKey(const Key('primary_action_btn')));

    // Advance through ball-in-play, running (if triggered), DRS prompt (if triggered), and result banner
    for (int i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      if (find.byKey(const Key('stay_safe_btn')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('stay_safe_btn')));
        await tester.pump();
      }
      if (find.byKey(const Key('drs_decline_btn')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('drs_decline_btn')));
        await tester.pump();
      }
      if (find.text('FACE BALL').evaluate().isNotEmpty) break;
    }

    // Open Scorecard modal and close it
    await tester.tap(find.byKey(const Key('scorecard_btn')));
    await tester.pumpAndSettle();
    expect(find.text('MATCH SCORECARD'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('WAGON WHEEL'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('WAGON WHEEL'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Pause and resume
    await tester.tap(find.byKey(const Key('pause_btn')));
    await tester.pump();
    expect(find.text('MATCH PAUSED'), findsOneWidget);
    await tester.tap(find.text('RESUME MATCH'));
    await tester.pump();
    expect(find.text('MATCH PAUSED'), findsNothing);
  });

  testWidgets('Bowling mode meter, release, and Quick Sim Over work smoothly', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await buildRepo();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: MatchScreen(
          playerTeam: TeamsCatalog.byId('pak'),
          opponentTeam: TeamsCatalog.byId('ind'),
          format: MatchFormat.blitz2,
          mode: GameMode.quickMatch,
          difficulty: Difficulty.medium,
          pitch: PitchType.balanced,
          playerBatsFirst: false,
          careerRepository: repo,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('BOWLING'), findsOneWidget);
    expect(find.text('BOWL'), findsOneWidget);

    // Tap BOWL -> RELEASE
    await tester.tap(find.byKey(const Key('primary_action_btn')));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('RELEASE!'), findsOneWidget);

    await tester.tap(find.byKey(const Key('primary_action_btn')));
    for (int i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('BOWL').evaluate().isNotEmpty) break;
    }
    expect(find.text('BOWL'), findsOneWidget);

    // Now test Quick Sim Over button
    await tester.tap(find.byIcon(Icons.fast_forward));
    await tester.pump();
    expect(find.textContaining('1.0/2'), findsOneWidget);
  });
}
