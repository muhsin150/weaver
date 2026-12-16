// ============================================================================
// DEMO PLANLAYICI TESTLERİ
// ----------------------------------------------------------------------------
// API anahtarı olmadan çalışan planlayıcının saatleri doğru seçtiğini,
// görevleri çakıştırmadığını ve kategorileri doğru bulduğunu kontrol eder.
// [now] parametresiyle "saat 14:42'de" veya "gece 22:30'da" plan yapılmış
// gibi davranıp sonuçları doğruluyoruz.
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:weave/models/task.dart';
import 'package:weave/services/demo_planner.dart';

void main() {
  final today = DateTime(2026, 10, 21);
  final tomorrow = today.add(const Duration(days: 1));

  Task missed(int i) => Task(
        id: 'old-$i',
        title: 'Görev $i',
        start: today.subtract(const Duration(days: 1)).add(Duration(hours: 9 + i)),
        durationMinutes: 30,
        status: TaskStatus.missed,
      );

  group('Saat seçimi', () {
    test('Yeniden planlama geçmiş saate görev koymaz', () {
      final now = DateTime(2026, 10, 21, 14, 42);
      final r = DemoPlanner.reschedule(
        unfinished: List.generate(4, missed),
        startDate: today,
        endDate: today,
        now: now,
      );
      expect(r.tasks, hasLength(4));
      for (final t in r.tasks) {
        expect(t.start.isAfter(now), isTrue, reason: '${t.start} geçmişte');
      }
    });

    test('Gece geç saatte yapılan plan da geçmişe düşmez', () {
      final now = DateTime(2026, 10, 21, 22, 30);
      final r = DemoPlanner.generatePlan(
        input: 'kitap oku, faturaları öde',
        startDate: today,
        endDate: today,
        now: now,
      );
      expect(r.tasks, hasLength(2));
      for (final t in r.tasks) {
        expect(t.start.isAfter(now), isTrue, reason: '${t.start} geçmişte');
        expect(t.start.day, today.day, reason: 'görev bugünün dışına taştı');
      }
    });

    test('Bugün dolarsa görevler yarına taşar', () {
      final now = DateTime(2026, 10, 21, 22, 30);
      final r = DemoPlanner.generatePlan(
        input: 'a işi, b işi, c işi, d işi',
        startDate: today,
        endDate: tomorrow,
        now: now,
      );
      for (final t in r.tasks) {
        expect(t.start.isAfter(now), isTrue);
      }
    });

    test('Kalabalık bir günde iki görev aynı saate konmaz', () {
      final r = DemoPlanner.generatePlan(
        input: List.generate(9, (i) => 'görev ${i + 1}').join(', '),
        startDate: tomorrow,
        endDate: tomorrow,
        now: DateTime(2026, 10, 21, 9),
      );
      final starts = r.tasks.map((t) => t.start).toList();
      expect(starts.toSet(), hasLength(starts.length));
    });

    test('Aynı gündeki görevler birbirinin üstüne binmez', () {
      final r = DemoPlanner.generatePlan(
        input: List.generate(11, (i) => 'fizik çalış ${i + 1}').join(', '),
        startDate: tomorrow,
        endDate: tomorrow,
        now: DateTime(2026, 10, 21, 9),
      );
      final sorted = [...r.tasks]..sort((a, b) => a.start.compareTo(b.start));
      for (var i = 1; i < sorted.length; i++) {
        expect(
          sorted[i].start.isBefore(sorted[i - 1].end),
          isFalse,
          reason: '${sorted[i - 1].start} ile ${sorted[i].start} çakışıyor',
        );
      }
    });
  });

  group('Kategori ve başlık', () {
    Map<String, Task> plan(String input) {
      final r = DemoPlanner.generatePlan(
        input: input,
        startDate: tomorrow,
        endDate: tomorrow,
        now: DateTime(2026, 10, 21, 9),
      );
      return {for (final t in r.tasks) t.title: t};
    }

    test('"Çalışma masamı toparla" ev işidir, ders değil', () {
      final t = plan('çalışma masamı toparla');
      expect(t.values.single.category, 'ev');
    });

    test('"Odak" kelimesi "oda" yüzünden ev işi sayılmaz', () {
      final t = plan('odak çalışması');
      expect(t.values.single.category, 'okul');
    });

    test('"Evrak" kelimesi "ev" yüzünden ev işi sayılmaz', () {
      final t = plan('evrak hazırla');
      expect(t.values.single.category, isNot('ev'));
    });

    test('Temel kategoriler doğru bulunur', () {
      final t = plan(
        'bitirme tezi literatür taraması, 30 dk koşu, toplantı hazırlığı, '
        'annemleri ziyaret et, kitap oku',
      );
      expect(t['Bitirme tezi literatür taraması']!.category, 'okul');
      expect(t['30 dk koşu']!.category, 'saglik');
      expect(t['Toplantı hazırlığı']!.category, 'is');
      expect(t['Annemleri ziyaret et']!.category, 'sosyal');
      expect(t['Kitap oku']!.category, 'kisisel');
    });

    test('"Her gün" kalıbı başlıktan temizlenir', () {
      final t = plan('Her gün 30 dk spor');
      expect(t.keys.single, '30 dk spor');
    });

    test('Türkçe ilk harf doğru büyütülür', () {
      final t = plan('ilaçları al');
      expect(t.keys.single, 'İlaçları al');
    });
  });
}
