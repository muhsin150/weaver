// ============================================================================
// GÖREV KARTI (zaman çizelgesi satırı)
// ----------------------------------------------------------------------------
// Bir görevi gösterir:  [saat]  [çizgi + düğüm]  [kart: başlık, not, butonlar]
//
// Soldaki dikey çizgi, liste açılırken yukarıdan aşağı uzayarak görevleri
// birbirine bağlar. Her kart, sırasına göre biraz gecikmeli başlar; böylece
// çizgi kartdan karta akıyormuş gibi görünür.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../animations/drawn_mark.dart';
import '../animations/strike_text.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';

class TaskTile extends StatefulWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.index,
    required this.isFirst,
    required this.isLast,
    required this.onToggle,
    this.onPostpone,
  });

  final Task task;
  final int index; // listedeki sırası (gecikme hesabı için)
  final bool isFirst;
  final bool isLast;
  final void Function(TaskStatus status) onToggle;
  final VoidCallback? onPostpone;

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  Timer? _enterTimer;

  @override
  void initState() {
    super.initState();
    // Her kart bir öncekinden 90 ms sonra başlar (en fazla ~1 sn gecikme).
    final delay = Duration(milliseconds: 90 * widget.index.clamp(0, 11));
    if (delay == Duration.zero) {
      _enter.forward();
    } else {
      _enterTimer = Timer(delay, () {
        if (mounted) _enter.forward();
      });
    }
  }

  @override
  void dispose() {
    _enterTimer?.cancel();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final hm = DateFormat('HH:mm');

    // Kartın içeriği çizgiden biraz sonra belirsin.
    final cardAnim = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
    );

    return Stack(
      children: [
        // --- Soldaki zaman çizgisi (arka planda) ---
        Positioned(
          left: 54,
          top: 0,
          bottom: 0,
          width: 20,
          child: AnimatedBuilder(
            animation: _enter,
            builder: (_, _) => CustomPaint(
              painter: _RailPainter(
                t: _enter.value,
                isFirst: widget.isFirst,
                isLast: widget.isLast,
                status: task.status,
                overdue: task.isOverdue,
              ),
            ),
          ),
        ),

        // --- Saat + kart ---
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Saat sütunu
              SizedBox(
                width: 50,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        hm.format(task.start),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        hm.format(task.end),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.inkFaint,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 28), // çizgi için boşluk

              // Kart (sağa kaydır: tamamlandı, sola kaydır: yarına ertele)
              Expanded(
                child: FadeTransition(
                  opacity: cardAnim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0.06, 0),
                      end: Offset.zero,
                    ).animate(cardAnim),
                    child: Dismissible(
                      key: ValueKey(
                        'swipe-${task.id}-${task.start.toIso8601String()}',
                      ),
                      direction: widget.onPostpone != null
                          ? DismissDirection.horizontal
                          : DismissDirection.startToEnd,
                      dismissThresholds: const {
                        DismissDirection.startToEnd: 0.28,
                        DismissDirection.endToStart: 0.28,
                      },
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: AppColors.peach,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: AppColors.clay,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              task.status == TaskStatus.done
                                  ? 'Geri al'
                                  : 'Tamamlandı',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.clay,
                              ),
                            ),
                          ],
                        ),
                      ),
                      secondaryBackground: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: AppColors.butterLight,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Yarına ertele',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                            SizedBox(width: 7),
                            Icon(
                              Icons.event_repeat_rounded,
                              size: 18,
                              color: AppColors.ink,
                            ),
                          ],
                        ),
                      ),
                      confirmDismiss: (dir) async {
                        if (dir == DismissDirection.startToEnd) {
                          widget.onToggle(TaskStatus.done);
                        } else if (dir == DismissDirection.endToStart) {
                          widget.onPostpone?.call();
                        }
                        return false;
                      },
                      child: _TaskCard(task: task, onToggle: widget.onToggle),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.onToggle});

  final Task task;
  final void Function(TaskStatus status) onToggle;

  @override
  Widget build(BuildContext context) {
    final isDone = task.status == TaskStatus.done;
    final isMissed = task.status == TaskStatus.missed;
    final catColor = CategoryColors.of(task.category);

    // Duruma göre kartın zemin rengi yumuşakça değişir.
    final bg = isDone
        ? AppColors.peach.withValues(alpha: 0.55)
        : isMissed
            ? AppColors.missedLight.withValues(alpha: 0.6)
            : AppColors.surface;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: task.isOverdue
            ? Border.all(
                color: AppColors.butter.withValues(alpha: 0.9),
                width: 1.3,
              )
            : null,
        boxShadow: isDone || isMissed
            ? const []
            : [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.045),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: 0.015),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kategori + süre
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration:
                          BoxDecoration(color: catColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${CategoryColors.labelOf(task.category)} · ${task.durationMinutes} dk',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (task.rescheduleCount > 0) ...[
                      const SizedBox(width: 8),
                      _Badge(
                        text: task.rescheduleCount == 1
                            ? 'ertelendi'
                            : '${task.rescheduleCount}. erteleme',
                        color: AppColors.missed,
                      ),
                    ] else if (task.isOverdue) ...[
                      const SizedBox(width: 8),
                      const _Badge(text: 'zamanı geçti', color: Color(0xFFC79A3A)),
                    ],
                  ],
                ),
                const SizedBox(height: 6),

                // Başlık (tamamlanınca üstü çizilir)
                StrikeText(
                  task.title,
                  struck: isDone,
                  lineColor: AppColors.clay,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: isDone || isMissed ? AppColors.inkSoft : AppColors.ink,
                  ),
                ),

                // Gemini'nin notu
                if (task.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    task.note,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: AppColors.inkSoft,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Tik ve çarpı butonları
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DrawnMarkButton(
                type: MarkType.check,
                active: isDone,
                onTap: () => onToggle(TaskStatus.done),
              ),
              DrawnMarkButton(
                type: MarkType.cross,
                active: isMissed,
                size: 30,
                onTap: () => onToggle(TaskStatus.missed),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Zaman çizgisi: üstten düğüme, düğümden alta uzayan çizgi
// ----------------------------------------------------------------------------
class _RailPainter extends CustomPainter {
  _RailPainter({
    required this.t,
    required this.isFirst,
    required this.isLast,
    required this.status,
    required this.overdue,
  });

  final double t;
  final bool isFirst, isLast;
  final TaskStatus status;
  final bool overdue;

  static const double nodeY = 24; // düğümün karttaki dikey konumu

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final node = Offset(x, nodeY);

    final line = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    // 1) Üst parça: kartın tepesinden düğüme (ilk kartta yok)
    final topT = (t / 0.3).clamp(0.0, 1.0);
    if (!isFirst && topT > 0) {
      canvas.drawLine(Offset(x, 0), Offset(x, nodeY * topT), line);
    }

    // 2) Düğüm: çizgi ulaşınca büyüyerek belirir
    final nodeT = Curves.easeOutBack.transform(((t - 0.2) / 0.3).clamp(0.0, 1.0));
    if (nodeT > 0) {
      final (fill, ring) = switch (status) {
        TaskStatus.done => (AppColors.clay, AppColors.clay),
        TaskStatus.missed => (AppColors.missedLight, AppColors.missed),
        TaskStatus.pending =>
          overdue ? (AppColors.butterLight, AppColors.butter) : (AppColors.surface, AppColors.clayLight),
      };
      if (status == TaskStatus.done) {
        // Tamamlanan görevin düğümü hafifçe parlar.
        canvas.drawCircle(node, 8.5 * nodeT, Paint()..color = AppColors.clay.withValues(alpha: 0.14));
      }
      canvas.drawCircle(node, 5.0 * nodeT, Paint()..color = fill);
      canvas.drawCircle(
        node,
        5.0 * nodeT,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // 3) Alt parça: düğümden kartın altına (son kartta yok)
    final bottomT = Curves.easeInOut.transform(((t - 0.4) / 0.6).clamp(0.0, 1.0));
    if (!isLast && bottomT > 0) {
      final startY = nodeY + 7.5;
      final endY = startY + (size.height - startY) * bottomT;
      // Tamamlanan görevden sonraki çizgi turuncu: ilerlemenin izi.
      canvas.drawLine(
        Offset(x, startY),
        Offset(x, endY),
        status == TaskStatus.done
            ? (Paint()
              ..color = AppColors.clayLight
              ..strokeWidth = 1.4
              ..strokeCap = StrokeCap.round)
            : line,
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.t != t || old.status != status || old.overdue != overdue;
}
