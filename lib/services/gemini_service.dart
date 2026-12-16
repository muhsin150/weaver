// ============================================================================
// GEMINI SERVİSİ
// ----------------------------------------------------------------------------
// Gemini ile konuşan tek yer burası. İki işi var:
//   1) generatePlan  -> Kullanıcının yazdığı sorumluluklardan yeni plan üretir.
//   2) reschedule    -> Yapılamayan görevleri kalan zamana yeniden yerleştirir.
//
// Neden resmi SDK yerine düz HTTP kullandık?
//   Gemini'nin REST API'si sade ve kararlı. Ek paket bağımlılığı olmadan,
//   ne gönderip ne aldığımızı tam olarak görebiliyoruz.
//
// Cevabın formatını "responseSchema" ile zorunlu kılıyoruz. Böylece Gemini
// her zaman bizim beklediğimiz JSON yapısında cevap veriyor.
// ============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';
import '../models/plan.dart';
import '../models/task.dart';
import 'demo_planner.dart';

/// Kullanıcıya gösterilebilecek, anlaşılır hata mesajı taşıyan istisna.
class PlanningException implements Exception {
  final String message;
  PlanningException(this.message);

  @override
  String toString() => message;
}

/// Gemini'den gelen sonucun işlenmiş hali.
class PlanResult {
  final String summary;
  final List<Task> tasks;

  /// Yeniden planlamada: tasks[i] görevi, gönderdiğimiz listedeki hangi
  /// eski görevden geldi? (Bilinmiyorsa null.) tasks ile aynı uzunluktadır.
  final List<int?> sourceIndexes;

  PlanResult(this.summary, this.tasks, this.sourceIndexes);
}

class GeminiService {
  // Kategori anahtarları (tema dosyasındaki renklerle aynı olmalı).
  static const _categories = [
    'is', 'okul', 'saglik', 'ev', 'sosyal', 'kisisel', 'diger'
  ];

  // --------------------------------------------------------------------------
  // 1) YENİ PLAN OLUŞTURMA
  // --------------------------------------------------------------------------
  Future<PlanResult> generatePlan({
    required String input,
    required DateTime startDate,
    required DateTime endDate,
    PlanPace pace = PlanPace.balanced,
  }) async {
    if (!ApiConfig.hasApiKey) {
      await Future.delayed(const Duration(milliseconds: 2800));
      return DemoPlanner.generatePlan(
        input: input,
        startDate: startDate,
        endDate: endDate,
        pace: pace,
      );
    }

    final now = DateTime.now();

    final userPrompt = '''
${_timeContext(now, startDate, endDate)}
${_paceInstruction(pace)}

KULLANICININ SORUMLULUKLARI:
"""
$input
"""

Bu sorumlulukları yukarıdaki tarih aralığına, seçilen tempoya uyarak gün gün ve saat saat planla.
''';

    return _request(
      userPrompt,
      startDate: startDate,
      endDate: endDate,
      fallbackBuilder: () => DemoPlanner.generatePlan(
        input: input,
        startDate: startDate,
        endDate: endDate,
        pace: pace,
      ),
    );
  }

