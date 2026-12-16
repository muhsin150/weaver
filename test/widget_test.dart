// ============================================================================
// WEAVER — Birim ve Arayüz Testleri
// ----------------------------------------------------------------------------
// Uygulamanın temel ekranlarının, görev işaretleme (tik/çarpı) mantığının ve
// yeniden planlama uyarısının hatasız çalıştığını doğrular.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weave/animations/drawn_mark.dart';
import 'package:weave/main.dart';
import 'package:weave/models/plan.dart';
import 'package:weave/models/task.dart';
import 'package:weave/services/storage_service.dart';
import 'package:weave/state/plan_controller.dart';
import 'package:weave/widgets/thinking_overlay.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('Plan yokken yazma ekranı açılır', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final controller = PlanController();
    await controller.load();

    await tester.pumpWidget(WeaveApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Weaver'), findsOneWidget);
    expect(find.text('Aklında neler var?'), findsOneWidget);
    // Süre, tempo ve aksiyon butonu kaydırmadan doğrudan görünür olmalı.
    expect(find.text('Sakin'), findsOneWidget);
    expect(find.text('Dengeli'), findsOneWidget);
    expect(find.text('Yoğun'), findsOneWidget);
    expect(find.text('Planımı ör'), findsOneWidget);

    await tester.tap(find.text('Sakin'));
    await tester.pumpAndSettle();
    expect(find.text('Bol molalı, ferah ritim'), findsOneWidget);

    // İkincil ilham bölümü aşağı kaydırınca görünür.
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pump();
    expect(find.text('İlham al'), findsOneWidget);
    expect(find.text('Dengeli Bir Gün'), findsOneWidget);
  });

  test('Plan JSON dönüşümü pace değerini korur ve eksikse dengeli seçer', () {
    final day = DateTime(2026, 12, 14);
    final intense = Plan(
      startDate: day,
      endDate: day,
      originalInput: 'Sınava çalış',
      summary: 'Yoğun akış',
      tasks: const [],
      pace: PlanPace.intense,
    );

    final restored = Plan.fromJson(intense.toJson());
    expect(restored.pace, PlanPace.intense);

    final legacyJson = Map<String, dynamic>.from(intense.toJson())..remove('pace');
    final legacyRestored = Plan.fromJson(legacyJson);
    expect(legacyRestored.pace, PlanPace.balanced);
  });

  testWidgets('Kayıtlı plan varken takvim açılır, tik ve çarpı çalışır',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tomorrow = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final samplePlan = Plan(
      startDate: tomorrow,
      endDate: tomorrow,
      originalInput: 'Spor yap, kitap oku',
      summary: 'Dengeli ve sakin bir gün.',
      tasks: [
        Task(
          id: 't1',
          title: '30 dakika yürüyüş',
          start: tomorrow.add(const Duration(hours: 10)),
          durationMinutes: 30,
          category: 'saglik',
          note: 'Su almayı unutma',
        ),
        Task(
          id: 't2',
          title: 'Kitap okuma saati',
          start: tomorrow.add(const Duration(hours: 20)),
          durationMinutes: 45,
          category: 'kisisel',
        ),
      ],
    );

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.savePlan(samplePlan);

    final controller = PlanController(storage: storage);
    await controller.load();

    await tester.pumpWidget(WeaveApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('30 dakika yürüyüş'), findsWidgets);
    expect(find.text('Odaklan'), findsOneWidget);
    expect(find.text('Kitap okuma saati'), findsOneWidget);
    expect(find.text('0/2 görev tamamlandı'), findsOneWidget);
    expect(find.text('Kalanları yeniden ör'), findsNothing);

    // İlk göreve tik at
    final buttons = find.byType(DrawnMarkButton);
    await tester.tap(buttons.at(0));
    await tester.pumpAndSettle();
    expect(controller.plan!.tasks[0].status, TaskStatus.done);
    expect(find.text('1/2 görev tamamlandı'), findsOneWidget);

    // İkinci göreve çarpı at -> yeniden planlama çubuğu belirmeli
    await tester.tap(buttons.at(3));
    await tester.pumpAndSettle();
    expect(controller.plan!.tasks[1].status, TaskStatus.missed);
    expect(find.text('Kalanları yeniden ör'), findsOneWidget);
  });

  testWidgets(
      'Yeni plan ekranına geçilince eski plan Son Planların kartında saklanır ve tek dokunuşla açılır',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tomorrow = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final savedPlan = Plan(
      id: 'plan_recent_1',
      startDate: tomorrow,
      endDate: tomorrow,
      originalInput: 'Sabah yürüyüşü, proje sunumu',
      summary: 'Sakin ve odaklı bir plan.',
      pace: PlanPace.calm,
      tasks: [
        Task(
          id: 't10',
          title: 'Sabah yürüyüşü',
          start: tomorrow.add(const Duration(hours: 9)),
          durationMinutes: 30,
          category: 'saglik',
        ),
      ],
    );

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.savePlan(savedPlan);

    final controller = PlanController(storage: storage);
    await controller.load();
    await controller.detachCurrentPlan();

    await tester.pumpWidget(WeaveApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pump();

    expect(find.text('Son Planların'), findsOneWidget);
    expect(find.text('Sabah yürüyüşü'), findsOneWidget);

    await tester.tap(find.text('Sabah yürüyüşü'));
    await tester.pumpAndSettle();

    expect(find.text('0/1 görev tamamlandı'), findsOneWidget);
    expect(find.text('Sabah yürüyüşü'), findsWidgets);

    // Odaklan butonuna basınca geri sayım penceresi açılır ve görev tamamlanabilir.
    await tester.tap(find.text('Odaklan'));
    await tester.pumpAndSettle();
    expect(find.text('Odak Oturumu'), findsOneWidget);
    await tester.tap(find.text('Tamamlandı'));
    await tester.pumpAndSettle();
    expect(controller.plan!.tasks.first.status, TaskStatus.done);
    expect(find.text('1/1 görev tamamlandı'), findsOneWidget);
  });

  test('PlanController.renamePlan özel ismi kaydeder ve yüklemede korur',
      () async {
    final day = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final plan = Plan(
      id: 'plan_rename_1',
      startDate: day,
      endDate: day,
      originalInput: 'Fizik çalış, koşu yap',
      summary: 'Test özeti',
      tasks: const [],
    );

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.savePlan(plan);

    final controller = PlanController(storage: storage);
    await controller.load();
    await controller.renamePlan('plan_rename_1', 'Final Haftası');

    expect(controller.plan!.displayTitle, 'Final Haftası');
    expect(controller.recentPlans.first.displayTitle, 'Final Haftası');

    final reloaded = PlanController(storage: storage);
    await reloaded.load();
    expect(reloaded.plan!.displayTitle, 'Final Haftası');
    expect(reloaded.recentPlans.first.displayTitle, 'Final Haftası');
  });

  testWidgets('ThinkingOverlay Gemini senin için düşünüyor metnini göstermez',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ThinkingOverlay()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Sorumluluklarını okuyorum'), findsOneWidget);
    expect(find.text('Gemini senin için düşünüyor'), findsNothing);
  });

  testWidgets('Planı bozmadan + butonuyla mevcut güne hızlı görev eklenir',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tomorrow = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final plan = Plan(
      id: 'plan_quick_add',
      startDate: tomorrow,
      endDate: tomorrow,
      originalInput: 'Spor yap',
      summary: 'Sade plan.',
      tasks: [
        Task(
          id: 't_qa_1',
          title: 'Sabah sporu',
          start: tomorrow.add(const Duration(hours: 9)),
          durationMinutes: 30,
          category: 'saglik',
        ),
      ],
    );

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.savePlan(plan);

    final controller = PlanController(storage: storage);
    await controller.load();

    await tester.pumpWidget(WeaveApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Görev ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Görev ekle'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Akşam esneme');
    await tester.pump();
    await tester.tap(find.text('Güne ekle'));
    await tester.pumpAndSettle();

    expect(controller.plan!.tasks.length, 2);
    expect(find.text('Akşam esneme'), findsWidgets);
  });

  test('postponeTaskToTomorrow görevi yarına taşır ve bitiş gününü uzatır',
      () async {
    final tomorrow = dateOnly(DateTime.now()).add(const Duration(days: 1));
    final plan = Plan(
      id: 'plan_postpone',
      startDate: tomorrow,
      endDate: tomorrow,
      originalInput: 'Rapor yaz',
      summary: 'Özet',
      tasks: [
        Task(
          id: 't_pp_1',
          title: 'Raporu bitir',
          start: tomorrow.add(const Duration(hours: 14)),
          durationMinutes: 45,
          category: 'is',
        ),
      ],
    );

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.savePlan(plan);

    final controller = PlanController(storage: storage);
    await controller.load();
    await controller.postponeTaskToTomorrow('t_pp_1');

    final moved = controller.plan!.tasks.first;
    expect(dateOnly(moved.start), tomorrow.add(const Duration(days: 1)));
    expect(moved.rescheduleCount, 1);
    expect(moved.status, TaskStatus.pending);
    expect(controller.plan!.endDate, tomorrow.add(const Duration(days: 1)));
  });

  testWidgets(
      'Takvim simgesi aylık takvimi açar, güne basınca görevleri gösterir ve aktiflikten çıkarma sonrası son planı esas alır',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final today = dateOnly(DateTime.now());
    final targetDay = today.day < 28
        ? today.add(const Duration(days: 1))
        : today.subtract(const Duration(days: 1));

    final plan = Plan(
      id: 'plan_cal_1',
      title: 'Aralık Programı',
      startDate: targetDay,
      endDate: targetDay,
      originalInput: 'Matematik çalış',
      summary: 'Odaklı plan.',
      tasks: [
        Task(
          id: 't_cal_1',
          title: 'Matematik tekrarı',
          start: targetDay.add(const Duration(hours: 15)),
          durationMinutes: 45,
          category: 'okul',
        ),
      ],
    );

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.savePlan(plan);

    final controller = PlanController(storage: storage);
    await controller.load();

    await tester.pumpWidget(WeaveApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Takvim'));
    await tester.pumpAndSettle();

    expect(find.text('Takvim'), findsOneWidget);
    expect(find.text('Aktif plan · Aralık Programı'), findsOneWidget);

    await tester.tap(find.text('${targetDay.day}').first);
    await tester.pumpAndSettle();
    expect(find.text('Matematik tekrarı'), findsOneWidget);

    // Aktiflikten çıkarınca takvim son planı göstermeye devam eder ve Aktifleştir seçeneği sunar.
    await controller.deactivatePlan();
    await tester.pumpAndSettle();
    expect(controller.isCalendarShowingActive, isFalse);
    expect(find.text('Son plan · Aralık Programı'), findsOneWidget);
    expect(find.text('Aktifleştir'), findsOneWidget);

    // Tekrar aktifleştirince aktif plan geri gelir.
    await tester.tap(find.text('Aktifleştir'));
    await tester.pumpAndSettle();
    expect(controller.isCalendarShowingActive, isTrue);
    expect(find.text('Aktif plan · Aralık Programı'), findsOneWidget);
  });
}
