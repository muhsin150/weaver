// ============================================================================
// GÖREV MODELİ
// ----------------------------------------------------------------------------
// Takvimdeki tek bir görevi temsil eder (ör. "Spora git, Salı 18:00, 60 dk").
// toJson / fromJson metotları görevi telefona kaydedip geri okumak içindir.
// ============================================================================

/// Bir görevin durumu.
enum TaskStatus {
  pending, // henüz işaretlenmedi
  done, // yapıldı (tik)
  missed, // yapılamadı (çarpı)
}

class Task {
  final String id;
  final String title;

  /// Görevin başlayacağı tarih ve saat.
  final DateTime start;

  final int durationMinutes;

  /// Gemini'nin verdiği kategori anahtarı: is, okul, saglik, ev, sosyal, kisisel, diger
  final String category;

  /// Gemini'nin kısa notu / ipucu (ör. "Önce ısınmayı unutma"). Boş olabilir.
  final String note;

  final TaskStatus status;

  /// Bu görev daha önce kaç kez yapılamayıp yeniden planlandı?
  /// Gemini'ye gönderilir ki sürekli ertelenen işleri bölebilsin.
  final int rescheduleCount;

  const Task({
    required this.id,
    required this.title,
    required this.start,
    required this.durationMinutes,
    this.category = 'diger',
    this.note = '',
    this.status = TaskStatus.pending,
    this.rescheduleCount = 0,
  });

  /// Görevin bitiş zamanı.
  DateTime get end => start.add(Duration(minutes: durationMinutes));

  /// Görev bitmiş olması gereken bir zamanda mı ve hâlâ işaretlenmedi mi?
  bool get isOverdue =>
      status == TaskStatus.pending && end.isBefore(DateTime.now());

  /// Değişmez (immutable) nesnelerde tek bir alanı değiştirmek için kopya üretir.
  Task copyWith({
    String? title,
    DateTime? start,
    int? durationMinutes,
    String? category,
    String? note,
    TaskStatus? status,
    int? rescheduleCount,
  }) {
    return Task(
      id: id,
      title: title ?? this.title,
      start: start ?? this.start,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      category: category ?? this.category,
      note: note ?? this.note,
      status: status ?? this.status,
      rescheduleCount: rescheduleCount ?? this.rescheduleCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'start': start.toIso8601String(),
        'durationMinutes': durationMinutes,
        'category': category,
        'note': note,
        'status': status.name,
        'rescheduleCount': rescheduleCount,
      };

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String,
      title: json['title'] as String,
      start: DateTime.parse(json['start'] as String),
      durationMinutes: (json['durationMinutes'] as num).toInt(),
      category: json['category'] as String? ?? 'diger',
      note: json['note'] as String? ?? '',
      status: TaskStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => TaskStatus.pending,
      ),
      rescheduleCount: (json['rescheduleCount'] as num?)?.toInt() ?? 0,
    );
  }
}
