# Cricket Clash Offline

A 100% offline Android cricket game built with Flutter. No internet permission required.

## Download APK (v1.3.0 — Latest)
Download **`CricketClash-Offline-v1.3.0.apk`** directly to your Android phone:
- Direct link: https://github.com/johw1891/cricket-clash-offline/raw/main/releases/CricketClash-Offline-v1.3.0.apk
- Open the downloaded APK on your phone
- Allow **Install unknown apps** if prompted
- Tap **Install** (upgrades older versions cleanly while keeping your offline stats!)

## Features
- **Animated Splash Screen (NEW in v1.3.0!)**: Stadium floodlight launch animation with smooth fade into Home and App Open Ad support.
- **Google AdMob Monetization (NEW in v1.3.0!)**: Smart, user-friendly commercials using official Google **Test IDs** (pre-configured in `lib/data/services/ad_service.dart` & `android/app/src/main/AndroidManifest.xml`):
  - **App Open Ad** on launch (4-min cooldown)
  - **Sticky Bottom Banner Ad** on Home, Setup, Stats & Settings (never blocks gameplay controls!)
  - **Smart-Capped Interstitial Ads** on Innings Break, Match Over, and every **4th boundary** (90s cooldown so users never feel spammed!)
  - **Rewarded Video Ads** (30-min Ad-Free Pass in Settings + `+1 Extra DRS Review` hook)
  - **100% Offline Safe**: When offline, ads skip silently with zero errors or lag!
- **3D Real Broadcast View**: Behind-the-batter perspective camera! Watch the human bowler run in and bowl overhead, see the 3D cricket ball approach and bounce toward you, watch your articulated batter swing with full backlift & follow-through, and smash towering sixes into the stands with impact flash & micro screen shake! Toggle `3D` / `TOP` camera anytime.
- **Running Between the Wickets**: Sprint between creases with interactive `RUN!` / `STAY` buttons, live fielder throw bar, and Run Outs!
- **3rd Umpire / DRS TV Replay**: 2 DRS reviews per innings with animated **Ball Tracking (LBW)**, **UltraEdge (Caught)**, **Stumping**, and **Side-On Crease Replay (Run Out)**!
- **3 Offline Modes**: Quick Match (2/5/10 Overs with Coin Toss & Super Over), Chase Challenge, and Net Practice
- **8 Built-in Squads** with full 11-player rosters
- **3 Difficulty Levels** (Street, Club, Pro) & **3 Pitch Types** (Batting Paradise, Balanced Turf, Green Seamer)
- **Full Batting & Bowling**: 6 shot directions, 3 shot types, timing sweet-spot meter, 8 delivery types, pitch aiming, Wides, No-Balls + Free Hits
- **Match Scorecard & Wagon Wheel**
- **Offline Career Stats & Match History** saved locally on-device

## Compatibility
- Android 7.0+ (`minSdkVersion 24`, `targetSdkVersion 36`)
- Universal ABIs: `arm64-v8a`, `armeabi-v7a`, `x86_64`
