// ============================================================================
// DÜŞÜNME EKRANI
// ----------------------------------------------------------------------------
// Gemini plan hazırlarken ekranın üzerine gelen katman.
// Ortada sinir ağı animasyonu döner, altında değişen kısa mesajlar görünür.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';

import '../animations/neural_weave.dart';
import '../theme/app_theme.dart';

class ThinkingOverlay extends StatefulWidget {
  const ThinkingOverlay({super.key, this.rescheduling = false});

  /// Yeniden planlama sırasında farklı mesajlar gösterilir.
  final bool rescheduling;

  @override
  State<ThinkingOverlay> createState() => _ThinkingOverlayState();
}

class _ThinkingOverlayState extends State<ThinkingOverlay> {
  static const _createMessages = [
    'Sorumluluklarını okuyorum',
    'Önceliklerini tartıyorum',
    'Günlerine yayıyorum',
    'Aralara nefes payı bırakıyorum',
    'Son dokunuşları yapıyorum',
  ];
  static const _rescheduleMessages = [
    'Yarım kalanlara bakıyorum',
    'Boş zamanlarını buluyorum',
    'Yeni bir düzen örüyorum',
    'Son dokunuşları yapıyorum',
  ];

  int _index = 0;
  Timer? _timer;

  List<String> get _messages =>
      widget.rescheduling ? _rescheduleMessages : _createMessages;

  @override
  void initState() {
    super.initState();
    // Her 2.6 saniyede bir sonraki mesaja geç (sonuncuda dur).
    _timer = Timer.periodic(const Duration(milliseconds: 2600), (_) {
      if (_index < _messages.length - 1) setState(() => _index++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background.withValues(alpha: 0.96),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const NeuralWeave(size: 220, nodeCount: 16),
            const SizedBox(height: 28),
            // Mesaj değişirken eskisi yukarı kayıp kaybolur, yenisi aşağıdan gelir.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.4),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: Text(
                _messages[_index],
                key: ValueKey(_index),
                style: AppTheme.serif(size: 20, color: AppColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
