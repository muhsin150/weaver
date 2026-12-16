// ============================================================================
// KENARI ÇİZİLEN BUTON
// ----------------------------------------------------------------------------
// Basıldığında butonun kenarı boyunca bir çizgi dolaşır ve çevresini çizer.
// "loading" açıkken çizgi kenarda kuyruklu yıldız gibi döner durur.
// Uygulamadaki ana eylem butonları (Planla, Yeniden Planla) bunu kullanır.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'path_utils.dart';

class TracedButton extends StatefulWidget {
  const TracedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.filled = true,
    this.expand = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed; // null ise buton pasif görünür
  final bool loading;
  final bool filled; // true: koyu dolu buton, false: açık çerçeveli buton
  final bool expand; // tüm genişliği kaplasın mı?

  @override
  State<TracedButton> createState() => _TracedButtonState();
}

class _TracedButtonState extends State<TracedButton>
    with TickerProviderStateMixin {
  // Basınca bir kez kenarı çizen animasyon
  late final AnimationController _trace = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  // Yüklenirken sürekli dönen animasyon
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    if (widget.loading) _spin.repeat();
  }

  @override
  void didUpdateWidget(TracedButton old) {
    super.didUpdateWidget(old);
    if (widget.loading && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!widget.loading && _spin.isAnimating) {
      _spin.stop();
      _spin.value = 0;
    }
  }

  @override
  void dispose() {
    _trace.dispose();
    _spin.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onPressed == null || widget.loading) return;
    HapticFeedback.selectionClick();
    _trace.forward(from: 0);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final bg = widget.filled
        ? (enabled ? AppColors.ink : AppColors.inkFaint)
        : AppColors.surface;
    final fg = widget.filled ? Colors.white : AppColors.ink;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ),
        if (widget.icon != null) ...[
          const SizedBox(width: 8),
          Icon(widget.icon, color: fg, size: 18),
        ],
      ],
    );

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: _handleTap,
      child: AnimatedScale(
        // Basılıyken hafifçe küçülür; dokunsal bir his verir.
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        child: AnimatedBuilder(
          animation: Listenable.merge([_trace, _spin]),
          builder: (context, child) => CustomPaint(
            foregroundPainter: _BorderTracePainter(
              trace: _trace.value,
              spin: widget.loading ? _spin.value : null,
              color: widget.filled ? AppColors.butter : AppColors.clay,
            ),
            child: child,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: widget.expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(18),
              border: widget.filled
                  ? null
                  : Border.all(color: AppColors.border, width: 1.2),
              boxShadow: widget.filled && enabled
                  ? [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      )
                    ]
                  : null,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _BorderTracePainter extends CustomPainter {
  _BorderTracePainter({required this.trace, required this.spin, required this.color});

  final double trace; // 0-1 tek seferlik çizim
  final double? spin; // null değilse yükleniyor dönüşü
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(18),
    );
    final border = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    if (spin != null) {
      // Kuyruklu yıldız: kenarda dönen, %28 uzunluğunda bir çizgi parçası
      final metric = border.computeMetrics().first;
      final len = metric.length;
      final segment = len * 0.28;
      final start = len * spin!;
      final end = start + segment;
      final seg = metric.extractPath(start, end.clamp(0, len));
      if (end > len) seg.addPath(metric.extractPath(0, end - len), Offset.zero);
      canvas.drawPath(seg, paint);
      return;
    }

    if (trace > 0 && trace < 1) {
      // Çizgi kenar boyunca uzar, sonlara doğru solar.
      final fade = trace > 0.7 ? 1 - (trace - 0.7) / 0.3 : 1.0;
      canvas.drawPath(
        partialPath(border, Curves.easeOutCubic.transform(trace)),
        paint..color = color.withValues(alpha: fade),
      );
      final tip = pathTip(border, Curves.easeOutCubic.transform(trace));
      if (tip != null) {
        canvas.drawCircle(
          tip,
          4,
          Paint()
            ..color = color.withValues(alpha: 0.6 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BorderTracePainter old) =>
      old.trace != trace || old.spin != spin || old.color != color;
}
