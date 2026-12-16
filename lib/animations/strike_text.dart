// ============================================================================
// ÜSTÜ ÇİZİLEN YAZI
// ----------------------------------------------------------------------------
// Görev tamamlandığında başlığın üzerinden elle çizilmiş gibi hafif dalgalı
// bir çizgi soldan sağa geçer. Başlık birden fazla satırsa çizgi satırları
// sırayla çizer (tıpkı kalemle üstünü çizmek gibi).
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'path_utils.dart';

class StrikeText extends StatefulWidget {
  const StrikeText(
    this.text, {
    super.key,
    required this.style,
    required this.struck,
    required this.lineColor,
  });

  final String text;
  final TextStyle style;
  final bool struck; // üstü çizili mi?
  final Color lineColor;

  @override
  State<StrikeText> createState() => _StrikeTextState();
}

class _StrikeTextState extends State<StrikeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
    value: widget.struck ? 1 : 0,
  );

  @override
  void didUpdateWidget(StrikeText old) {
    super.didUpdateWidget(old);
    if (old.struck != widget.struck) {
      widget.struck ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      // Yazının satırlarını ölçmek için bir TextPainter kullanıyoruz.
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: widget.style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final lines = painter.computeLineMetrics();

      return AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = Curves.easeInOutCubic.transform(_c.value);
          return CustomPaint(
            foregroundPainter: _StrikePainter(
              lines: lines,
              t: t,
              color: widget.lineColor,
            ),
            child: child,
          );
        },
        child: Text(
          widget.text,
          style: widget.style,
          textScaler: MediaQuery.textScalerOf(context),
        ),
      );
    });
  }
}

class _StrikePainter extends CustomPainter {
  _StrikePainter({required this.lines, required this.t, required this.color});

  final List<LineMetrics> lines;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || lines.isEmpty) return;

    // Tüm satırları tek bir yol olarak oluşturuyoruz; partialPath bunları
    // sırayla çizer.
    final path = Path();
    for (final line in lines) {
      // Çizgi, satırın x-yüksekliğinin ortasından geçsin.
      final y = line.baseline - line.ascent * 0.32;
      final x0 = line.left - 2;
      final x1 = line.left + line.width + 2;
      path.moveTo(x0, y);
      // Küçük bir dalga: elle çizilmiş hissi verir.
      const segments = 12;
      for (var i = 1; i <= segments; i++) {
        final x = x0 + (x1 - x0) * i / segments;
        final wobble = math.sin(i * 1.7 + line.lineNumber) * 0.9;
        path.lineTo(x, y + wobble);
      }
    }

    canvas.drawPath(
      partialPath(path, t),
      Paint()
        ..color = color.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_StrikePainter old) =>
      old.t != t || old.lines != lines || old.color != color;
}
