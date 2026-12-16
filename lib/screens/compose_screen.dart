// ============================================================================
// YAZMA EKRANI (Uygulamanın açılış ekranı)
// ----------------------------------------------------------------------------
// Kullanıcı aklındaki sorumlulukları yazar, planın süresini seçer ve
// "Planımı ör" butonuna basar. Gemini planı hazırlarken düşünme ekranı
// gösterilir; plan hazır olunca çizgi animasyonuyla plan ekranına geçilir.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../animations/neural_weave.dart';
import '../animations/traced_button.dart';
import '../animations/weave_route.dart';
import '../models/plan.dart';
import '../services/gemini_service.dart';
import '../state/auth_controller.dart';
import '../state/plan_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/calendar_icon_button.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/thinking_overlay.dart';
import 'plan_screen.dart';

class ComposeScreen extends StatefulWidget {
  const ComposeScreen({
    super.key,
    required this.controller,
    this.auth,
  });
  final PlanController controller;
  final AuthController? auth;

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

/// Süre seçenekleri: (ekranda görünen yazı, gün sayısı)
const _presets = <(String, int)>[
  ('Bugün', 1),
  ('3 gün', 3),
  ('1 hafta', 7),
  ('1 ay', 30),
];

/// Hızlı ekleme önerileri: dokununca metne eklenir.
const _suggestions = [
  'Her gün 30 dk spor',
  'Sınava çalışmam lazım',
  'Evi toparla',
  'Kitap oku',
  'Arkadaşımı ara',
];

/// Tek dokunuşla denenebilecek hazır örnek senaryolar: (başlık, süre etiketi, gün, metin)
const _sampleScenarios = <(String, String, int, String)>[
  (
    'Dengeli Bir Gün',
    'Bugün · 5 görev',
    1,
    '30 dakika açık hava yürüyüşü, proje sunumunu hazırla, faturaları ve '
        'market alışverişini hallet, çalışma masamı toparla, akşam 40 dakika kitap oku',
  ),
  (
    'Sınav & Proje Kampı',
    '3 gün · 9 görev',
    3,
    'Fizik sınavına çalış, bitirme tezi literatür taraması, her gün 30 dk koşu, '
        'odamı ve çalışma masamı toparla, arkadaşlarımla kahve molası, '
        'hocaya proje maili gönder',
  ),
  (
    'Yoğun Hafta Akışı',
    '1 hafta · 12+ görev',
    7,
    'Haftada 3 gün sabah sporu, mobil uygulama ders projesi, haftalık ekip '
        'toplantısı hazırlığı, ev temizliği ve çamaşırlar, aile ziyareti, '
        'her gün 30 dk kitap okuma, market alışverişi',
  ),
];

class _ComposeScreenState extends State<ComposeScreen> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  int _days = 1;
  bool _customSelected = false;
  PlanPace _pace = PlanPace.balanced;