  // --------------------------------------------------------------------------
  // 2) YENİDEN PLANLAMA
  // --------------------------------------------------------------------------
  /// [unfinished]: çarpı atılan veya zamanı geçip işaretlenmeyen + henüz
  ///               zamanı gelmemiş tüm bitmemiş görevler.
  /// [doneTitles]: tamamlanan görevler (tekrar planlanmasın diye bilgi amaçlı).
  Future<PlanResult> reschedule({
    required List<Task> unfinished,
    required List<String> doneTitles,
    required DateTime startDate,
    required DateTime endDate,
    PlanPace pace = PlanPace.balanced,
  }) async {
    if (!ApiConfig.hasApiKey) {
      await Future.delayed(const Duration(milliseconds: 2400));
      return DemoPlanner.reschedule(
        unfinished: unfinished,
        startDate: startDate,
        endDate: endDate,
        pace: pace,
      );
    }

    final now = DateTime.now();
    final timeFmt = DateFormat('d MMMM EEEE HH:mm', 'tr_TR');

    // Her görevi numaralı bir satır olarak yazıyoruz. Gemini cevabında
    // "sourceIndex" ile bu numarayı geri veriyor; böylece hangi yeni görevin
    // hangi eski görevden geldiğini bilip erteleme sayısını taşıyabiliyoruz.
    final lines = <String>[];
    for (var i = 0; i < unfinished.length; i++) {
      final t = unfinished[i];
      final state = t.status == TaskStatus.missed
          ? 'YAPILAMADI (kullanıcı çarpı attı)'
          : (t.isOverdue ? 'ZAMANI GEÇTİ, işaretlenmedi' : 'henüz zamanı gelmedi');
      lines.add('[$i] "${t.title}" | ${t.durationMinutes} dk | '
          'eski zamanı: ${timeFmt.format(t.start)} | durum: $state | '
          'ertelenme sayısı: ${t.rescheduleCount}');
    }

    final userPrompt = '''
${_timeContext(now, startDate, endDate)}
${_paceInstruction(pace)}

Kullanıcı bazı görevlerini yapamadı. Aşağıdaki bitmemiş görevlerin TAMAMINI
yukarıdaki tarih aralığına yeniden yerleştir.

BİTMEMİŞ GÖREVLER:
${lines.join('\n')}

ZATEN TAMAMLANMIŞ GÖREVLER (bunları tekrar planlama):
${doneTitles.isEmpty ? '(yok)' : doneTitles.map((e) => '- $e').join('\n')}

Ek kurallar:
- Her görevin cevabında "sourceIndex" alanına köşeli parantezdeki numarasını yaz.
- Bir görev 2 veya daha fazla kez ertelendiyse, onu daha küçük parçalara böl
  (her parça aynı sourceIndex'i alsın) veya günün daha verimli bir saatine al.
- Yapılamayan görevlere öncelik ver, ama günü aşırı doldurma.
- "summary" alanında kullanıcıyı suçlamadan, cesaret veren bir cümle yaz.
''';

    final result = await _request(
      userPrompt,
      startDate: startDate,
      endDate: endDate,
      fallbackBuilder: () => DemoPlanner.reschedule(
        unfinished: unfinished,
        startDate: startDate,
        endDate: endDate,
        pace: pace,
      ),
    );
    return result;
  }

  // --------------------------------------------------------------------------
  // ORTAK: Tarih/saat bağlamı
  // --------------------------------------------------------------------------
  /// Gemini bugünün tarihini bilmez; bu yüzden her istekte ona söylüyoruz.
  String _timeContext(DateTime now, DateTime start, DateTime end) {
    final full = DateFormat('d MMMM yyyy EEEE', 'tr_TR');
    final iso = DateFormat('yyyy-MM-dd');
    final hm = DateFormat('HH:mm');
    return '''
ŞU AN: ${full.format(now)}, saat ${hm.format(now)} (ISO tarih: ${iso.format(now)})
PLAN ARALIĞI: ${iso.format(start)} ile ${iso.format(end)} arası (iki gün de dahil)
BUGÜN İÇİN EN ERKEN BAŞLANGIÇ: ${hm.format(_earliestToday(now))}''';
  }

  /// Kullanıcının seçtiği tempo tercihine göre Gemini'ye planlama talimatı.
  String _paceInstruction(PlanPace pace) {
    switch (pace) {
      case PlanPace.calm:
        return 'TEMPO TERCİHİ: SAKİN — Görevler arasında 25-40 dakika nefes ve '
            'dinlenme payı bırak; çalışma oturumlarını 30-50 dakika ile sınırlı '
            'tut, günü sıkıştırma.';
      case PlanPace.balanced:
        return 'TEMPO TERCİHİ: DENGELİ — Görevler arasında 15-20 dakika nefes '
            'payı bırak; odak blokları ile dinlenme arasında sürdürülebilir bir '
            'denge kur.';
      case PlanPace.intense:
        return 'TEMPO TERCİHİ: YOĞUN — Görevler arasında 5-10 dakikalık kısa '
            'geçiş molaları bırak; 60-90 dakikalık derin odak blokları kur ve '
            'günü verimli, dolu bir akışla ör.';
    }
  }

  /// Bugün için en erken plan saati: şu andan 15 dk sonrası, 5 dakikaya yuvarlı.
  DateTime _earliestToday(DateTime now) {
    final t = now.add(const Duration(minutes: 15));
    final rounded = (t.minute / 5).ceil() * 5;
    return DateTime(t.year, t.month, t.day, t.hour).add(Duration(minutes: rounded));
  }

