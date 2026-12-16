// ============================================================================
// PLAN EKRANI
// ----------------------------------------------------------------------------
// Gemini'nin hazırladığı takvimi gün gün ve saat saat gösterir.
// Kullanıcı:
//   - Üstteki şeritten gün seçebilir,
//   - Yaptığı görevlere tik (✓), yapamadıklarına çarpı (✕) atabilir,
//   - Yapılamayan görevler olduğunda altta çıkan "Kalanları yeniden ör"
//     butonuyla (veya üstteki yenile ikonuyla) kalan işleri yeniden
//     planlatabilir,
//   - İsterse sıfırdan yeni bir plan başlatabilir.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../animations/neural_weave.dart';
import '../animations/progress_ring.dart';
import '../animations/weave_route.dart';
import '../models/plan.dart';
import '../models/task.dart';
import '../services/gemini_service.dart';
import '../state/auth_controller.dart';
import '../state/plan_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/calendar_icon_button.dart';
import '../widgets/day_selector.dart';
import '../widgets/focus_timer_sheet.dart';
import '../widgets/mind_map_view.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/quick_add_task_sheet.dart';
import '../widgets/task_tile.dart';
import '../widgets/thinking_overlay.dart';
import 'compose_screen.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({
    super.key,
    required this.controller,
    this.auth,
  });
  final PlanController controller;
  final AuthController? auth;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late DateTime _selectedDay;
  bool _showMindMap = false;

  PlanController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _selectedDay = _initialDay();
  }

  /// Açılışta bugün plan aralığındaysa bugünü, değilse planın ilk gününü seç.
  DateTime _initialDay() {
    final p = _c.plan;
    if (p == null) return dateOnly(DateTime.now());
    final today = dateOnly(DateTime.now());
    if (!today.isBefore(p.startDate) && !today.isAfter(p.endDate)) {
      return today;
    }
    return p.startDate;
  }

  /// Yeniden planlama sonrası seçili gün aralıkta kalmaya devam etsin.
  void _keepSelectedDayValid(Plan p) {
    if (_selectedDay.isBefore(p.startDate)) {
      _selectedDay = p.startDate;
    } else if (_selectedDay.isAfter(p.endDate)) {
      _selectedDay = p.endDate;
    }
  }

  /// Yapılamayan ve kalan görevleri Gemini ile yeniden planlar.
  Future<void> _reschedule() async {
    try {
      final count = await _c.reschedule();
      if (!mounted) return;
      if (count == 0) {
        _showMessage('Tüm görevler tamamlanmış görünüyor, harika!');
        return;
      }
      final p = _c.plan;
      if (p != null) {
        setState(() {
          final today = dateOnly(DateTime.now());
          _selectedDay =
              (!today.isBefore(p.startDate) && !today.isAfter(p.endDate))
                  ? today
                  : p.startDate;
        });
      }
      _showMessage('Takvimin kalan görevlere göre yeniden örüldü.');
    } on PlanningException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('Yeniden planlama sırasında bir sorun oluştu.');
    }
  }

  /// Mevcut planı "Son Planların" geçmişinde saklayarak yeni plan ekranına geçer.
  Future<void> _confirmNewPlan() async {
    await _c.detachCurrentPlan();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      WeaveRoute(page: ComposeScreen(controller: _c, auth: widget.auth)),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Seçili veya sıradaki görev için sakin odak geri sayımını açar.
  void _openFocusTimer(Task task) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => FocusTimerSheet(
        task: task,
        onComplete: () => _c.toggleStatus(task.id, TaskStatus.done),
      ),
    );
  }

  /// Planı baştan örmeden seçili güne tek bir görev ekler.
  void _openQuickAdd() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickAddTaskSheet(
        selectedDay: _selectedDay,
        onAdd: (title, start, durationMinutes, category, note) => _c.addTask(
          title: title,
          start: start,
          durationMinutes: durationMinutes,
          category: category,
          note: note,
        ),
      ),
    );
  }

  /// Görevi sola kaydırınca bir sonraki güne taşır.
  Future<void> _postponeTask(Task task) async {
    await _c.postponeTaskToTomorrow(task.id);
    if (!mounted) return;
    _showMessage('"${task.title}" yarına ertelendi.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final plan = _c.plan;
        if (plan == null) {
          return ComposeScreen(controller: _c, auth: widget.auth);
        }
        _keepSelectedDayValid(plan);
        final dayTasks = plan.tasksOn(_selectedDay);

        return Stack(
          children: [
            Scaffold(
              body: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                      child: _buildTopBar(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: _buildViewToggle(),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _showMindMap
                            ? MindMapView(
                                key: const ValueKey('mindmap-view'),
                                plan: plan,
                                onToggleTask: (id, s) => _c.toggleStatus(id, s),
                                onSelectDay: (d) =>
                                    setState(() => _selectedDay = d),
                              )
                            : ListView(
                                key: const ValueKey('schedule-list-view'),
                                padding: const EdgeInsets.only(bottom: 28),
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        20, 6, 20, 14),
                                    child: _SummaryCard(
                                      plan: plan,
                                      onToggleTask: (id, s) =>
                                          _c.toggleStatus(id, s),
                                      onStartFocus: _openFocusTimer,
                                    ),
                                  ),
                                  _RescheduleBanner(
                                    plan: plan,
                                    busy: _c.isBusy,
                                    onReschedule: _reschedule,
                                  ),
                                  DaySelector(
                                    plan: plan,
                                    selected: _selectedDay,
                                    onSelect: (d) =>
                                        setState(() => _selectedDay = d),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        24, 24, 24, 14),
                                    child: _DayHeader(
                                      day: _selectedDay,
                                      taskCount: dayTasks.length,
                                      onAddTask:
                                          _c.isBusy ? null : _openQuickAdd,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24),
                                    child: AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 300),
                                      child: dayTasks.isEmpty
                                          ? _EmptyDayCard(
                                              key: ValueKey(
                                                  'empty-$_selectedDay'),
                                            )
                                          : Column(
                                              key: ValueKey(
                                                  'list-$_selectedDay'),
                                              children: [
                                                for (var i = 0;
                                                    i < dayTasks.length;
                                                    i++)
                                                  TaskTile(
                                                    key: ValueKey(
                                                        dayTasks[i].id),
                                                    task: dayTasks[i],
                                                    index: i,
                                                    isFirst: i == 0,
                                                    isLast: i ==
                                                        dayTasks.length - 1,
                                                    onToggle: (s) =>
                                                        _c.toggleStatus(
                                                      dayTasks[i].id,
                                                      s,
                                                    ),
                                                    onPostpone: () =>
                                                        _postponeTask(
                                                            dayTasks[i]),
                                                  ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Yeniden planlama sırasında düşünme katmanı
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: _c.isBusy
                  ? const ThinkingOverlay(rescheduling: true)
                  : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }

  /// Üst bar: kompakt marka imzası, hızlı eylem ikonları, takvim ve profil.
  Widget _buildTopBar() {
    return Row(
      children: [
        const NeuralWeave(
          size: 28,
          loop: false,
          nodeCount: 7,
          seed: 3,
          strokeWidth: 1.3,
          duration: Duration(milliseconds: 1400),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Weaver',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.serif(size: 20, weight: FontWeight.w600),
          ),
        ),
        _TopBarIconButton(
          tooltip: 'Yeniden planla',
          icon: Icons.auto_fix_high_rounded,
          iconSize: 17,
          onTap: _c.isBusy ? null : _reschedule,
        ),
        const SizedBox(width: 6),
        _TopBarIconButton(
          tooltip: 'Yeni plan',
          icon: Icons.edit_note_rounded,
          iconSize: 18,
          onTap: _c.isBusy ? null : _confirmNewPlan,
        ),
        const SizedBox(width: 6),
        CalendarIconButton(controller: _c, auth: widget.auth),
        if (widget.auth != null) ...[
          const SizedBox(width: 6),
          ProfileAvatarButton(auth: widget.auth!, planController: _c),
        ],
      ],
    );
  }

  /// Akış (liste) ve Sinir Ağı arasında ince üst geçiş kapsülü.
  Widget _buildViewToggle() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _CompactViewTab(
              label: 'Akış',
              icon: Icons.view_agenda_outlined,
              selected: !_showMindMap,
              onTap: () => setState(() => _showMindMap = false),
            ),
          ),
          Expanded(
            child: _CompactViewTab(
              label: 'Sinir Ağı',
              icon: Icons.hub_rounded,
              selected: _showMindMap,
              onTap: () => setState(() => _showMindMap = true),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBarIconButton extends StatelessWidget {
  const _TopBarIconButton({
    required this.tooltip,
    required this.icon,
    required this.iconSize,
    this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final double iconSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surface,
            border: Border.all(
              color: AppColors.border.withValues(alpha: 0.8),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.045),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: iconSize,
            color: AppColors.inkSoft,
          ),
        ),
      ),
    );
  }
}

class _CompactViewTab extends StatelessWidget {
  const _CompactViewTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? AppColors.clay : AppColors.inkSoft,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.ink : AppColors.inkSoft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Üstteki kompakt özet, ilerleme halkası ve "Şu An / Sıradaki" odak şeridi
// ----------------------------------------------------------------------------
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.plan,
    required this.onToggleTask,
    required this.onStartFocus,
  });

  final Plan plan;
  final void Function(String taskId, TaskStatus status) onToggleTask;
  final ValueChanged<Task> onStartFocus;

  String _focusLabel(Task task) {
    final now = DateTime.now();
    if (!now.isBefore(task.start) && now.isBefore(task.end)) {
      final left = task.end.difference(now).inMinutes.clamp(1, 999);
      return 'Şu an · $left dk kaldı';
    }
    final today = dateOnly(now);
    final taskDay = dateOnly(task.start);
    if (taskDay == today) {
      return 'Sıradaki · ${DateFormat('HH:mm').format(task.start)}';
    }
    return 'Sıradaki · ${DateFormat('d MMM HH:mm', 'tr_TR').format(task.start)}';
  }

  @override
  Widget build(BuildContext context) {
    final total = plan.tasks.length;
    final done = plan.doneCount;
    final missed = plan.missedCount;
    final focus = plan.nextFocusTask();
    final isLiveNow = focus != null &&
        !DateTime.now().isBefore(focus.start) &&
        DateTime.now().isBefore(focus.end);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: AppTheme.cardDecoration(radius: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProgressRing(
                value: plan.progress,
                size: 74,
                strokeWidth: 9.8,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GÜNLÜK ÖZET',
                      style: AppTheme.eyebrowStyle(color: AppColors.clay),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      missed > 0
                          ? '$done/$total tamamlandı · $missed yapılamadı'
                          : '$done/$total görev tamamlandı',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${plan.dayCount} günlük plan · ${plan.pace.label} tempo',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (plan.summary.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              plan.summary,
              style: AppTheme.serif(
                size: 14.8,
                height: 1.48,
                color: AppColors.ink,
              ),
            ),
          ],
          if (focus != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isLiveNow ? AppColors.clay : AppColors.clayLight,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _focusLabel(focus).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: AppColors.clay,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          focus.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => onStartFocus(focus),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.peach,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.play_arrow_rounded,
                            size: 14,
                            color: AppColors.clay,
                          ),
                          SizedBox(width: 2),
                          Text(
                            'Odaklan',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.clay,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Tamamlandı',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onToggleTask(focus.id, TaskStatus.done),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Seçili günün başlığı ve satır içi "+ Ekle" hapı
// ----------------------------------------------------------------------------
class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.day,
    required this.taskCount,
    this.onAddTask,
  });
  final DateTime day;
  final int taskCount;
  final VoidCallback? onAddTask;

  @override
  Widget build(BuildContext context) {
    final dayName = DateFormat('EEEE', 'tr_TR').format(day).toUpperCase();
    final dateTitle = DateFormat('d MMMM', 'tr_TR').format(day);
    final eyebrow =
        '$dayName · ${taskCount == 0 ? 'BOŞ GÜN' : '$taskCount GÖREV'}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: AppTheme.eyebrowStyle(),
              ),
              const SizedBox(height: 2),
              Text(
                dateTitle,
                style: AppTheme.serif(size: 26, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
        Tooltip(
          message: 'Görev ekle',
          child: InkWell(
            onTap: onAddTask,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 16, color: AppColors.clay),
                  SizedBox(width: 4),
                  Text(
                    'Ekle',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------------
// Seçili günde hiç görev yoksa gösterilen kart
// ----------------------------------------------------------------------------
class _EmptyDayCard extends StatelessWidget {
  const _EmptyDayCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      decoration: AppTheme.cardDecoration(radius: 22),
      child: Column(
        children: [
          const Icon(Icons.spa_outlined, color: AppColors.clay, size: 26),
          const SizedBox(height: 10),
          Text(
            'Bu gün için görev yok',
            style: AppTheme.serif(size: 17, weight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text(
            'Dinlenmek de planın bir parçası.',
            style: TextStyle(fontSize: 13.5, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Yapılamayan görev olduğunda özetin altında beliren kompakt yeniden örme kartı
// ----------------------------------------------------------------------------
class _RescheduleBanner extends StatelessWidget {
  const _RescheduleBanner({
    required this.plan,
    required this.busy,
    required this.onReschedule,
  });

  final Plan plan;
  final bool busy;
  final VoidCallback onReschedule;

  @override
  Widget build(BuildContext context) {
    final show = plan.needsReschedule;
    final count = plan.tasks
        .where((t) => t.status == TaskStatus.missed || t.isOverdue)
        .length;

    return AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: !show
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: AppColors.peach.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.clay,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$count görev yetişmedi',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: busy ? null : onReschedule,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ink,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (busy)
                              const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: Colors.white,
                                ),
                              )
                            else
                              const Icon(
                                Icons.auto_fix_high_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            const SizedBox(width: 6),
                            const Text(
                              'Kalanları yeniden ör',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