  PlanController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    // Yazı değişince butonun aktif/pasif durumu güncellensin.
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 6) return 'İyi geceler';
    if (h < 12) return 'Günaydın';
    if (h < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

  /// "Planımı ör" butonuna basılınca çalışır.
  Future<void> _submit() async {
    final input = _text.text.trim();
    if (input.isEmpty) return;
    _focus.unfocus(); // klavyeyi kapat

    try {
      await _c.createPlan(input, _days, pace: _pace);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        WeaveRoute(page: PlanScreen(controller: _c, auth: widget.auth)),
      );
    } on PlanningException catch (e) {
      _showError(e.message);
    } catch (e, st) {
      debugPrint('Plan oluşturma hatası: $e\n$st');
      _showError('Beklenmeyen bir sorun oluştu. Lütfen tekrar dene.');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Kullanıcı aşağıdayken metne bir şey eklediğinde yukarıya kaydırır.
  void _scrollToComposerIfNeeded() {
    if (_scroll.hasClients && _scroll.offset > 40) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Öneri çipine dokununca metnin sonuna ekler.
  void _addSuggestion(String s) {
    final current = _text.text.trim();
    _text.text = current.isEmpty ? s : '$current, ${s.toLowerCase()}';
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
    _scrollToComposerIfNeeded();
  }

  /// "Özel" süre için alttan açılan pencere.
  Future<void> _pickCustomDays() async {
    var value = (_customSelected ? _days : 5).toDouble();
    final result = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Kaç günlük plan?', style: AppTheme.serif(size: 22)),
              const SizedBox(height: 18),
              Text(
                '${value.round()} gün',
                style: AppTheme.serif(size: 40, color: AppColors.clay, weight: FontWeight.w600),
              ),
              Slider(
                value: value,
                min: 2,
                max: 30,
                divisions: 28,
                activeColor: AppColors.clay,
                inactiveColor: AppColors.surfaceSoft,
                onChanged: (v) => setSheet(() => value = v),
              ),
              const SizedBox(height: 8),
              TracedButton(
                label: 'Tamam',
                onPressed: () => Navigator.pop(context, value.round()),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null) {
      setState(() {
        _days = result;
        _customSelected = true;
      });
    }
  }

  /// Hazır örnek senaryolardan birini seçer; [autoSubmit] true ise hemen planlar.
  Future<void> _applyScenario(String text, int days, {bool autoSubmit = false}) async {
    setState(() {
      _text.text = text;
      _text.selection = TextSelection.collapsed(offset: text.length);
      _days = days;
      _customSelected = false;
    });
    if (autoSubmit) {
      await _submit();
    } else {
      _scrollToComposerIfNeeded();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => Stack(
        children: [
          Scaffold(
            body: SafeArea(
              child: GestureDetector(
                // Boş bir yere dokununca klavye kapansın.
                onTap: () => _focus.unfocus(),
                behavior: HitTestBehavior.translucent,
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 36),
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 18),
                    Text(
                      '$_greeting.',
                      style: AppTheme.serif(size: 18, color: AppColors.inkSoft),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Aklında neler var?',
                      style: AppTheme.serif(size: 32, weight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Yapman gerekenleri olduğu gibi yaz. Hangi gün, hangi saatte '
                      'ne yapacağını ben planlayayım.',
                      style: TextStyle(fontSize: 15, height: 1.45, color: AppColors.inkSoft),
                    ),
                    const SizedBox(height: 18),
                    // Birincil odak: Ferah yazma kutusu, süre, tempo ve "Planımı ör" butonu
                    _buildComposer(),
                    const SizedBox(height: 18),
                    Text(
                      'SÜRE',
                      style: AppTheme.eyebrowStyle(),
                    ),
                    const SizedBox(height: 8),
                    _buildDurationChips(),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          'TEMPO',
                          style: AppTheme.eyebrowStyle(),
                        ),
                        const Spacer(),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            _pace.description,
                            key: ValueKey(_pace),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildPaceSelector(),
                    const SizedBox(height: 18),
                    TracedButton(
                      label: 'Planımı ör',
                      icon: Icons.arrow_forward_rounded,
                      loading: _c.isBusy,
                      onPressed: _text.text.trim().isEmpty ? null : _submit,
                    ),
                    const WeaveDivider(verticalPadding: 26),
                    if (_c.recentPlans.isNotEmpty) ...[
                      _buildRecentPlans(),
                      const SizedBox(height: 22),
                    ],
                    // İkincil bölüm: İlham veren hazır senaryolar ve hızlı ekleme çipleri
                    _buildSampleScenarios(),
                    const SizedBox(height: 20),
                    Text(
                      'HIZLI EKLE',
                      style: AppTheme.eyebrowStyle(),
                    ),
                    const SizedBox(height: 8),
                    _buildSuggestions(),
                  ],
                ),
              ),
            ),
          ),

          // Gemini çalışırken düşünme ekranı yumuşakça belirir.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: _c.isBusy ? const ThinkingOverlay() : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        // Logo: açılışta bir kez çizilen küçük sinir ağı
        const NeuralWeave(
          size: 40,
          loop: false,
          nodeCount: 7,
          seed: 3,
          strokeWidth: 1.3,
          duration: Duration(milliseconds: 1600),
        ),
        const SizedBox(width: 8),
        Text('Weaver', style: AppTheme.serif(size: 22, weight: FontWeight.w600)),
        const Spacer(),
        CalendarIconButton(controller: _c, auth: widget.auth),
        if (widget.auth != null) ...[
          const SizedBox(width: 8),
          ProfileAvatarButton(auth: widget.auth!, planController: _c),
        ],
      ],
    );
  }

  Future<void> _openRecentPlan(Plan plan) async {
    await _c.openRecentPlan(plan);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      WeaveRoute(page: PlanScreen(controller: _c, auth: widget.auth)),
    );
  }

  /// Geçmiş planlara tek dokunuşla dönüş sağlayan yatay mini kartlar.
  Widget _buildRecentPlans() {
    final plans = _c.recentPlans;
    final dateFmt = DateFormat('d MMM', 'tr_TR');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded, size: 13, color: AppColors.clay),
                  SizedBox(width: 5),
                  Text(
                    'Son Planların',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Tek dokunuşla dön',
                style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 118,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: plans.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final plan = plans[index];
              final total = plan.tasks.length;
              final done = plan.doneCount;
              return GestureDetector(
                onTap: () => _openRecentPlan(plan),
                child: Container(
                  width: 226,
                  padding: const EdgeInsets.all(14),
                  decoration: AppTheme.cardDecoration(radius: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              plan.displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.serif(
                                size: 14.5,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => _c.deleteRecentPlan(plan.id),
                            behavior: HitTestBehavior.opaque,
                            child: const Tooltip(
                              message: 'Geçmişten kaldır',
                              child: Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: AppColors.inkFaint,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${dateFmt.format(plan.startDate)} · ${plan.dayCount} gün · ${plan.pace.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.clay,
                        ),
                      ),
                      const Spacer(),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : done / total,
                          minHeight: 4,
                          backgroundColor: AppColors.surfaceSoft,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.clay,
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$done/$total görev',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkSoft,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.clay.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Aktifleştir',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.clay,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Hazır örnek senaryo kartları: kullanıcı tek dokunuşla metni doldurabilir
  /// veya "Hemen ör" diyerek doğrudan örnek planı oluşturabilir.
  Widget _buildSampleScenarios() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.butter.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_outlined, size: 13, color: AppColors.clay),
                  SizedBox(width: 5),
                  Text(
                    'İlham al',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Tek dokunuşla dene',
                style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 116,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _sampleScenarios.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final (title, badge, days, sampleText) = _sampleScenarios[index];
              final isSelected = _text.text.trim() == sampleText.trim() && _days == days;
              return GestureDetector(
                onTap: () => _applyScenario(sampleText, days),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 215,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.peach.withValues(alpha: 0.7)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: isSelected
                        ? Border.all(color: AppColors.clay, width: 1.3)
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: 0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.serif(
                                size: 14.5,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _c.isBusy
                                ? null
                                : () => _applyScenario(sampleText, days, autoSubmit: true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.clay.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Ör →',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.clay,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        badge,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.clay,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Expanded(
                        child: Text(
                          sampleText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildComposer() {
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: focused
            ? Border.all(color: AppColors.clayLight, width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
            color: (focused ? AppColors.clay : AppColors.ink)
                .withValues(alpha: focused ? 0.10 : 0.045),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Focus(
            onFocusChange: (_) => setState(() {}),
            child: TextField(
              controller: _text,
              focusNode: _focus,
              minLines: 4,
              maxLines: 9,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 16, height: 1.5, color: AppColors.ink),
              cursorColor: AppColors.clay,
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterText: '',
                hintText:
                    'Örn: Cuma günü fizik sınavım var, her gün biraz çalışmalıyım. '
                    'Salı akşamı annemleri ziyaret edeceğim. Haftada 3 gün koşu, '
                    'faturaları öde, odamı topla...',
                hintStyle: TextStyle(color: AppColors.inkFaint, height: 1.5),
              ),
            ),
          ),
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 15, color: AppColors.clay),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Ne kadar detay, o kadar iyi plan',
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
              ),
              // Metin varsa temizleme butonu görünsün.
              AnimatedOpacity(
                opacity: _text.text.isEmpty ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Temizle',
                  onPressed: _text.text.isEmpty ? null : () => _text.clear(),
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.inkSoft),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in _suggestions)
          _SoftChip(
            label: '+ $s',
            selected: false,
            onTap: () => _addSuggestion(s),
            small: true,
          ),
      ],
    );
  }

  Widget _buildDurationChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, days) in _presets)
          _SoftChip(
            label: label,
            selected: !_customSelected && _days == days,
            onTap: () => setState(() {
              _days = days;
              _customSelected = false;
            }),
          ),
        _SoftChip(
          label: _customSelected ? '$_days gün' : 'Özel',
          icon: Icons.tune_rounded,
          selected: _customSelected,
          onTap: _pickCustomDays,
        ),
      ],
    );
  }

  /// Sakin / Dengeli / Yoğun tempo seçici çubuğu.
  Widget _buildPaceSelector() {
    IconData iconFor(PlanPace pace) {
      switch (pace) {
        case PlanPace.calm:
          return Icons.spa_outlined;
        case PlanPace.balanced:
          return Icons.balance_rounded;
        case PlanPace.intense:
          return Icons.local_fire_department_outlined;
      }
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final pace in PlanPace.values)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _pace = pace),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: _pace == pace ? AppColors.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: _pace == pace
                        ? [
                            BoxShadow(
                              color: AppColors.ink.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        iconFor(pace),
                        size: 15,
                        color: _pace == pace ? AppColors.clay : AppColors.inkSoft,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        pace.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              _pace == pace ? FontWeight.w600 : FontWeight.w500,
                          color: _pace == pace ? AppColors.ink : AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Yumuşak köşeli seçim çipi. Seçilince koyu renge animasyonla geçer.
class _SoftChip extends StatelessWidget {
  const _SoftChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.small = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : (small ? AppColors.inkSoft : AppColors.ink);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: small ? 12 : 16,
          vertical: small ? 7 : 9,
        ),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.ink
              : (small ? AppColors.surfaceSoft : AppColors.surface),
          borderRadius: BorderRadius.circular(small ? 12 : 16),
          boxShadow: selected || small
              ? const []
              : [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: small ? 13 : 14.5,
                fontWeight: small ? FontWeight.w500 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
