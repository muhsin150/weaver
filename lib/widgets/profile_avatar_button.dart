// ============================================================================
// SAĞ ÜST PROFIL SİMGESİ (ProfileAvatarButton)
// ----------------------------------------------------------------------------
// Yazma ve Plan ekranlarının sağ üst köşesinde görünür:
//   - Kullanıcı giriş yapmışsa: fotoğrafını veya sıcak kil/sarı tonunda
//     baş harfini + küçük yeşil/kil senkron noktasını gösterir; basınca
//     `ProfileScreen` açılır.
//   - Giriş yapmamışsa: sade çerçeveli kişi ikonu gösterir; basınca
//     `AuthScreen` açılır.
// ============================================================================

import 'package:flutter/material.dart';

import '../animations/weave_route.dart';
import '../screens/auth_screen.dart';
import '../screens/profile_screen.dart';
import '../state/auth_controller.dart';
import '../state/plan_controller.dart';
import '../theme/app_theme.dart';

class ProfileAvatarButton extends StatelessWidget {
  const ProfileAvatarButton({
    super.key,
    required this.auth,
    required this.planController,
  });

  final AuthController auth;
  final PlanController planController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final profile = auth.profile;
        final signedIn = profile != null;
        final hasPhoto = signedIn && profile.photoUrl.isNotEmpty;

        return Tooltip(
          message: signedIn ? '${profile.effectiveName} · Profil' : 'Giriş yap / Kayıt ol',
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                WeaveRoute(
                  page: signedIn
                      ? ProfileScreen(auth: auth, planController: planController)
                      : AuthScreen(auth: auth),
                ),
              );
            },
            customBorder: const CircleBorder(),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: signedIn ? AppColors.peach : AppColors.surface,
                    border: Border.all(
                      color: signedIn
                          ? AppColors.clayLight.withValues(alpha: 0.9)
                          : AppColors.border.withValues(alpha: 0.8),
                      width: signedIn ? 1.4 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: hasPhoto
                      ? Image.network(
                          profile.photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Center(
                            child: Text(
                              profile.initials,
                              style: AppTheme.serif(
                                size: 14,
                                weight: FontWeight.w600,
                                color: AppColors.clay,
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: signedIn
                              ? Text(
                                  profile.initials,
                                  style: AppTheme.serif(
                                    size: 14,
                                    weight: FontWeight.w600,
                                    color: AppColors.clay,
                                  ),
                                )
                              : const Icon(
                                  Icons.person_outline_rounded,
                                  size: 19,
                                  color: AppColors.ink,
                                ),
                        ),
                ),
                if (signedIn)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.clay,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.background,
                          width: 2,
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
