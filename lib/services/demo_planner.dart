// ============================================================================
// DEMO PLANLAYICI (API Anahtarı Yokken Çalışan Akıllı Örnek Motoru)
// ----------------------------------------------------------------------------
// Henüz bir Gemini API anahtarı girilmemişken uygulamanın tüm özelliklerinin
// (plan oluşturma, günlere yayma, tik/çarpı atma ve yeniden planlama)
// kesintisiz denenebilmesini sağlar.
//
// Kullanıcının yazdığı metni cümle/virgül bazında çözümler, anahtar
// kelimelerden kategori, süre ve ipucu notu çıkarır ve seçilen gün aralığına
// dengeli saatlerle yerleştirir.
//
// Önemli kurallar:
//   - Bugüne ASLA şu andan önceki bir saate görev konmaz. (Aksi hâlde görev
//     daha oluşturulurken "zamanı geçti" sayılır ve yeniden planlama uyarısı
//     sonsuz döngüye girer.)
//   - Aynı güne iki görev aynı saate konmaz; gün dolarsa görev bir sonraki
//     uygun güne taşar.
//   - [now] parametresi testlerde "saat 22:30'da plan yapılırsa ne olur?"
//     gibi durumları denemek içindir; normalde boş bırakılır.
// ============================================================================

import '../models/plan.dart';
import '../models/task.dart';
import 'gemini_service.dart';

class DemoPlanner {
  /// Gün içi saat dilimleri. Önce aralıklı "ana" saatler doldurulur, gün
  /// kalabalıklaşırsa aradaki boşluklar (08:15, 12:45...) kullanılır.
  /// En uzun demo görevi 60 dk olduğu için bu saatler birbirine binmez.
  static const _baseSlots = [
    (9, 30),
    (11, 30),
    (14, 0),
    (16, 30),
    (19, 0),
    (21, 0),
    (8, 15),
    (12, 45),
    (15, 15),
    (17, 45),
    (22, 15),
  ];

