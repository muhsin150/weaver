// ============================================================================
// PLAN MODELİ
// ----------------------------------------------------------------------------
// Kullanıcının oluşturduğu bir planın tamamı: hangi tarihler arasında olduğu,
// kullanıcının yazdığı orijinal metin, Gemini'nin özeti ve tüm görevler.
// ============================================================================

import 'task.dart';

/// Kullanıcının plan için seçebileceği tempo / enerji düzeyi.
enum PlanPace {
  calm('sakin', 'Sakin', 'Bol molalı, ferah ritim'),
  balanced('dengeli', 'Dengeli', 'Odak ve mola dengesi'),
  intense('yogun', 'Yoğun', 'Kısa molalı, yüksek odak');

  const PlanPace(this.key, this.label, this.description);

  final String key;
  final String label;
  final String description;

  static PlanPace fromKey(String? key) {
    for (final p in values) {
      if (p.key == key) return p;
    }
    return PlanPace.balanced;
  }
}

class Plan {
  /// Planın benzersiz kimliği (geçmiş listesi ve Firestore belge adı için).
  final String id;

  /// Planın ilk günü (saat bilgisi olmadan, gece yarısı).
  final DateTime startDate;

  /// Planın son günü (dahil).
  final DateTime endDate;

  /// Kullanıcının plan için yazdığı özel ad (boşsa [originalInput] kullanılır).
  final String title;

  /// Kullanıcının ilk yazdığı sorumluluk metni.
  final String originalInput;

  /// Gemini'nin plan için yazdığı kısa, sıcak bir özet cümlesi.
  final String summary;

  final List<Task> tasks;

  /// Planın tempo / enerji düzeyi (eski kayıtlar için varsayılan: dengeli).
  final PlanPace pace;

  /// Son güncelleme zamanı (geçmiş sıralaması için).
  final DateTime? updatedAt;

  const Plan({
    this.id = '',
    this.title = '',
    required this.startDate,
    required this.endDate,
    required this.originalInput,
    required this.summary,
    required this.tasks,
    this.pace = PlanPace.balanced,
    this.updatedAt,
  });

  /// Kartlarda gösterilecek kısa başlık (kullanıcının özel adı veya girdinin ilk cümlesi).
  String get displayTitle {
    final custom = title.trim();
    if (custom.isNotEmpty) return custom;
    final first = originalInput
        .split(RegExp(r'[,.;\n]'))
        .map((s) => s.trim())
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    if (first.isEmpty) return 'Plan';
    final head = first[0] == 'i' ? 'İ' : first[0].toUpperCase();
    final capitalized = '$head${first.substring(1)}';
    if (capitalized.length <= 34) return capitalized;
    return '${capitalized.substring(0, 33).trimRight()}…';
  }

  /// Plan kaç gün sürüyor?
  int get dayCount => endDate.difference(startDate).inDays + 1;

  /// Plandaki tüm günlerin listesi (gün seçici için).
  List<DateTime> get days =>
      List.generate(dayCount, (i) => startDate.add(Duration(days: i)));

  /// Belirli bir güne ait görevler, saate göre sıralı.
  List<Task> tasksOn(DateTime day) {
    final list = tasks.where((t) => _sameDay(t.start, day)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return list;
  }

  int get doneCount => tasks.where((t) => t.status == TaskStatus.done).length;
  int get missedCount =>
      tasks.where((t) => t.status == TaskStatus.missed).length;

  /// 0.0 ile 1.0 arasında ilerleme oranı.
  double get progress => tasks.isEmpty ? 0 : doneCount / tasks.length;

  /// Yeniden planlanması gereken görev var mı?
  /// (Çarpı atılanlar veya zamanı geçtiği hâlde işaretlenmeyenler)
  bool get needsReschedule =>
      tasks.any((t) => t.status == TaskStatus.missed || t.isOverdue);

  /// Şu an devam eden veya yaklaşan ilk bekleyen görevi döndürür.
  Task? nextFocusTask({DateTime? now}) {
    final clock = now ?? DateTime.now();
    final pending = tasks.where((t) => t.status == TaskStatus.pending).toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    for (final t in pending) {
      if (!clock.isBefore(t.start) && clock.isBefore(t.end)) {
        return t;
      }
    }
    for (final t in pending) {
      if (t.start.isAfter(clock)) {
        return t;
      }
    }
    return null;
  }

  Plan copyWith({
    String? id,
    String? title,
    DateTime? startDate,
    DateTime? endDate,
    String? summary,
    List<Task>? tasks,
    PlanPace? pace,
    DateTime? updatedAt,
  }) {
    return Plan(
      id: id ?? this.id,
      title: title ?? this.title,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      originalInput: originalInput,
      summary: summary ?? this.summary,
      tasks: tasks ?? this.tasks,
      pace: pace ?? this.pace,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (title.isNotEmpty) 'title': title,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'originalInput': originalInput,
        'summary': summary,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'pace': pace.key,
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      };

  factory Plan.fromJson(
    Map<String, dynamic> json, {
    String? idOverride,
    DateTime? updatedAtOverride,
  }) {
    final rawUpdated = json['updatedAt'];
    return Plan(
      id: idOverride ?? (json['id'] as String? ?? ''),
      title: json['title'] as String? ?? '',
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      originalInput: json['originalInput'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      tasks: (json['tasks'] as List)
          .map((e) => Task.fromJson(e as Map<String, dynamic>))
          .toList(),
      pace: PlanPace.fromKey(json['pace'] as String?),
      updatedAt: updatedAtOverride ??
          (rawUpdated is String ? DateTime.tryParse(rawUpdated) : null),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Saat bilgisini atıp sadece günü bırakır (ör. 14 Eki 15:30 -> 14 Eki 00:00).
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
