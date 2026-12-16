// ============================================================================
// AYLIK TAKVİM EKRANI (CalendarScreen)
// ----------------------------------------------------------------------------
// Sağ üstteki takvim simgesine basıldığında açılır.
//   - Aktif planı (aktif plan yoksa en son kaydedilen planı) esas alır,
//   - Görev olan günleri kil/sarı/slate noktalarla işaretler,
//   - Güne dokununca o güne ait görevleri Weaver estetiğinde listeler.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/plan.dart';
import '../models/task.dart';
import '../state/auth_controller.dart';
import '../state/plan_controller.dart';
import '../theme/app_theme.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.controller,
    this.auth,
  });

  final PlanController controller;
  final AuthController? auth;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const _weekLabels = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  PlanController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month);
    _selectedDay = dateOnly(now);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta);
    });
  }

  void _jumpToday() {
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month);
      _selectedDay = dateOnly(now);
    });
  }

  String _capitalizeTr(String s) {
    if (s.isEmpty) return s;
    final head = s[0] == 'i' ? 'İ' : s[0].toUpperCase();
    return '$head${s.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final plan = _c.calendarPlan;
        final isActive = _c.isCalendarShowingActive;
        final dayTasks = plan?.tasksOn(_selectedDay) ?? const <Task>[];

        final monthTitle = _capitalizeTr(
          DateFormat('MMMM yyyy', 'tr_TR').format(_focusedMonth),
        );
        final selectedLabel = _capitalizeTr(
          DateFormat('d MMMM EEEE', 'tr_TR').format(_selectedDay),
        );

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Geri',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Takvim',
                      style: AppTheme.serif(size: 22, weight: FontWeight.w600),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _jumpToday,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.clay,
                        backgroundColor: AppColors.peach.withValues(alpha: 0.7),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Bugün',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Esas alınan plan bilgisi
                _buildSourceBanner(plan, isActive),
                const SizedBox(height: 14),

                // Aylık takvim kartı
                _buildCalendarCard(monthTitle, plan),
                const WeaveDivider(verticalPadding: 18),

                // Seçili gün başlığı
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        selectedLabel,
                        style:
                            AppTheme.serif(size: 20, weight: FontWeight.w500),
                      ),
                    ),
                    Text(
                      dayTasks.isEmpty ? 'Boş gün' : '${dayTasks.length} görev',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (plan == null)
                  _EmptyCard(
                    text: 'Takvimde gösterilecek bir plan henüz yok. '
                        'İlk planını ördüğünde görevli günler burada işaretlenir.',
                  )
                else if (dayTasks.isEmpty)
                  const _EmptyCard(
                    text: 'Bu gün için planlanmış görev yok.',
                  )
                else
                  for (var i = 0; i < dayTasks.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    _CalendarTaskCard(
                      task: dayTasks[i],
                      onToggle: () => _c.toggleTaskOnPlan(
                        plan.id,
                        dayTasks[i].id,
                        TaskStatus.done,
                      ),
                    ),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSourceBanner(Plan? plan, bool isActive) {
    if (plan == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.inkSoft),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Henüz aktif veya kayıtlı plan bulunmuyor.',
                style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isActive ? AppColors.peach.withValues(alpha: 0.72) : AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? AppColors.clay : AppColors.butter,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              isActive
                  ? 'Aktif plan · ${plan.displayTitle}'
                  : 'Son plan · ${plan.displayTitle}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
          if (!isActive) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => _c.activatePlan(plan),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.clay.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Aktifleştir',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.clay,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCalendarCard(String monthTitle, Plan? plan) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1; // Pazartesi = 0
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;
    final today = dateOnly(DateTime.now());

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: AppTheme.cardDecoration(radius: 24),
      child: Column(
        children: [
          // Ay başlığı ve oklar
          Row(
            children: [
              IconButton(
                tooltip: 'Önceki ay',
                onPressed: () => _shiftMonth(-1),
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.chevron_left_rounded,
                  color: AppColors.ink,
                ),
              ),
              Expanded(
                child: Text(
                  monthTitle,
                  textAlign: TextAlign.center,
                  style: AppTheme.serif(size: 18, weight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Sonraki ay',
                onPressed: () => _shiftMonth(1),
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Haftanın günleri
          Row(
            children: [
              for (final w in _weekLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Gün ızgarası
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) {
              final dayNum = index - leadingBlanks + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const SizedBox.shrink();
              }

              final day =
                  DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
              final isSelected = day == _selectedDay;
              final isToday = day == today;
              final tasks = plan?.tasksOn(day) ?? const <Task>[];

              return GestureDetector(
                onTap: () => setState(() => _selectedDay = day),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.ink
                        : (isToday
                            ? AppColors.peach.withValues(alpha: 0.75)
                            : Colors.transparent),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.ink
                          : (isToday
                              ? AppColors.clayLight
                              : Colors.transparent),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: (isSelected || isToday || tasks.isNotEmpty)
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? Colors.white
                              : (isToday ? AppColors.clay : AppColors.ink),
                        ),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        height: 5,
                        child: tasks.isEmpty
                            ? const SizedBox.shrink()
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (var i = 0;
                                      i < tasks.length.clamp(1, 3);
                                      i++) ...[
                                    if (i > 0) const SizedBox(width: 2.5),
                                    Container(
                                      width: 4.5,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _dotColor(
                                          tasks[i],
                                          isSelected: isSelected,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Color _dotColor(Task t, {required bool isSelected}) {
    if (t.status == TaskStatus.done) {
      return isSelected ? const Color(0xFFA7BCCF) : const Color(0xFF7B93A8);
    }
    if (t.status == TaskStatus.missed) {
      return AppColors.missed;
    }
    return isSelected ? AppColors.butter : AppColors.clay;
  }
}

class _CalendarTaskCard extends StatelessWidget {
  const _CalendarTaskCard({
    required this.task,
    required this.onToggle,
  });

  final Task task;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isDone = task.status == TaskStatus.done;
    final catColor = CategoryColors.of(task.category);
    final hm = DateFormat('HH:mm');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: AppTheme.cardDecoration(
        color: isDone
            ? AppColors.peach.withValues(alpha: 0.45)
            : AppColors.surface,
        radius: 18,
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                hm.format(task.start),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              Text(
                hm.format(task.end),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.inkFaint,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: catColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${CategoryColors.labelOf(task.category)} · ${task.durationMinutes} dk',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  task.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: isDone ? AppColors.inkSoft : AppColors.ink,
                    decoration: isDone
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                  ),
                ),
                if (task.note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    task.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDone ? AppColors.clay : AppColors.surfaceSoft,
                border: Border.all(
                  color: isDone ? AppColors.clay : AppColors.border,
                ),
              ),
              child: Icon(
                Icons.check_rounded,
                size: 17,
                color: isDone ? Colors.white : AppColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.cardDecoration(radius: 20),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13.5,
          height: 1.4,
          color: AppColors.inkSoft,
        ),
      ),
    );
  }
}
