// ============================================================================
// WEAVER DOCK: Yüzen editöryal alt gezinme kapsülü
// ----------------------------------------------------------------------------
// Üst barı sade tutmak için ana görünümler (Akış, Sinir Ağı, Takvim, Yeni)
// ekranın altında sıcak fildişi bir kapsülde toplanır.
// ============================================================================

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum WeaverDockTab { flow, mindMap, calendar, compose }

class WeaverDock extends StatelessWidget {
  const WeaverDock({
    super.key,
    required this.activeTab,
    required this.onFlowTap,
    required this.onMindMapTap,
    required this.onCalendarTap,
    required this.onComposeTap,
    this.hasCalendarPlan = false,
  });

  final WeaverDockTab activeTab;
  final VoidCallback onFlowTap;
  final VoidCallback onMindMapTap;
  final VoidCallback onCalendarTap;
  final VoidCallback onComposeTap;
  final bool hasCalendarPlan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _DockItem(
              icon: Icons.view_agenda_outlined,
              activeIcon: Icons.view_agenda_rounded,
              label: 'Akış',
              selected: activeTab == WeaverDockTab.flow,
              onTap: onFlowTap,
            ),
          ),
          Expanded(
            child: _DockItem(
              icon: Icons.hub_outlined,
              activeIcon: Icons.hub_rounded,
              label: 'Sinir Ağı',
              selected: activeTab == WeaverDockTab.mindMap,
              onTap: onMindMapTap,
            ),
          ),
          Expanded(
            child: Tooltip(
              message: 'Takvim',
              child: _DockItem(
                icon: Icons.calendar_month_outlined,
                activeIcon: Icons.calendar_month_rounded,
                label: 'Takvim',
                selected: activeTab == WeaverDockTab.calendar,
                showDot: hasCalendarPlan,
                onTap: onCalendarTap,
              ),
            ),
          ),
          Expanded(
            child: Tooltip(
              message: 'Yeni plan',
              child: _DockItem(
                icon: Icons.edit_note_outlined,
                activeIcon: Icons.edit_note_rounded,
                label: 'Yeni',
                selected: activeTab == WeaverDockTab.compose,
                onTap: onComposeTap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.showDot = false,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? AppColors.peach : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  size: 19,
                  color: selected ? AppColors.clay : AppColors.inkSoft,
                ),
                if (showDot && !selected)
                  Positioned(
                    right: -3,
                    top: -2,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.clay,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.clay : AppColors.inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
