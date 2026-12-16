// ============================================================================
// PLAN KONTROLCÜSÜ (uygulamanın durumu)
// ----------------------------------------------------------------------------
// Ekranlar veriyi doğrudan değiştirmez; bu sınıfa "şunu yap" der.
// Bu sınıf işi yapar, planı hem cihaz hafızasına hem de (kullanıcı giriş
// yapmışsa) Cloud Firestore'a kaydeder ve notifyListeners() ile ekranları
// günceller.
// ============================================================================

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/plan.dart';
import '../models/task.dart';
import '../services/gemini_service.dart';
import '../services/storage_service.dart';
import '../services/user_repository.dart';

class PlanController extends ChangeNotifier {
  PlanController({
    GeminiService? gemini,
    StorageService? storage,
    UserRepository? cloud,
  })  : _gemini = gemini ?? GeminiService(),
        _storage = storage ?? StorageService(),
        _cloud = cloud;

  final GeminiService _gemini;
  final StorageService _storage;
  UserRepository? _cloud;

  Plan? _plan;
  List<Plan> _recentPlans = [];
  String? _uid;
  bool _isLoaded = false; // kayıt okundu mu?
  bool _isBusy = false; // Gemini çalışıyor mu?
  bool _isSyncingCloud = false;

  Plan? get plan => _plan;
  List<Plan> get recentPlans => List.unmodifiable(_recentPlans);
  /// Takvimin göstereceği plan: varsa aktif plan, yoksa son kaydedilen plan.
  Plan? get calendarPlan =>
      _plan ?? (_recentPlans.isNotEmpty ? _recentPlans.first : null);
  bool get isCalendarShowingActive => _plan != null;
  bool get isLoaded => _isLoaded;
  bool get isBusy => _isBusy;
  bool get isSyncingCloud => _isSyncingCloud;
  bool get hasPlan => _plan != null;
  String? get attachedUid => _uid;

  /// Planın kimlik ve güncellenme zamanı alanlarının dolu olmasını sağlar.
  Plan _ensureMeta(Plan plan) {
    final now = DateTime.now();
    final id = plan.id.isNotEmpty
        ? plan.id
        : 'plan_${now.microsecondsSinceEpoch}';
    return plan.copyWith(id: id, updatedAt: now);
  }

  /// Planı son planlar listesinin en başına ekler/günceller.
  void _upsertRecent(Plan plan) {
    _recentPlans = [
      plan,
      ..._recentPlans.where((other) {
        if (plan.id.isNotEmpty && other.id.isNotEmpty) {
          return other.id != plan.id;
        }
        return !(other.originalInput == plan.originalInput &&
            other.startDate == plan.startDate);
      }),
    ].take(StorageService.maxHistory).toList();
  }

  /// Uygulama açılırken kayıtlı planı ve geçmiş planları cihazdan yükler.
  Future<void> load() async {
    _plan = await _storage.loadPlan();
    _recentPlans = await _storage.loadRecentPlans();

    if (_plan != null) {
      if (_plan!.id.isEmpty) {
        _plan = _ensureMeta(_plan!);
        await _storage.savePlan(_plan!);
      }
      final alreadyListed = _recentPlans.any((p) => p.id == _plan!.id);
      if (!alreadyListed) {
        _upsertRecent(_plan!);
        await _storage.saveRecentPlans(_recentPlans);
      }
    }

    _isLoaded = true;
    notifyListeners();
  }

