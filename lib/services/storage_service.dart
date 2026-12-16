// ============================================================================
// KAYIT SERVİSİ
// ----------------------------------------------------------------------------
// Planı telefonun hafızasına kaydeder. Böylece uygulama kapanıp açılsa da
// plan ve işaretlenen tikler/çarpılar kaybolmaz.
// shared_preferences paketi küçük verileri anahtar-değer olarak saklar.
// ============================================================================

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/plan.dart';

class StorageService {
  static const _planKey = 'weave_current_plan';
  static const _historyKey = 'weave_plan_history';
  static const int maxHistory = 6;

  /// Kayıtlı planı okur. Plan yoksa veya bozuksa null döner.
  Future<Plan?> loadPlan() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_planKey);
      if (raw == null) return null;
      return Plan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Kayıt bozulduysa uygulama çökmesin; sıfırdan başlasın.
      return null;
    }
  }

  Future<void> savePlan(Plan plan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_planKey, jsonEncode(plan.toJson()));
  }

  Future<void> clearPlan() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_planKey);
  }

  /// Son planlar listesini cihaz hafızasından okur.
  Future<List<Plan>> loadRecentPlans() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyKey);
      if (raw == null) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Plan.fromJson)
          .take(maxHistory)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Son planlar listesini cihaz hafızasına kaydeder (en fazla [maxHistory] adet).
  Future<void> saveRecentPlans(List<Plan> plans) async {
    final prefs = await SharedPreferences.getInstance();
    final capped = plans.take(maxHistory).map((p) => p.toJson()).toList();
    await prefs.setString(_historyKey, jsonEncode(capped));
  }
}