  /// Kullanıcının yazdığı metinden gerçekçi bir takvim üretir.
  static PlanResult generatePlan({
    required String input,
    required DateTime startDate,
    required DateTime endDate,
    PlanPace pace = PlanPace.balanced,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final dayCount = endDate.difference(startDate).inDays + 1;
    final rawItems = _splitInput(input);
    final idBase = clock.microsecondsSinceEpoch;
    final slots = _SlotBook(startDate, dayCount, clock);

    final tasks = <Task>[];
    var counter = 0;

    void addTaskOnDay(int dayIdx, _AnalyzedItem item, {String? customTitle}) {
      // Sakin tempoda uzun oturumlar 45 dakika ile sınırlandırılır.
      final duration =
          (pace == PlanPace.calm && item.duration > 45) ? 45 : item.duration;
      tasks.add(
        Task(
          id: '$idBase-${counter++}',
          title: customTitle ?? item.title,
          start: slots.take(dayIdx),
          durationMinutes: duration,
          category: item.category,
          note: item.note,
        ),
      );
    }

    for (var i = 0; i < rawItems.length; i++) {
      final text = rawItems[i];
      final lower = _trLower(text);
      final analyzed = _analyzeItem(text);

      if (dayCount > 1 &&
          (lower.contains('her gün') || lower.contains('her sabah'))) {
        // Her güne yerleştir (en fazla 7 gün, demo planı kalabalıklaşmasın)
        final limit = dayCount > 7 ? 7 : dayCount;
        for (var d = 0; d < limit; d++) {
          addTaskOnDay(d, analyzed);
        }
      } else if (dayCount >= 3 &&
          (lower.contains('haftada 3') ||
              lower.contains('sınav') ||
              lower.contains('tez') ||
              lower.contains('proje'))) {
        // Önemli çalışmaları veya haftada 3 kez olanları günlere yay
        final step = (dayCount / 3).floor().clamp(1, 3);
        for (var s = 0; s < 3 && s * step < dayCount; s++) {
          final suffix = (lower.contains('sınav') || lower.contains('tez'))
              ? ' (${s + 1}. Bölüm)'
              : '';
          addTaskOnDay(
            s * step,
            analyzed,
            customTitle: '${analyzed.title}$suffix',
          );
        }
      } else {
        // Görevleri günlere dengeli dağıt
        addTaskOnDay(i % dayCount, analyzed);
      }
    }

    tasks.sort((a, b) => a.start.compareTo(b.start));

    final summary = _summaryForPace(pace, dayCount, tasks.length);

    return PlanResult(summary, tasks, List<int?>.filled(tasks.length, null));
  }

  static String _summaryForPace(PlanPace pace, int dayCount, int taskCount) {
    switch (pace) {
      case PlanPace.calm:
        return dayCount == 1
            ? 'Sakin bir ritimle, bol nefes ve dinlenme aralıkları bırakarak '
                '$taskCount görevi güne yerleştirdim.'
            : 'Sorumluluklarını $dayCount güne sakin ve yormayan bir tempoyla '
                'yaydım; her işin arasında rahatça nefes alabilirsin.';
      case PlanPace.balanced:
        return dayCount == 1
            ? 'Günün temposunu yormayacak şekilde, odak ve dinlenme aralıklarıyla '
                '$taskCount görevi saatlere yerleştirdim.'
            : 'Sorumluluklarını $dayCount güne dengeli biçimde yaydım; zor işleri '
                'zihnin en açık olduğu saatlere, hafif işleri akşama bıraktım.';
      case PlanPace.intense:
        return dayCount == 1
            ? 'Yüksek odak ve kısa geçiş molalarıyla $taskCount görevi en '
                'verimli saatlere sırayla ördüm.'
            : 'Sorumluluklarını $dayCount güne yoğun ve tempolu bir akışla '
                'planladım; derin odak bloklarını art arda değerlendirebilirsin.';
    }
  }

  /// Yapılamayan ve kalan görevleri, ŞU ANDAN sonraki boş saatlere yeniden
  /// yerleştirir.
  static PlanResult reschedule({
    required List<Task> unfinished,
    required DateTime startDate,
    required DateTime endDate,
    PlanPace pace = PlanPace.balanced,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final dayCount = endDate.difference(startDate).inDays + 1;
    final idBase = clock.microsecondsSinceEpoch;
    final slots = _SlotBook(startDate, dayCount, clock);

    final pairs = <(Task, int?)>[];

    // Önce çarpı atılanları (missed), sonra diğerlerini sırala
    final indexed = <(int, Task)>[
      for (var i = 0; i < unfinished.length; i++) (i, unfinished[i]),
    ]..sort((a, b) {
        final aMissed = a.$2.status == TaskStatus.missed ? 0 : 1;
        final bMissed = b.$2.status == TaskStatus.missed ? 0 : 1;
        return aMissed.compareTo(bMissed);
      });

    var counter = 0;
    for (var k = 0; k < indexed.length; k++) {
      final (srcIdx, old) = indexed[k];

      final wasMissed = old.status == TaskStatus.missed || old.isOverdue;
      var newDuration = (wasMissed && old.durationMinutes >= 60)
          ? (old.durationMinutes * 0.75).round()
          : old.durationMinutes;
      if (pace == PlanPace.calm && newDuration > 45) {
        newDuration = 45;
      }

      final newNote = wasMissed
          ? 'Daha rahat tamamlayabilmen için yeni bir saate alındı.'
          : old.note;

      pairs.add((
        Task(
          id: '$idBase-r${counter++}',
          title: old.title,
          start: slots.take(k % dayCount),
          durationMinutes: newDuration,
          category: old.category,
          note: newNote,
        ),
        srcIdx,
      ));
    }

    pairs.sort((a, b) => a.$1.start.compareTo(b.$1.start));

    const summary =
        'Hiç sorun değil; yetişmeyen işleri nefes payı bırakarak yeni saatlere '
        'yerleştirdim. Küçük adımlarla devam edebilirsin.';

    return PlanResult(
      summary,
      pairs.map((p) => p.$1).toList(),
      pairs.map((p) => p.$2).toList(),
    );
  }

  /// Bir gün için kullanılabilir saatleri sırasıyla döndürür.
  /// Gün bugünse, şu andan (+10 dk) önceki saatler elenir; gün neredeyse
  /// bittiyse gece yarısına kadar 45 dakikalık ek aralıklar açılır.
  static List<DateTime> _slotsFor(DateTime day, DateTime now) {
    final all = [
      for (final (h, m) in _baseSlots)
        DateTime(day.year, day.month, day.day, h, m),
    ];
    if (!_sameDay(day, now)) return all;

    final earliest = now.add(const Duration(minutes: 10));
    final future = all.where((t) => t.isAfter(earliest)).toList();

    // Ana saatlerin sonrasına, gece yarısına kadar ek yer aç.
    final midnight =
        DateTime(day.year, day.month, day.day).add(const Duration(days: 1));
    var t = _roundUp(now.add(const Duration(minutes: 15)), 15);
    if (future.isNotEmpty) {
      final latest = future.reduce((a, b) => a.isAfter(b) ? a : b);
      final afterLatest = latest.add(const Duration(minutes: 75));
      if (afterLatest.isAfter(t)) t = afterLatest;
    }
    while (t.add(const Duration(minutes: 30)).isBefore(midnight)) {
      future.add(t);
      t = t.add(const Duration(minutes: 45));
    }
    return future;
  }

  static DateTime _roundUp(DateTime t, int minutes) {
    final base = DateTime(t.year, t.month, t.day, t.hour);
    final m = ((t.minute + (t.second > 0 ? 1 : 0)) / minutes).ceil() * minutes;
    return base.add(Duration(minutes: m));
  }

  /// Metni virgül, noktalı virgül, nokta ve satır sonlarına göre maddelere ayırır.
  static List<String> _splitInput(String input) {
    final parts = input
        .split(RegExp(r'[,\n;.]'))
        .map((s) => s.trim())
        .where((s) => s.length >= 2)
        .toList();
    return parts.isEmpty ? [input.trim()] : parts;
  }

  // --------------------------------------------------------------------------
  // KATEGORİ TESPİTİ
  // --------------------------------------------------------------------------
  // Kelimeler tek tek karşılaştırılır. Normal anahtarlar "kelime bununla
  // başlıyor mu?" diye bakılır (ör. "spor" -> "sporu"). Başında "=" olanlar
  // ise kelimenin TAM eşleşmesi gerekir; böylece kısa kelimeler başka
  // kelimelerin içinde yakalanmaz ("oda" -> "odak", "ev" -> "evrak" gibi).
  // Sıra önemlidir: önce en belirgin kategoriler kontrol edilir.

  static const _okulWords = [
    'sınav', 'ders', 'tez', 'ödev', 'fizik', 'matematik', 'kimya', 'biyoloji',
    'okul', 'vize', 'final', 'literatür', 'ünite',
  ];
  static const _saglikWords = [
    'spor', 'koşu', 'yürüyüş', 'antrenman', 'yoga', 'egzersiz', 'pilates',
    'fitness', 'yüzme', 'bisiklet',
  ];
  static const _isWords = [
    'rapor', 'sunum', 'toplantı', 'mail', 'posta', 'proje', 'müşteri',
    '=iş', '=işi', '=işleri',
  ];
  static const _evWords = [
    'topla', 'toparla', 'temiz', 'fatura', 'market', 'alışveriş', 'çamaşır',
    'bulaşık', 'yemek',
    '=ev', '=evi', '=eve', '=evde', '=evin',
    '=oda', '=odam', '=odamı', '=odayı', '=odanı',
  ];
  static const _sosyalWords = [
    'anne', 'baba', 'aile', 'arkadaş', 'ziyaret', 'kahve', 'buluş', 'doğum',
    '=ara', 'arayıp', 'arayacağım',
  ];
  static const _kisiselWords = [
    'kitap', 'okuma', 'meditasyon', 'günlük', 'hobi', 'resim', 'müzik',
    'gitar', '=oku',
  ];

  static _AnalyzedItem _analyzeItem(String raw) {
    final words = _words(_trLower(raw));
    final title = _cleanTitle(raw);

    if (_matches(words, _okulWords)) {
      return _AnalyzedItem(
        title: title,
        category: 'okul',
        duration: 60,
        note: '25 dk odak + 5 dk kısa mola ile ilerle.',
      );
    }
    if (_matches(words, _saglikWords)) {
      return _AnalyzedItem(
        title: title,
        category: 'saglik',
        duration: 40,
        note: 'Başlamadan önce 5 dakika ısınmayı unutma.',
      );
    }
    if (_matches(words, _isWords)) {
      return _AnalyzedItem(
        title: title,
        category: 'is',
        duration: 50,
        note: 'Önce ana başlıkları çıkar, detayları sonra doldur.',
      );
    }
    if (_matches(words, _evWords)) {
      return _AnalyzedItem(
        title: title,
        category: 'ev',
        duration: 35,
        note: 'Sevdiğin bir çalma listesi açarak başla.',
      );
    }
    if (_matches(words, _sosyalWords)) {
      return _AnalyzedItem(
        title: title,
        category: 'sosyal',
        duration: 45,
        note: 'Günün temposunda keyifli bir mola.',
      );
    }
    if (_matches(words, _kisiselWords)) {
      return _AnalyzedItem(
        title: title,
        category: 'kisisel',
        duration: 35,
        note: 'Bildirimleri sessize alıp kendine vakit ayır.',
      );
    }
    // Genel "çalış" en sona bırakıldı: "çalışma masamı toparla" gibi
    // cümleler yukarıda "ev" olarak yakalanmış olur.
    if (_matches(words, const ['çalış'])) {
      return _AnalyzedItem(
        title: title,
        category: 'okul',
        duration: 60,
        note: '25 dk odak + 5 dk kısa mola ile ilerle.',
      );
    }
    return _AnalyzedItem(
      title: title,
      category: 'diger',
      duration: 40,
      note: 'Tek seferde bitirmeye odaklan.',
    );
  }

  static List<String> _words(String lower) => lower
      .split(RegExp(r'[^a-zçğıöşü0-9]+'))
      .where((w) => w.isNotEmpty)
      .toList();

  static bool _matches(List<String> words, List<String> keys) {
    for (final w in words) {
      for (final k in keys) {
        if (k.startsWith('=')) {
          if (w == k.substring(1)) return true;
        } else if (w.startsWith(k)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Başlıktan "her gün", "haftada 3 gün", "lazım" gibi kalıpları temizler.
  /// (Dart'taki \b, "ü" gibi Türkçe harfleri tanımadığı için boşluk ile
  /// kontrol ediyoruz.)
  static String _cleanTitle(String raw) {
    var s = raw
        .replaceAll(
          RegExp(
            r'(^|\s)(her gün|her sabah|her akşam|haftada \d+ (gün|kez|kere))(?=\s|$)',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(r'\s(lazım|gerekiyor|gerek)$', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.isEmpty) s = raw.trim();
    return _trUpperFirst(s);
  }

  /// Türkçe'ye uygun küçük harf (İ -> i, I -> ı).
  static String _trLower(String s) =>
      s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  /// Türkçe'ye uygun ilk harf büyütme (i -> İ, ı -> I).
  static String _trUpperFirst(String s) {
    if (s.isEmpty) return s;
    final first = switch (s[0]) {
      'i' => 'İ',
      'ı' => 'I',
      _ => s[0].toUpperCase(),
    };
    return first + s.substring(1);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Her gün için boş saatleri tutan küçük defter.
/// take() istenen günden bir saat verir; o gün doluysa sıradaki günlere bakar.
class _SlotBook {
  _SlotBook(this.startDate, this.dayCount, DateTime now)
      : _free = List.generate(
          dayCount,
          (d) => DemoPlanner._slotsFor(startDate.add(Duration(days: d)), now),
        );

  final DateTime startDate;
  final int dayCount;
  final List<List<DateTime>> _free;
  int _overflow = 0;

  DateTime take(int dayIdx) {
    final d0 = dayIdx.clamp(0, dayCount - 1);
    for (var k = 0; k < dayCount; k++) {
      final d = (d0 + k) % dayCount;
      if (_free[d].isNotEmpty) return _free[d].removeAt(0);
    }
    // Çok nadir: bütün günler tamamen doluysa gecenin geç saatlerine ekle.
    final day = startDate.add(Duration(days: d0));
    final minutes = (23 * 60 + 5 * _overflow++).clamp(0, 23 * 60 + 55);
    return DateTime(day.year, day.month, day.day).add(Duration(minutes: minutes));
  }
}

class _AnalyzedItem {
  final String title;
  final String category;
  final int duration;
  final String note;

  _AnalyzedItem({
    required this.title,
    required this.category,
    required this.duration,
    required this.note,
  });
}