  // --------------------------------------------------------------------------
  // ORTAK: Sistem talimatı (Gemini'nin "kişiliği" ve kuralları)
  // --------------------------------------------------------------------------
  static const String _systemInstruction = '''
Sen "Weaver" adlı bir planlama uygulamasının asistanısın. Kullanıcının
sorumluluklarını gerçekçi, dengeli ve uygulanabilir bir takvime dönüştürürsün.

KURALLAR:
1. Her görevi verilen PLAN ARALIĞI içindeki bir güne ve saate yerleştir.
2. Bugün için, "BUGÜN İÇİN EN ERKEN BAŞLANGIÇ" saatinden önceye görev koyma.
3. Kullanıcı aksini söylemedikçe görevleri 08:00 ile 23:00 arasına koy.
4. Görevler üst üste binmesin. Aralara 10-15 dakikalık nefes payı bırak.
5. Uzun ve zor işleri (ör. "tez yaz", "sınava çalış") 60-90 dakikalık
   parçalara böl ve günlere yay.
6. "Her gün", "haftada 3 kez" gibi tekrar eden işleri aralık boyunca tekrarla.
7. Kullanıcı bir saat veya gün belirttiyse ona kesinlikle uy.
8. Zor işleri sabah/öğleden önce, hafif işleri akşama koymayı tercih et.
9. "title" kısa ve net olsun (en fazla 6 kelime), Türkçe yaz.
10. "note" en fazla bir kısa cümle: işe yarar küçük bir ipucu. Gerek yoksa boş bırak.
11. "category" şunlardan biri olsun: is, okul, saglik, ev, sosyal, kisisel, diger.
12. "summary" 1-2 cümlelik, samimi ve sıcak bir özet olsun (emoji kullanma).
13. "date" formatı YYYY-MM-DD, "time" formatı HH:mm (24 saat).
''';

