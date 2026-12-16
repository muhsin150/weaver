// ============================================================================
// ÇİZİLEREK BELİREN TİK / ÇARPI BUTONU
// ----------------------------------------------------------------------------
// Basıldığında önce etrafındaki daire çizilir, ardından içindeki işaret
// (tik ✓ veya çarpı ✕) kalemle çiziliyormuş gibi belirir.
// Tekrar basılınca animasyon geriye sarar ve işaret silinir.
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'path_utils.dart';

enum MarkType { check, cross }

class DrawnMarkButton extends StatefulWidget {
  const DrawnMarkButton({
    super.key,
    required this.type,
    required this.active,
    required this.onTap,
    this.size = 36,
  });

  final MarkType type;
  final bool active; // işaretli mi?
  final VoidCallback onTap;
  final double size;

  @override
  State<DrawnMarkButton> createState() => _DrawnMarkButtonState();
}

class _DrawnMarkButtonState extends State<DrawnMarkButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    reverseDuration: const Duration(milliseconds: 300),
    value: widget.active ? 1 : 0, // açılışta animasyonsuz doğru durumda başla
  );

  @override
  void didUpdateWidget(DrawnMarkButton old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      widget.active ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.type == MarkType.check ? AppColors.done : AppColors.missed;
    final label = widget.type == MarkType.check ? 'Yapıldı' : 'Yapılamadı';

    return Semantics(
      button: true,
      label: label,
      selected: widget.active,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact(); // telefonda hafif titreşim
          widget.onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(4), // dokunma alanını büyütür
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: _MarkPainter(
                type: widget.type,
                t: _c.value,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.type, required this.t, required this.color});

  final MarkType type;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 1.5;

    // Aşamalar: 0.0-0.55 daire çizilir, 0.35-1.0 işaret çizilir (üst üste biner)
    final ringT = Curves.easeOutCubic.transform((t / 0.55).clamp(0.0, 1.0));
    final markT = Curves.easeOutCubic.transform(((t - 0.35) / 0.65).clamp(0.0, 1.0));

    // 1) Her zaman görünen soluk taban dairesi
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 2) İçini dolduran yumuşak renk
    if (t > 0) {
      canvas.drawCircle(
        center,
        radius * (0.6 + 0.4 * ringT),
        Paint()..color = color.withValues(alpha: 0.14 * ringT),
      );
    }

    // 3) Tepeden başlayıp saat yönünde çizilen renkli halka
    if (ringT > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * ringT,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    }

    // 4) İşaretin kendisi
    final w = size.width;
    final mark = Path();
    if (type == MarkType.check) {
      mark
        ..moveTo(w * 0.29, w * 0.52)
        ..lineTo(w * 0.44, w * 0.66)
        ..lineTo(w * 0.72, w * 0.36);
    } else {
      mark
        ..moveTo(w * 0.35, w * 0.35)
        ..lineTo(w * 0.65, w * 0.65)
        ..moveTo(w * 0.65, w * 0.35)
        ..lineTo(w * 0.35, w * 0.65);
    }

    final markPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (markT > 0) {
      canvas.drawPath(partialPath(mark, markT), markPaint..color = color);
    } else if (t == 0) {
      // İşaretsizken işaretin çok soluk bir "hayaleti" görünsün ki
      // kullanıcı hangi butonun ne işe yaradığını anlasın.
      canvas.drawPath(mark, markPaint..color = AppColors.inkFaint.withValues(alpha: 0.55));
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t || old.type != type;
}
