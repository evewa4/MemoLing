import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_progress.dart';

class StorageService {
  static const _progressKey = 'user_progress_map';

  Future<Map<String, UserProgress>> loadUserProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_progressKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, UserProgress>{};
      for (final entry in map.entries) {
        result[entry.key] = UserProgress.fromJson(
          entry.key,
          entry.value as Map<String, dynamic>,
        );
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveUserProgress(Map<String, UserProgress> progress) async {
    final prefs = await SharedPreferences.getInstance();
    final map = <String, dynamic>{};
    for (final entry in progress.entries) {
      map[entry.key] = entry.value.toJson();
    }
    await prefs.setString(_progressKey, jsonEncode(map));
  }

  Future<UserProgress?> getProgress(String word) async {
    final all = await loadUserProgress();
    return all[word];
  }

  Future<void> setProgress(String word, UserProgress progress) async {
    final all = await loadUserProgress();
    all[word] = progress;
    await saveUserProgress(all);
  }

  Future<void> setMastery(String word, MasteryLevel level) async {
    final all = await loadUserProgress();
    final existing = all[word];
    all[word] = (existing ?? UserProgress(word: word)).copyWith(
      mastery: level,
      lastReviewed: DateTime.now(),
      reviewCount: (existing?.reviewCount ?? 0) + 1,
    );
    await saveUserProgress(all);
  }

  Future<void> toggleFavorite(String word) async {
    final all = await loadUserProgress();
    final existing = all[word];
    all[word] = (existing ?? UserProgress(word: word)).copyWith(
      isFavorite: !(existing?.isFavorite ?? false),
    );
    await saveUserProgress(all);
  }

  Future<void> setUserNote(String word, String note) async {
    final all = await loadUserProgress();
    final existing = all[word];
    all[word] = (existing ?? UserProgress(word: word)).copyWith(userNote: note);
    await saveUserProgress(all);
  }

  Future<void> removeProgress(String word) async {
    final all = await loadUserProgress();
    all.remove(word);
    await saveUserProgress(all);
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_progressKey);
  }
}
