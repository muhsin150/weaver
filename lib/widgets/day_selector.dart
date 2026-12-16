// ============================================================================
// GÜN SEÇİCİ
// ----------------------------------------------------------------------------
// Planın günlerini yatay kaydırılabilir şeritte gösterir.
// Her günün altında o günün ilerlemesini gösteren küçük bir çizgi var.
// Seçili gün koyu renkle vurgulanır ve renk değişimi yumuşak bir animasyonla olur.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/plan.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';

class DaySelector extends StatefulWidget {
  const DaySelector({
    super.key,
    required this.plan,
    required this.selected,
    required this.onSelect,
  });

  final Plan plan;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  State<DaySelector> createState() => _DaySelectorState();
}

class _DaySelectorState extends State<DaySelector> {
  final _scroll = ScrollController();
  static const double _itemWidth = 58;
  static const double _gap = 8;

  @override
  void initState() {
    super.initState();
    // Açılışta seçili günü görünür yap (ör. 1 aylık planda 12. gün).
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  void _scrollToSelected() {
    if (!_scroll.hasClients) return;
    final index = widget.plan.days.indexWhere((d) => _same(d, widget.selected));
    if (index < 0) return;
    final target = (index * (_itemWidth + _gap)) - 40;
    _scroll.animateTo(
      target.clamp(0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.plan.days;
    final today = dateOnly(DateTime.now());

    return SizedBox(
      height: 82,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: _gap),
        itemBuilder: (context, i) {
          final day = days[i];
          final tasks = widget.plan.tasksOn(day);
          final done = tasks.where((t) => t.status == TaskStatus.done).length;
          final ratio = tasks.isEmpty ? 0.0 : done / tasks.length;
          final isSelected = _same(day, widget.selected);
          final isToday = _same(day, today);
          final isPast = day.isBefore(today);

          return GestureDetector(
            onTap: () => widget.onSelect(day),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              width: _itemWidth,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.ink
                    : (isToday ? AppColors.peach : Colors.transparent),
                borderRadius: BorderRadius.circular(16),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.ink.withValues(alpha: 0.14),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : const [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isToday ? 'Bugün' : DateFormat('EEE', 'tr_TR').format(day),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? Colors.white70
                          : (isPast ? AppColors.inkFaint : AppColors.inkSoft),
                    ),
                  ),
                  Text(
                    '${day.day}',
                    style: AppTheme.serif(
                      size: 20,
                      weight: FontWeight.w600,
                      color: isSelected
                          ? Colors.white
                          : (isPast ? AppColors.inkFaint : AppColors.ink),
                    ),
                  ),
                  // Günün ilerleme çizgisi
                  _DayProgress(
                    ratio: ratio,
                    hasTasks: tasks.isNotEmpty,
                    onDark: isSelected,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static bool _same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayProgress extends StatelessWidget {
  const _DayProgress({required this.ratio, required this.hasTasks, required this.onDark});
  final double ratio;
  final bool hasTasks;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    if (!hasTasks) return const SizedBox(height: 3);
    return Container(
      width: 26,
      height: 3,
      decoration: BoxDecoration(
        color: onDark ? Colors.white24 : AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(2),
      ),
      alignment: Alignment.centerLeft,
      child: AnimatedFractionallySizedBox(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        widthFactor: ratio,
        child: Container(
          decoration: BoxDecoration(
            color: onDark ? AppColors.butter : AppColors.clay,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
