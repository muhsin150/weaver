// ============================================================================
// GİRİŞ & KAYIT EKRANI (AuthScreen)
// ----------------------------------------------------------------------------
// Kullanıcının Weaver'a gerçek hesapla giriş yapmasını veya yeni hesap
// açmasını sağlar:
//   - E-posta & Şifre ile kayıt (ad soyad dahil)
//   - E-posta & Şifre ile giriş + Şifre sıfırlama bağlantısı
//   - Google ile tek dokunuşta giriş
//   - "Şimdilik misafir devam et" seçeneği
// ============================================================================

import 'package:flutter/material.dart';

import '../animations/neural_weave.dart';
import '../animations/traced_button.dart';
import '../state/auth_controller.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.auth});
  final AuthController auth;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _isRegister = false;
  bool _obscurePassword = true;

  AuthController get _auth => widget.auth;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    final ok = _isRegister
        ? await _auth.signUpWithEmail(
            name: _name.text,
            email: _email.text,
            password: _password.text,
          )
        : await _auth.signInWithEmail(
            email: _email.text,
            password: _password.text,
          );

    if (!mounted) return;
    if (ok) {
      _showSnack(
        _isRegister
            ? 'Hoş geldin! Hesabın oluşturuldu ve planın buluta bağlandı.'
            : 'Tekrar hoş geldin! Hesabın senkronize edildi.',
      );
      Navigator.of(context).pop(true);
    } else if (_auth.error != null) {
      _showSnack(_auth.error!);
    }
  }

  Future<void> _submitGoogle() async {
    FocusScope.of(context).unfocus();
    final ok = await _auth.signInWithGoogle();
    if (!mounted) return;
    if (ok) {
      _showSnack('Google hesabınla giriş yapıldı.');
      Navigator.of(context).pop(true);
    } else if (_auth.error != null) {
      _showSnack(_auth.error!);
    }
  }

  Future<void> _resetPassword() async {
    final resetCtrl = TextEditingController(text: _email.text.trim());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Şifre sıfırlama', style: AppTheme.serif(size: 21)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kayıtlı e-posta adresini yaz; şifre yenileme bağlantısını '
              'hemen gönderelim.',
              style: TextStyle(color: AppColors.inkSoft, height: 1.45),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: resetCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: _inputDecoration(
                label: 'E-posta',
                hint: 'ornek@eposta.com',
                icon: Icons.mail_outline_rounded,
              ),
            ),
          ],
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
            child: const Text('Gönder'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final targetEmail = resetCtrl.text.trim();
    if (targetEmail.isEmpty || !targetEmail.contains('@')) {
      _showSnack('Lütfen geçerli bir e-posta adresi yaz.');
      return;
    }

    final ok = await _auth.sendPasswordReset(targetEmail);
    if (!mounted) return;
    if (ok) {
      _showSnack('$targetEmail adresine şifre sıfırlama bağlantısı gönderildi.');
    } else if (_auth.error != null) {
      _showSnack(_auth.error!);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final busy = _auth.isBusy;

        return Scaffold(
          body: SafeArea(
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              behavior: HitTestBehavior.translucent,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Geri',
                        onPressed: busy ? null : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: AppColors.ink),
                      ),
                      const SizedBox(width: 4),
                      const NeuralWeave(
                        size: 32,
                        loop: false,
                        nodeCount: 7,
                        seed: 3,
                        strokeWidth: 1.3,
                        duration: Duration(milliseconds: 1400),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Weaver',
                        style: AppTheme.serif(size: 20, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    _isRegister ? 'Hesabını oluştur.' : "Weaver'a hoş geldin.",
                    style: AppTheme.serif(size: 30, weight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isRegister
                        ? 'Planların ve ilerlemen tüm cihazlarında güvenle saklansın.'
                        : 'Kaldığın yerden devam etmek için hesabına giriş yap.',
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.45,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Giriş Yap / Kayıt Ol sekmesi
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModeTab(
                            label: 'Giriş Yap',
                            selected: !_isRegister,
                            onTap: busy
                                ? null
                                : () {
                                    _auth.clearError();
                                    setState(() => _isRegister = false);
                                  },
                          ),
                        ),
                        Expanded(
                          child: _ModeTab(
                            label: 'Kayıt Ol',
                            selected: _isRegister,
                            onTap: busy
                                ? null
                                : () {
                                    _auth.clearError();
                                    setState(() => _isRegister = true);
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Form kartı
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.ink.withValues(alpha: 0.04),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_isRegister) ...[
                            TextFormField(
                              controller: _name,
                              enabled: !busy,
                              textCapitalization: TextCapitalization.words,
                              decoration: _inputDecoration(
                                label: 'Adın',
                                hint: 'Örn: Muhsin Yılmaz',
                                icon: Icons.person_outline_rounded,
                              ),
                              validator: (v) {
                                if (!_isRegister) return null;
                                if (v == null || v.trim().length < 2) {
                                  return 'Lütfen adını yaz (en az 2 karakter).';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _email,
                            enabled: !busy,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            decoration: _inputDecoration(
                              label: 'E-posta',
                              hint: 'ornek@eposta.com',
                              icon: Icons.mail_outline_rounded,
                            ),
                            validator: (v) {
                              final text = (v ?? '').trim();
                              if (text.isEmpty || !text.contains('@')) {
                                return 'Geçerli bir e-posta adresi gir.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _password,
                            enabled: !busy,
                            obscureText: _obscurePassword,
                            decoration: _inputDecoration(
                              label: 'Şifre',
                              hint: 'En az 6 karakter',
                              icon: Icons.lock_outline_rounded,
                              suffix: IconButton(
                                onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 19,
                                  color: AppColors.inkSoft,
                                ),
                              ),
                            ),
                            validator: (v) {
                              if ((v ?? '').length < 6) {
                                return 'Şifre en az 6 karakter olmalı.';
                              }
                              return null;
                            },
                          ),
                          if (!_isRegister)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: busy ? null : _resetPassword,
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.clay,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 6),
                                ),
                                child: const Text(
                                  'Şifremi unuttum',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: 16),
                          TracedButton(
                            label: _isRegister ? 'Hesap oluştur' : 'Giriş yap',
                            icon: Icons.arrow_forward_rounded,
                            loading: busy,
                            onPressed: busy ? null : _submitEmail,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Ayırıcı
                  Row(
                    children: [
                      const Expanded(child: Divider(color: AppColors.border)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'veya',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.inkSoft.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider(color: AppColors.border)),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Google ile giriş butonu
                  OutlinedButton(
                    onPressed: busy ? null : _submitGoogle,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.border, width: 1.2),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.peach,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'G',
                            style: AppTheme.serif(
                              size: 14,
                              weight: FontWeight.w700,
                              color: AppColors.clay,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Google ile devam et',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  Center(
                    child: TextButton(
                      onPressed: busy ? null : () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.inkSoft,
                      ),
                      child: const Text(
                        'Şimdilik misafir devam et',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 19, color: AppColors.inkSoft),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.background,
      labelStyle: const TextStyle(color: AppColors.inkSoft, fontSize: 14),
      hintStyle: const TextStyle(color: AppColors.inkFaint, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.clay, width: 1.5),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : const [],
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.ink : AppColors.inkSoft,
            ),
          ),
        ),
      ),
    );
  }
}
