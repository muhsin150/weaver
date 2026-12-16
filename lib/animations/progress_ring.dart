// ============================================================================
// İLERLEME HALKASI
// ----------------------------------------------------------------------------
// Planın yüzde kaçının tamamlandığını gösteren halka. Değer değiştiğinde
// yay yumuşakça uzar veya kısalır; ucunda küçük bir düğüm taşır.
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 64,
    this.strokeWidth,
  });

  final double value; // 0.0 - 1.0
  final double size;
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    final resolvedStroke = strokeWidth ?? (size * 0.135).clamp(7.5, 11.0);
    // TweenAnimationBuilder: değer değişince eski değerden yenisine animasyon yapar.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(v, strokeWidth: resolvedStroke),
          child: Center(
            child: Text(
              '${(v * 100).round()}%',
              style: AppTheme.serif(
                size: size * 0.25,
                weight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, {required this.strokeWidth});
  final double v;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (size.width - strokeWidth) / 2 - 2;
    final rect = Rect.fromCircle(center: c, radius: r);

    // Apple Sağlık tarzı yumuşak yarı saydam zemin rayı
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = AppColors.clay.withValues(alpha: 0.15),
    );
    // Derinlik hissi için hafif iç parlama çizgisi
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = AppColors.surfaceSoft.withValues(alpha: 0.45),
    );

    if (v <= 0) return;

    final sweep = math.pi * 2 * v;

    // Etkin yayın arkasında sıcak koyu Weaver turuncusu ışıltısı
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5)
        ..color = const Color(0xFFB85230).withValues(alpha: 0.24),
    );

    // Yuvarlak uçlu dolgun koyu Weaver turuncusu gradyan yay
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: -math.pi / 2 + math.pi * 2,
          colors: [
            Color(0xFFB85230),
            Color(0xFFCC6B49),
            Color(0xFFA34323),
            Color(0xFFB85230),
          ],
          stops: [0.0, 0.35, 0.75, 1.0],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect),
    );

    // Yayın ucundaki yumuşak parlama noktası
    final angle = -math.pi / 2 + sweep;
    final tip = c + Offset(math.cos(angle), math.sin(angle)) * r;
    canvas.drawCircle(
      tip,
      strokeWidth * 0.24,
      Paint()..color = AppColors.surface.withValues(alpha: 0.72),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.v != v || old.strokeWidth != strokeWidth;
}
