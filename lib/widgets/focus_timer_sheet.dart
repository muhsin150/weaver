// ============================================================================
// ODAK ZAMANLAYICISI (FocusTimerSheet)
// ----------------------------------------------------------------------------
// Öne çıkarılan "Şu an / Sıradaki" görev için sakin bir geri sayım penceresi.
// Görev süresini saniye saniye takip eder; bitince görevi tek dokunuşla
// tamamlandı olarak işaretler.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

class FocusTimerSheet extends StatefulWidget {
  const FocusTimerSheet({
    super.key,
    required this.task,
    required this.onComplete,
  });

  final Task task;
  final VoidCallback onComplete;

  @override
  State<FocusTimerSheet> createState() => _FocusTimerSheetState();
}

class _FocusTimerSheetState extends State<FocusTimerSheet> {
  late int _totalSeconds;
  late int _remainingSeconds;
  Timer? _timer;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _totalSeconds = (widget.task.durationMinutes.clamp(1, 240)) * 60;
    _remainingSeconds = _totalSeconds;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleRunning() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    if (_remainingSeconds <= 0) {
      _remainingSeconds = _totalSeconds;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _running = false;
        });
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _remainingSeconds = _totalSeconds;
    });
  }

  String _format(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _totalSeconds == 0
        ? 0.0
        : ((_totalSeconds - _remainingSeconds) / _totalSeconds).clamp(0.0, 1.0);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Odak Oturumu',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.clay,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.task.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.serif(size: 20, weight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            Text(
              _format(_remainingSeconds),
              style: AppTheme.serif(
                size: 44,
                weight: FontWeight.w600,
                color: AppColors.clay,
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: AppColors.surfaceSoft,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.clay),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Sıfırla',
                  onPressed: _reset,
                  style: IconButton.styleFrom(
                    side: const BorderSide(color: AppColors.border),
                    foregroundColor: AppColors.inkSoft,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _toggleRunning,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      _running
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 19,
                    ),
                    label: Text(
                      _running ? 'Duraklat' : 'Başlat',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      _timer?.cancel();
                      widget.onComplete();
                      Navigator.pop(context);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.ink,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text(
                      'Tamamlandı',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