  /// Kullanıcı giriş yaptığında veya çıkış yaptığında bulut senkronizasyonunu
  /// bağlar. Buluttaki güncel ve geçmiş planları yerelle birleştirir.
  Future<void> attachUser(String? uid) async {
    _uid = uid;
    if (uid == null) {
      notifyListeners();
      return;
    }

    _cloud ??= UserRepository();
    _isSyncingCloud = true;
    notifyListeners();

    try {
      final cloudPlan = await _cloud!.loadPlan(uid);
      if (cloudPlan != null) {
        _plan = cloudPlan.id.isEmpty ? _ensureMeta(cloudPlan) : cloudPlan;
        await _storage.savePlan(_plan!);
      } else if (_plan != null) {
        _plan = _ensureMeta(_plan!);
        await _cloud!.savePlan(uid, _plan!);
      }

      final cloudRecent = await _cloud!.loadRecentPlans(uid);
      final byId = <String, Plan>{};
      for (final item in [..._recentPlans, ...cloudRecent]) {
        final normalized = item.id.isEmpty ? _ensureMeta(item) : item;
        final existing = byId[normalized.id];
        if (existing == null) {
          byId[normalized.id] = normalized;
        } else {
          final existingTime = existing.updatedAt ?? existing.startDate;
          final nextTime = normalized.updatedAt ?? normalized.startDate;
          if (nextTime.isAfter(existingTime)) {
            byId[normalized.id] = normalized;
          }
        }
      }
      if (_plan != null) {
        byId[_plan!.id] = _plan!;
      }

      final merged = byId.values.toList()
        ..sort((a, b) {
          final bt = b.updatedAt ?? b.startDate;
          final at = a.updatedAt ?? a.startDate;
          return bt.compareTo(at);
        });
      _recentPlans = merged.take(StorageService.maxHistory).toList();
      await _storage.saveRecentPlans(_recentPlans);
    } catch (_) {
      // Ağ geçici olarak yoksa yerel plan ile devam edilir.
    } finally {
      _isSyncingCloud = false;
      notifyListeners();
    }
  }

  // --------------------------------------------------------------------------
  // YENİ PLAN
  // --------------------------------------------------------------------------
  /// [days]: plan kaç gün sürecek (1 = sadece bugün).
  /// [pace]: seçilen tempo/enerji düzeyi (Sakin / Dengeli / Yoğun).
  /// Hata olursa PlanningException fırlatır; ekran bunu yakalayıp gösterir.
  Future<void> createPlan(
    String input,
    int days, {
    PlanPace pace = PlanPace.balanced,
  }) async {
    _setBusy(true);
    try {
      final start = dateOnly(DateTime.now());
      final end = start.add(Duration(days: days - 1));

      final result = await _gemini.generatePlan(
        input: input,
        startDate: start,
        endDate: end,
        pace: pace,
      );

      _plan = _ensureMeta(
        Plan(
          startDate: start,
          endDate: end,
          originalInput: input,
          summary: result.summary,
          tasks: result.tasks,
          pace: pace,
        ),
      );
      _upsertRecent(_plan!);
      await _storage.savePlan(_plan!);
      await _storage.saveRecentPlans(_recentPlans);
      unawaited(_saveCloud(_plan!));
    } finally {
      _setBusy(false);
    }
  }

  // --------------------------------------------------------------------------
  // TİK / ÇARPI
  // --------------------------------------------------------------------------
  /// Aynı duruma tekrar basılırsa görev "bekliyor" durumuna geri döner.
  Future<void> toggleStatus(String taskId, TaskStatus status) async {
    final p = _plan;
    if (p == null) return;

    final tasks = p.tasks.map((t) {
      if (t.id != taskId) return t;
      final next = t.status == status ? TaskStatus.pending : status;
      return t.copyWith(status: next);
    }).toList();

    _plan = _ensureMeta(p.copyWith(tasks: tasks));
    _upsertRecent(_plan!);
    notifyListeners();
    await _storage.savePlan(_plan!);
    await _storage.saveRecentPlans(_recentPlans);
    unawaited(_saveCloud(_plan!));
  }

