// ============================================================================
// PROFİL EKRANI (ProfileScreen)
// ----------------------------------------------------------------------------
// Sağ üstteki profil simgesine basıldığında açılır. Kullanıcının:
//   - Hesap bilgilerini (avatar, ad, e-posta, giriş yöntemi) gösterir,
//   - İsmini düzenleyip Firestore'a kaydetmesini sağlar,
//   - Bulut senkron durumunu ve aktif plan istatistiklerini özetler,
//   - E-posta hesapları için şifre sıfırlama bağlantısı gönderir,
//   - Güvenli şekilde çıkış yapmasını sağlar.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../animations/weave_route.dart';
import '../models/plan.dart';
import '../state/auth_controller.dart';
import '../state/plan_controller.dart';
import '../theme/app_theme.dart';
import 'plan_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.auth,
    required this.planController,
  });

  final AuthController auth;
  final PlanController planController;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  AuthController get _auth => widget.auth;
  PlanController get _plan => widget.planController;

  Future<void> _editName() async {
    final current = _auth.profile;
    if (current == null) return;
    final ctrl = TextEditingController(text: current.displayName);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('İsmini düzenle', style: AppTheme.serif(size: 21)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Görünen ad',
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç', style: TextStyle(color: AppColors.inkSoft)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final ok = await _auth.updateDisplayName(ctrl.text);
    if (!mounted) return;
    _showSnack(
      ok
          ? 'Adın güncellendi.'
          : (_auth.error ?? 'Ad güncellenirken sorun oluştu.'),
    );
  }

  Future<void> _sendReset() async {
    final email = _auth.profile?.email ?? '';
    if (email.isEmpty) return;
    final ok = await _auth.sendPasswordReset(email);
    if (!mounted) return;
    _showSnack(
      ok
          ? '$email adresine şifre sıfırlama bağlantısı gönderildi.'
          : (_auth.error ?? 'Bağlantı gönderilemedi.'),
    );
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Çıkış yapılsın mı?', style: AppTheme.serif(size: 21)),
        content: const Text(
          'Hesabından çıkış yapılacak. Planların Firestore üzerinde kayıtlı '
          'kalmaya devam eder.',
          style: TextStyle(color: AppColors.inkSoft, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç', style: TextStyle(color: AppColors.inkSoft)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Çıkış yap'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _renamePlan(Plan plan) async {
    final ctrl = TextEditingController(
      text: plan.title.isNotEmpty ? plan.title : plan.displayTitle,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Planına isim ver', style: AppTheme.serif(size: 21)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Plan adı',
            hintText: 'Örn: Final Haftası',
            counterText: '',
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç', style: TextStyle(color: AppColors.inkSoft)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await _plan.renamePlan(plan.id, ctrl.text);
    if (!mounted) return;
    _showSnack('Plan adı güncellendi.');
  }

  Future<void> _openPlan(Plan plan) async {
    await _plan.openRecentPlan(plan);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      WeaveRoute(page: PlanScreen(controller: _plan, auth: _auth)),
      (_) => false,
    );
  }

  Future<void> _deletePlan(Plan plan, bool isActive) async {
    if (isActive) {
      await _plan.clearPlan();
    }
    await _plan.deleteRecentPlan(plan.id);
    if (!mounted) return;
    _showSnack('Plan kaldırıldı.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_auth, _plan]),
      builder: (context, _) {
        final profile = _auth.profile;
        if (profile == null) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Oturum kapalı · Geri dön'),
                ),
              ),
            ),
          );
        }

        final activePlan = _plan.plan;
        final recent = _plan.recentPlans;
        final plans = <Plan>[
          ...recent,
          if (activePlan != null && recent.every((p) => p.id != activePlan.id))
            activePlan,
        ];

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
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: AppColors.ink),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Profilin',
                      style: AppTheme.serif(size: 22, weight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Kullanıcı kartı
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: AppTheme.cardDecoration(radius: 24),
                  child: Column(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.peach,
                          border:
                              Border.all(color: AppColors.clayLight, width: 2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: profile.photoUrl.isNotEmpty
                            ? Image.network(
                                profile.photoUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Center(
                                  child: Text(
                                    profile.initials,
                                    style: AppTheme.serif(
                                      size: 26,
                                      weight: FontWeight.w600,
                                      color: AppColors.clay,
                                    ),
                                  ),
                                ),
                              )
                            : Center(
                                child: Text(
                                  profile.initials,
                                  style: AppTheme.serif(
                                    size: 26,
                                    weight: FontWeight.w600,
                                    color: AppColors.clay,
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              profile.effectiveName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.serif(
                                size: 22,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'İsmi düzenle',
                            onPressed: _auth.isBusy ? null : _editName,
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 17,
                              color: AppColors.clay,
                            ),
                          ),
                        ],
                      ),
                      if (profile.email.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          profile.email,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          _Badge(
                            icon: profile.provider == 'google'
                                ? Icons.verified_user_outlined
                                : Icons.mail_outline_rounded,
                            label: profile.providerLabel,
                            bg: AppColors.surfaceSoft,
                            fg: AppColors.ink,
                          ),
                          const _Badge(
                            icon: Icons.cloud_done_outlined,
                            label: 'Bulut ile senkronize',
                            bg: AppColors.butterLight,
                            fg: AppColors.ink,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const WeaveDivider(verticalPadding: 18),

                // Planlarım bölümü
                _buildMyPlansSection(plans, activePlan),
                const WeaveDivider(verticalPadding: 18),

                if (profile.provider == 'password' &&
                    profile.email.isNotEmpty) ...[
                  _ActionTile(
                    icon: Icons.lock_reset_rounded,
                    title: 'Şifre sıfırlama e-postası gönder',
                    subtitle: profile.email,
                    onTap: _auth.isBusy ? null : _sendReset,
                  ),
                  const SizedBox(height: 10),
                ],

                _ActionTile(
                  icon: Icons.logout_rounded,
                  title: 'Çıkış yap',
                  subtitle: 'Oturumu kapat ve misafir moda dön',
                  isDanger: true,
                  onTap: _auth.isBusy ? null : _confirmSignOut,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMyPlansSection(List<Plan> plans, Plan? activePlan) {
    final dateFmt = DateFormat('d MMM', 'tr_TR');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Planlarım',
              style: AppTheme.serif(size: 19, weight: FontWeight.w600),
            ),
            const Spacer(),
            Text(
              '${plans.length} plan',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.inkSoft,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (plans.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: AppTheme.cardDecoration(radius: 20),
            child: const Text(
              'Henüz kayıtlı plan yok. İlk planını ördüğünde burada listelenir.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.inkSoft,
              ),
            ),
          )
        else
          for (var i = 0; i < plans.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildPlanCard(
              plans[i],
              isActive: activePlan?.id == plans[i].id && plans[i].id.isNotEmpty,
              dateFmt: dateFmt,
            ),
          ],
      ],
    );
  }

  Widget _buildPlanCard(
    Plan plan, {
    required bool isActive,
    required DateFormat dateFmt,
  }) {
    final total = plan.tasks.length;
    final done = plan.doneCount;

    return Container(
      decoration: AppTheme.cardDecoration(radius: 20).copyWith(
        border: isActive
            ? Border.all(color: AppColors.clayLight, width: 1.2)
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openPlan(plan),
          borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 10, 14),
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
                      style: AppTheme.serif(size: 15.5, weight: FontWeight.w600),
                    ),
                  ),
                  if (isActive) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.clay.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Aktif',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.clay,
                        ),
                      ),
                    ),
                  ],
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'İsim ver',
                    onPressed: () => _renamePlan(plan),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 17,
                      color: AppColors.clay,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Planı kaldır',
                    onPressed: () => _deletePlan(plan, isActive),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Row(
                  children: [
                    Text(
                      '${dateFmt.format(plan.startDate)} · ${plan.dayCount} gün · ${plan.pace.label}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.clay,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$done/$total görev',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ClipRRect(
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
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () async {
                        if (isActive) {
                          await _plan.deactivatePlan();
                          if (!mounted) return;
                          _showSnack('Plan aktiflikten çıkarıldı.');
                        } else {
                          await _plan.activatePlan(plan);
                          if (!mounted) return;
                          _showSnack(
                              '"${plan.displayTitle}" aktif plan yapıldı.');
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.surfaceSoft
                              : AppColors.clay.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isActive
                                ? AppColors.border
                                : AppColors.clayLight.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isActive
                                  ? Icons.pause_circle_outline_rounded
                                  : Icons.check_circle_outline_rounded,
                              size: 13.5,
                              color: isActive
                                  ? AppColors.inkSoft
                                  : AppColors.clay,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isActive ? 'Aktiflikten çıkar' : 'Aktifleştir',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isActive
                                    ? AppColors.inkSoft
                                    : AppColors.clay,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'Aç →',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.clay,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.clay),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isDanger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(radius: 20).copyWith(
        border: isDanger
            ? Border.all(color: AppColors.missedLight, width: 1)
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isDanger ? AppColors.missed : AppColors.ink,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: isDanger ? AppColors.missed : AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.inkFaint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
