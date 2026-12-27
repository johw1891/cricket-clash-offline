import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../domain/models/cricket_models.dart';
import '../services/local_storage_service.dart';

/// Repository managing offline career statistics, match history, and settings.
class CareerRepository extends ChangeNotifier {
  CareerRepository({required LocalStorageService storage}) : _storage = storage; // ignore: prefer_initializing_formals

  final LocalStorageService _storage;

  CareerStats _stats = const CareerStats();
  CareerStats get stats => _stats;

  GameSettings _settings = const GameSettings();
  GameSettings get settings => _settings;

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    final statsJson = await _storage.loadCareerStatsJson();
    if (statsJson != null) {
      _stats = CareerStats.fromJson(statsJson);
    }
    final settingsJson = await _storage.loadSettingsJson();
    if (settingsJson != null) {
      _settings = GameSettings.fromJson(settingsJson);
    }
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> updateSettings(GameSettings updated) async {
    _settings = updated;
    notifyListeners();
    await _storage.saveSettingsJson(updated.toJson());
  }

  Future<void> recordMatchResult({
    required MatchRecord record,
    required int playerRuns,
    required int playerFours,
    required int playerSixes,
    required int playerWicketsTaken,
    required int highestBatterScore,
    required bool isTie,
  }) async {
    final updatedRecent = [record, ..._stats.recentMatches].take(20).toList();
    _stats = _stats.copyWith(
      matchesPlayed: _stats.matchesPlayed + 1,
      matchesWon: _stats.matchesWon + (record.didPlayerWin ? 1 : 0),
      matchesLost:
          _stats.matchesLost + (!record.didPlayerWin && !isTie ? 1 : 0),
      matchesTied: _stats.matchesTied + (isTie ? 1 : 0),
      totalRuns: _stats.totalRuns + playerRuns,
      totalFours: _stats.totalFours + playerFours,
      totalSixes: _stats.totalSixes + playerSixes,
      totalWicketsTaken: _stats.totalWicketsTaken + playerWicketsTaken,
      highestTeamScore: max(_stats.highestTeamScore, playerRuns),
      highestIndividualScore:
          max(_stats.highestIndividualScore, highestBatterScore),
      recentMatches: updatedRecent,
    );
    notifyListeners();
    await _storage.saveCareerStatsJson(_stats.toJson());
  }

  Future<void> recordPracticeStreak(int streak) async {
    if (streak <= _stats.bestPracticeStreak) return;
    _stats = _stats.copyWith(bestPracticeStreak: streak);
    notifyListeners();
    await _storage.saveCareerStatsJson(_stats.toJson());
  }

  Future<void> resetStats() async {
    _stats = const CareerStats();
    notifyListeners();
    await _storage.clearCareerStats();
  }
}