  /// Seçili güne planı baştan örmeden tek bir görev ekler.
  Future<void> addTask({
    required String title,
    required DateTime start,
    required int durationMinutes,
    required String category,
    String note = '',
  }) async {
    final p = _plan;
    final cleanTitle = title.trim();
    if (p == null || cleanTitle.isEmpty) return;

    final taskDay = dateOnly(start);
    final newTask = Task(
      id: 'manual_${DateTime.now().microsecondsSinceEpoch}',
      title: cleanTitle,
      start: start,
      durationMinutes: durationMinutes.clamp(5, 480),
      category: category,
      note: note.trim(),
    );

    final tasks = [...p.tasks, newTask]
      ..sort((a, b) => a.start.compareTo(b.start));

    _plan = _ensureMeta(
      p.copyWith(
        startDate: taskDay.isBefore(p.startDate) ? taskDay : p.startDate,
        endDate: taskDay.isAfter(p.endDate) ? taskDay : p.endDate,
        tasks: tasks,
      ),
    );
    _upsertRecent(_plan!);
    notifyListeners();
    await _storage.savePlan(_plan!);
    await _storage.saveRecentPlans(_recentPlans);
    unawaited(_saveCloud(_plan!));
  }

  /// Görevi bir sonraki güne (aynı saate) erteler.
  Future<void> postponeTaskToTomorrow(String taskId) async {
    final p = _plan;
    if (p == null) return;

    DateTime? movedDay;
    final tasks = p.tasks.map((t) {
      if (t.id != taskId) return t;
      final newStart = t.start.add(const Duration(days: 1));
      movedDay = dateOnly(newStart);
      return t.copyWith(
        start: newStart,
        status: TaskStatus.pending,
        rescheduleCount: t.rescheduleCount + 1,
      );
    }).toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    if (movedDay == null) return;
    final newEnd = movedDay!.isAfter(p.endDate) ? movedDay! : p.endDate;

    _plan = _ensureMeta(
      p.copyWith(
        endDate: newEnd,
        tasks: tasks,
      ),
    );
    _upsertRecent(_plan!);
    notifyListeners();
    await _storage.savePlan(_plan!);
    await _storage.saveRecentPlans(_recentPlans);
    unawaited(_saveCloud(_plan!));
  }

  // --------------------------------------------------------------------------
  // YENİDEN PLANLAMA
  // --------------------------------------------------------------------------
  /// Tamamlanan görevler olduğu gibi kalır. Bitmemiş tüm görevler
  /// (çarpı atılanlar, zamanı geçenler, ileride olanlar) Gemini'ye gönderilip
  /// şu andan plan sonuna kadar yeniden dağıtılır.
  Future<int> reschedule() async {
    final p = _plan;
    if (p == null) return 0;

    final done = p.tasks.where((t) => t.status == TaskStatus.done).toList();
    final unfinished =
        p.tasks.where((t) => t.status != TaskStatus.done).toList();
    if (unfinished.isEmpty) return 0;

    _setBusy(true);
    try {
      final today = dateOnly(DateTime.now());

      var end = p.endDate;
      if (end.isBefore(today)) {
        end = today.add(Duration(days: p.dayCount - 1));
      }
      if (end == today && DateTime.now().hour >= 21) {
        end = today.add(const Duration(days: 1));
      }

      final result = await _gemini.reschedule(
        unfinished: unfinished,
        doneTitles: done.map((t) => t.title).toList(),
        startDate: today,
        endDate: end,
        pace: p.pace,
      );

      final newTasks = <Task>[];
      for (var i = 0; i < result.tasks.length; i++) {
        final src = result.sourceIndexes[i];
        final oldCount = (src != null && src >= 0 && src < unfinished.length)
            ? unfinished[src].rescheduleCount
            : 0;
        final wasMissed = src != null &&
            src >= 0 &&
            src < unfinished.length &&
            (unfinished[src].status == TaskStatus.missed ||
                unfinished[src].isOverdue);
        newTasks.add(result.tasks[i].copyWith(
          rescheduleCount: wasMissed ? oldCount + 1 : oldCount,
        ));
      }

      _plan = _ensureMeta(
        p.copyWith(
          endDate: end,
          summary: result.summary.isNotEmpty ? result.summary : p.summary,
          tasks: [...done, ...newTasks]
            ..sort((a, b) => a.start.compareTo(b.start)),
        ),
      );
      _upsertRecent(_plan!);
      await _storage.savePlan(_plan!);
      await _storage.saveRecentPlans(_recentPlans);
      unawaited(_saveCloud(_plan!));
      return unfinished.length;
    } finally {
      _setBusy(false);
    }
  }

