// ============================================================================
// TAKVİM SİMGESİ BUTONU (CalendarIconButton)
// ----------------------------------------------------------------------------
// Sağ üstteki profil simgesinin hemen yanında yer alır. Basıldığında güncel
// aylık Weaver takvimini (`CalendarScreen`) açar.
// ============================================================================

import 'package:flutter/material.dart';

import '../animations/weave_route.dart';
import '../screens/calendar_screen.dart';
import '../state/auth_controller.dart';
import '../state/plan_controller.dart';
import '../theme/app_theme.dart';

class CalendarIconButton extends StatelessWidget {
  const CalendarIconButton({
    super.key,
    required this.controller,
    this.auth,
  });

  final PlanController controller;
  final AuthController? auth;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final hasCalendarPlan = controller.calendarPlan != null;
        return Tooltip(
          message: 'Takvim',
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                WeaveRoute(
                  page: CalendarScreen(
                    controller: controller,
                    auth: auth,
                  ),
                ),
              );
            },
            customBorder: const CircleBorder(),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.surface,
                    border: Border.all(
                      color: AppColors.border.withValues(alpha: 0.8),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: AppColors.ink,
                  ),
                ),
                if (hasCalendarPlan)
                  Positioned(
                    right: -1,
                    top: -1,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: controller.isCalendarShowingActive
                            ? AppColors.clay
                            : AppColors.butter,
                        border: Border.all(
                          color: AppColors.background,
                          width: 1.6,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