  /// Gemini'den istenen JSON yapısı.
  static final Map<String, dynamic> _responseSchema = {
    'type': 'OBJECT',
    'properties': {
      'summary': {'type': 'STRING'},
      'tasks': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'title': {'type': 'STRING'},
            'date': {'type': 'STRING'},
            'time': {'type': 'STRING'},
            'durationMinutes': {'type': 'INTEGER'},
            'category': {'type': 'STRING', 'enum': _categories},
            'note': {'type': 'STRING'},
            'sourceIndex': {'type': 'INTEGER'},
          },
          'required': ['title', 'date', 'time', 'durationMinutes', 'category'],
          'propertyOrdering': [
            'title', 'date', 'time', 'durationMinutes', 'category', 'note',
            'sourceIndex'
          ],
        },
      },
    },
    'required': ['summary', 'tasks'],
    'propertyOrdering': ['summary', 'tasks'],
  };

  // --------------------------------------------------------------------------
  // ORTAK: İsteği gönder, cevabı işle
  // --------------------------------------------------------------------------
  Future<PlanResult> _request(
    String userPrompt, {
    required DateTime startDate,
    required DateTime endDate,
    PlanResult Function()? fallbackBuilder,
  }) async {
    if (!ApiConfig.hasApiKey) {
      throw PlanningException(
          'API anahtarı henüz eklenmemiş. lib/config/api_config.dart dosyasına '
          'Gemini anahtarını yazman gerekiyor.');
    }

    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': _systemInstruction}
        ]
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': userPrompt}
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.6,
        'responseMimeType': 'application/json',
        'responseSchema': _responseSchema,
      },
    });

    final models = [ApiConfig.geminiModel, ...ApiConfig.fallbackModels];
    PlanningException? lastError;

    for (final model in models) {
      try {
        final response = await _post(body, model: model);
        if (response.statusCode == 200) {
          return _parse(response.body, startDate: startDate, endDate: endDate);
        }
        if (response.statusCode == 503 ||
            response.statusCode == 500 ||
            response.statusCode == 429 ||
            response.statusCode == 404) {
          lastError = PlanningException(_friendlyHttpError(response));
          continue;
        }
        throw PlanningException(_friendlyHttpError(response));
      } on PlanningException catch (e) {
        // Zaman aşımı veya ağ sorunuysa yedek modeli dene; API/yetki hatalarını durdur.
        final msg = e.message;
        final isNetworkOrTimeout = msg.contains('gecikti') ||
            msg.contains('ulaşılamadı') ||
            msg.contains('yoğun') ||
            msg.contains('kota') ||
            msg.contains('bulunamadı');
        if (!isNetworkOrTimeout) rethrow;
        lastError = e;
      }
    }

    // Tüm çevrimiçi modeller geçici olarak meşgulse kullanıcıyı kilitlemeden yerel motorla ör.
    if (fallbackBuilder != null) {
      return fallbackBuilder();
    }
    throw lastError ??
        PlanningException('Gemini şu an çok yoğun. Birkaç saniye sonra tekrar dene.');
  }

  Future<http.Response> _post(String body, {required String model}) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '$model:generateContent',
    );
    try {
      return await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': ApiConfig.geminiApiKey,
            },
            body: body,
          )
          .timeout(ApiConfig.requestTimeout);
    } on TimeoutException {
      throw PlanningException(
          'Gemini cevap vermekte gecikti. Biraz sonra tekrar dene.');
    } catch (_) {
      throw PlanningException(
          'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.');
    }
  }

  /// HTTP hata kodlarını kullanıcı dostu mesajlara çevirir.
  String _friendlyHttpError(http.Response r) {
    switch (r.statusCode) {
      case 400:
        if (r.body.contains('API_KEY_INVALID') || r.body.contains('API key')) {
          return 'API anahtarı geçersiz. Yeni bir anahtar ekleyip tekrar dene.';
        }
        return 'İstek anlaşılamadı. Metni biraz sadeleştirip tekrar dene.';
      case 401:
      case 403:
        return 'API anahtarının bu işlem için izni yok. Anahtarı kontrol et.';
      case 402:
        return 'API hesabının ön ödemeli kredisi tükenmiş. Google AI Studio\'dan projeni kontrol et.';
      case 404:
        return 'Gemini modeli bulunamadı. api_config.dart içindeki model adını kontrol et.';
      case 429:
        return 'Çok fazla istek gönderildi veya kota doldu. Bir dakika sonra tekrar dene.';
      case 500:
      case 503:
        return 'Gemini şu an çok yoğun. Birkaç saniye sonra tekrar dene.';
      default:
        return 'Beklenmeyen bir hata oluştu (kod ${r.statusCode}). Tekrar dene.';
    }
  }

  /// Gemini'nin cevabını Task listesine çevirir. Hatalı satırları atlar.
  PlanResult _parse(
    String raw, {
    required DateTime startDate,
    required DateTime endDate,
  }) {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;

      // Güvenlik filtresine takıldıysa
      final feedback = decoded['promptFeedback'] as Map<String, dynamic>?;
      if (feedback?['blockReason'] != null) {
        throw PlanningException(
            'Bu metin işlenemedi. Lütfen farklı bir şekilde yazmayı dene.');
      }

      final candidates = decoded['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) {
        throw PlanningException('Gemini boş cevap verdi. Tekrar dene.');
      }

      // Cevap metni bir veya birden fazla "part" içinde gelebilir.
      final parts = (candidates.first['content']?['parts'] as List?) ?? [];
      final text = parts
          .where((p) => p['thought'] != true)
          .map((p) => p['text'] ?? '')
          .join();

      final data = jsonDecode(text) as Map<String, dynamic>;
      final summary = (data['summary'] as String?)?.trim() ?? '';
      final rawTasks = (data['tasks'] as List?) ?? [];

      final lastMoment = endDate.add(const Duration(days: 1));
      final idBase = DateTime.now().microsecondsSinceEpoch;
      // Her görevi, geldiği eski görevin numarasıyla birlikte tutuyoruz.
      final pairs = <(Task, int?)>[];

      for (var i = 0; i < rawTasks.length; i++) {
        final m = rawTasks[i] as Map<String, dynamic>;
        final start = _parseDateTime(m['date'], m['time']);
        if (start == null) continue; // tarihi bozuksa atla
        if (start.isBefore(startDate) || !start.isBefore(lastMoment)) continue;

        final title = (m['title'] as String?)?.trim() ?? '';
        if (title.isEmpty) continue;

        final cat = m['category'] as String? ?? 'diger';
        final task = Task(
          id: '$idBase-$i',
          title: title,
          start: start,
          // Süreyi 5 dk ile 8 saat arasında tutuyoruz (saçma değerlere karşı).
          durationMinutes:
              ((m['durationMinutes'] as num?)?.toInt() ?? 30).clamp(5, 480),
          category: _categories.contains(cat) ? cat : 'diger',
          note: (m['note'] as String?)?.trim() ?? '',
        );
        pairs.add((task, (m['sourceIndex'] as num?)?.toInt()));
      }

      if (pairs.isEmpty) {
        throw PlanningException(
            'Gemini geçerli bir plan oluşturamadı. Sorumluluklarını biraz daha '
            'açık yazıp tekrar dene.');
      }

      pairs.sort((a, b) => a.$1.start.compareTo(b.$1.start));
      return PlanResult(
        summary,
        pairs.map((p) => p.$1).toList(),
        pairs.map((p) => p.$2).toList(),
      );
    } on PlanningException {
      rethrow;
    } catch (_) {
      throw PlanningException(
          'Gemini\'nin cevabı okunamadı. Lütfen tekrar dene.');
    }
  }

  /// "2026-10-14" ve "18:30" metinlerini DateTime'a çevirir. Bozuksa null döner.
  DateTime? _parseDateTime(dynamic date, dynamic time) {
    if (date is! String || time is! String) return null;
    final d = DateTime.tryParse(date.trim());
    final hm = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(time.trim());
    if (d == null || hm == null) return null;
    final h = int.parse(hm.group(1)!);
    final min = int.parse(hm.group(2)!);
    if (h > 23 || min > 59) return null;
    return DateTime(d.year, d.month, d.day, h, min);
  }
}
