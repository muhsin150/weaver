// ============================================================================
// SİNİR HARİTASI TESTLERİ
// ----------------------------------------------------------------------------
// Haritanın açıldığını, kendi kendine hareket etmediğini ve plan yeniden
// örüldüğünde (görev sayısı aynı kalsa bile) yeni görevleri gösterdiğini
// kontrol eder.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weave/models/plan.dart';
import 'package:weave/models/task.dart';
import 'package:weave/widgets/mind_map_view.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('tr_TR');
  });

  final day = dateOnly(DateTime.now()).add(const Duration(days: 1));

  Plan planWith(List<String> ids, {TaskStatus status = TaskStatus.pending}) =>
      Plan(
        startDate: day,
        endDate: day.add(const Duration(days: 2)),
        originalInput: '',
        summary: '',
        tasks: [
          for (var i = 0; i < ids.length; i++)
            Task(
              id: ids[i],
              title: 'Görev ${ids[i]}',
              start: day.add(Duration(days: i % 3, hours: 10 + i)),
              durationMinutes: 30,
              status: status,
            ),
        ],
      );

  Widget host(Plan plan) => MaterialApp(
        home: Scaffold(
          body: MindMapView(
            plan: plan,
            onToggleTask: (_, _) {},
            onSelectDay: (_) {},
          ),
        ),
      );

  dynamic stateOf(WidgetTester tester) =>
      tester.state(find.byType(MindMapView));

  testWidgets('Harita açılır, örülme animasyonu bitince kendi kendine hareket etmez',
      (tester) async {
    await tester.pumpWidget(host(planWith(['a', 'b', 'c'])));
    // Açılışta örülme animasyonu çalışır
    expect(stateOf(tester).debugIsAnimating, isTrue);

    // 1.45 sn'lik örülme animasyonu bitince tamamen durur
    await tester.pumpAndSettle();

    expect(stateOf(tester).debugTaskIds, ['a', 'b', 'c']);
    expect(stateOf(tester).debugIsAnimating, isFalse);
    // Bekleyen kare kalmamalı: harita boşta tamamen durur.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('Yeniden örülen plan haritada güncellenir (aynı görev sayısı)',
      (tester) async {
    await tester.pumpWidget(host(planWith(['a', 'b', 'c'])));
    await tester.pumpAndSettle();

    // Görev sayısı aynı, kimlikler farklı: "Kalanları yeniden ör" sonrası gibi.
    await tester.pumpWidget(host(planWith(['x', 'y', 'z'])));
    await tester.pumpAndSettle();

    expect(stateOf(tester).debugTaskIds, ['x', 'y', 'z']);
  });

  testWidgets('Tik atılınca harita aynı düğümlerle kalır', (tester) async {
    await tester.pumpWidget(host(planWith(['a', 'b'])));
    await tester.pumpAndSettle();

    await tester.pumpWidget(host(planWith(['a', 'b'], status: TaskStatus.done)));
    await tester.pump();

    expect(stateOf(tester).debugTaskIds, ['a', 'b']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Çekilip bırakılan daire yaylanıp tamamen durur', (tester) async {
    await tester.pumpWidget(host(planWith(['a', 'b', 'c'])));
    await tester.pumpAndSettle();

    final state = stateOf(tester);
    expect(state.debugIsAnimating, isFalse);

    state.debugPullAndRelease(const Offset(55, -30));
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.debugIsAnimating, isTrue);

    // 4 saniye içinde yaylanma sönümlenip tamamen durmalı.
    for (var i = 0; i < 240; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (!state.debugIsAnimating) break;
    }
    expect(state.debugIsAnimating, isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('Uzun planlarda tüm harita soldan sağa sığacak kadar uzaklaştırılabilir',
      (tester) async {
    tester.view.physicalSize = const Size(396, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 14 günlük uzun bir plan oluştur.
    final longPlan = Plan(
      startDate: day,
      endDate: day.add(const Duration(days: 13)),
      originalInput: '',
      summary: '',
      tasks: [
        for (var d = 0; d < 14; d++)
          Task(
            id: 't-$d',
            title: 'Görev $d',
            start: day.add(Duration(days: d, hours: 10)),
            durationMinutes: 30,
          ),
      ],
    );

    await tester.pumpWidget(host(longPlan));
    await tester.pump();

    final state = stateOf(tester);
    final minScale = state.debugMinScale as double;
    final contentWidth = state.debugContentWidth as double;

    // En uzak zoom seviyesinde haritanın tamamı ekrandan dar olmalı (artı pay).
    expect(contentWidth * minScale, lessThan(360));
  });
}