  /// Aktif planı geçmişte saklayıp yazma ekranına dönmek için ayırır.
  Future<void> detachCurrentPlan() async {
    final current = _plan;
    if (current != null) {
      final preserved = _ensureMeta(current);
      _upsertRecent(preserved);
      await _storage.saveRecentPlans(_recentPlans);
      await _saveCloud(preserved);
    }
    _plan = null;
    notifyListeners();
    await _storage.clearPlan();
    await _clearCloudCurrent();
  }

  /// Seçilen planı aktif plan hâline getirir ve takvimin onu esas almasını sağlar.
  Future<void> activatePlan(Plan plan) => openRecentPlan(plan);

  /// Aktif planı silmeden aktiflikten çıkarır (takvim son planı göstermeye devam eder).
  Future<void> deactivatePlan() => detachCurrentPlan();

  /// Takvim ekranından hem aktif hem de geçmiş bir planın görev durumunu değiştirir.
  Future<void> toggleTaskOnPlan(
    String planId,
    String taskId,
    TaskStatus status,
  ) async {
    if (_plan != null && (_plan!.id == planId || planId.isEmpty)) {
      await toggleStatus(taskId, status);
      return;
    }

    var changed = false;
    _recentPlans = _recentPlans.map((p) {
      if (p.id != planId) return p;
      changed = true;
      final updatedTasks = p.tasks.map((t) {
        if (t.id != taskId) return t;
        final next = t.status == status ? TaskStatus.pending : status;
        return t.copyWith(status: next);
      }).toList();
      return p.copyWith(tasks: updatedTasks);
    }).toList();

    if (!changed) return;
    notifyListeners();
    await _storage.saveRecentPlans(_recentPlans);
  }

  /// Geçmişteki bir planı tek dokunuşla yeniden aktif hâle getirir.
  Future<void> openRecentPlan(Plan plan) async {
    _plan = _ensureMeta(plan);
    _upsertRecent(_plan!);
    notifyListeners();
    await _storage.savePlan(_plan!);
    await _storage.saveRecentPlans(_recentPlans);
    unawaited(_saveCloud(_plan!));
  }

  /// Geçmiş listesinden belirli bir planı kalıcı olarak kaldırır.
  Future<void> deleteRecentPlan(String planId) async {
    _recentPlans = _recentPlans.where((p) => p.id != planId).toList();
    notifyListeners();
    await _storage.saveRecentPlans(_recentPlans);
    if (_uid != null && _cloud != null && planId.isNotEmpty) {
      try {
        await _cloud!.deleteRecentPlan(_uid!, planId);
      } catch (_) {}
    }
  }

  /// Kullanıcının bir planına özel isim vermesini/değiştirmesini sağlar.
  Future<void> renamePlan(String planId, String newTitle) async {
    final trimmed = newTitle.trim();
    final safeTitle = trimmed.length <= 60 ? trimmed : trimmed.substring(0, 60);

    _recentPlans = _recentPlans
        .map((p) => p.id == planId ? p.copyWith(title: safeTitle) : p)
        .toList();

    final renamedActive = _plan != null && _plan!.id == planId;
    if (renamedActive) {
      _plan = _plan!.copyWith(title: safeTitle);
    }

    notifyListeners();
    await _storage.saveRecentPlans(_recentPlans);
    if (renamedActive && _plan != null) {
      await _storage.savePlan(_plan!);
    }
  }

  /// Aktif planı tamamen siler.
  Future<void> clearPlan() async {
    _plan = null;
    notifyListeners();
    await _storage.clearPlan();
    await _clearCloudCurrent();
  }

  Future<void> _clearCloudCurrent() async {
    if (_uid == null || _cloud == null) return;
    try {
      await _cloud!.clearPlan(_uid!);
    } catch (_) {}
  }

  Future<void> _saveCloud(Plan plan) async {
    if (_uid == null || _cloud == null) return;
    try {
      await _cloud!.savePlan(_uid!, plan);
    } catch (_) {}
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }
}
