// ============================================================================
// EKRAN GEÇİŞ ANİMASYONU (WeaveRoute)
// ----------------------------------------------------------------------------
// Bir ekrandan diğerine geçerken ekranın üzerinde kavisli bir ana çizgi uzar,
// bu çizgiden nöron gibi dallar çıkar ve uçlarında düğümler belirir.
// Ardından ağ solarken yeni ekran aşağıdan hafifçe yükselerek görünür.
//
// Kullanım:
//   Navigator.of(context).pushReplacement(WeaveRoute(page: YeniEkran()));
// ============================================================================

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'path_utils.dart';

class WeaveRoute<T> extends PageRouteBuilder<T> {
  WeaveRoute({required Widget page})
      : super(
          transitionDuration: const Duration(milliseconds: 1100),
          reverseTransitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, _, _) => page,
          transitionsBuilder: (context, animation, secondary, child) {
            // Yeni ekran: zaman çizelgesinin %35'inden sonra belirmeye başlar.
            final pageIn = CurvedAnimation(
              parent: animation,
              curve: const Interval(0.35, 1.0, curve: Curves.easeOutCubic),
            );
            return Stack(
              children: [
                FadeTransition(
                  opacity: pageIn,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.03),
                      end: Offset.zero,
                    ).animate(pageIn),
                    child: child,
                  ),
                ),
                // Çizgi katmanı dokunmaları engellemesin.
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: animation,
                    builder: (_, _) => CustomPaint(
                      size: MediaQuery.sizeOf(context),
                      painter: _TransitionPainter(animation.value),
                    ),
                  ),
                ),
              ],
            );
          },
        );
}

class _TransitionPainter extends CustomPainter {
  _TransitionPainter(this.t);
  final double t;

  // Ana çizgi üzerindeki dal noktaları: (çizgi üzerindeki konum, açı yönü, uzunluk)
  static const _branches = [
    (0.22, -1.0, 0.16),
    (0.38, 1.0, 0.12),
    (0.55, -1.0, 0.20),
    (0.70, 1.0, 0.14),
    (0.84, -1.0, 0.10),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final w = size.width, h = size.height;

    // Zaman çizelgesi:
    //   0.00 - 0.55  ana çizgi uzar
    //   0.15 - 0.70  dallar çıkar
    //   0.60 - 1.00  her şey solar
    final mainT = Curves.easeInOutCubic.transform((t / 0.55).clamp(0.0, 1.0));
    final fade = t < 0.6 ? 1.0 : 1 - Curves.easeIn.transform((t - 0.6) / 0.4);

    // Ana çizgi: sol alttan sağ üste doğru yumuşak bir S eğrisi
    final main = Path()
      ..moveTo(-w * 0.05, h * 0.78)
      ..cubicTo(w * 0.30, h * 0.95, w * 0.35, h * 0.35, w * 0.55, h * 0.45)
      ..cubicTo(w * 0.78, h * 0.56, w * 0.80, h * 0.12, w * 1.05, h * 0.18);

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2
      ..shader = const LinearGradient(
        colors: [AppColors.clay, AppColors.butter],
      ).createShader(Offset.zero & size);

    canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: fade));

    canvas.drawPath(partialPath(main, mainT), linePaint);

    // Dallar
    final metric = main.computeMetrics().first;
    for (final (at, dir, len) in _branches) {
      // Bir dal, ana çizgi o noktaya ulaştıktan sonra çıkar.
      final local = ((mainT - at) / 0.25).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final eased = Curves.easeOutCubic.transform(local);

      final tangent = metric.getTangentForOffset(metric.length * at);
      if (tangent == null) continue;
      final base = tangent.position;
      // Dalı ana çizgiye dik yönde (biraz da ileri eğik) çıkarıyoruz.
      final normal = Offset(-tangent.vector.dy, tangent.vector.dx) * dir;
      final dirVec = (normal + tangent.vector * 0.5);
      final end = base + dirVec / dirVec.distance * (len * w);
      final ctrl = base + normal * (len * w * 0.4);

      final branch = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);

      canvas.drawPath(
        partialPath(branch, eased),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.4
          ..color = AppColors.clay.withValues(alpha: 0.55),
      );

      // Dal tamamlanınca ucunda bir düğüm belirir.
      if (local >= 1) {
        canvas.drawCircle(end, 5, Paint()..color = AppColors.butter.withValues(alpha: 0.5));
        canvas.drawCircle(end, 2.6, Paint()..color = AppColors.clay);
      }
      canvas.drawCircle(base, 2, Paint()..color = AppColors.clay);
    }

    // Ana çizginin parlayan ucu
    if (mainT < 1) {
      final tip = pathTip(main, mainT);
      if (tip != null) {
        canvas.drawCircle(
          tip,
          7,
          Paint()
            ..color = AppColors.butter.withValues(alpha: 0.7)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawCircle(tip, 2.5, Paint()..color = Colors.white);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TransitionPainter old) => old.t != t;
}
