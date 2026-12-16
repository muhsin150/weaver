// ============================================================================
// KİMLİK DOĞRULAMA & PROFİL TESTLERİ
// ----------------------------------------------------------------------------
// `UserProfile` dönüştürücülerini, `AuthController` misafir modunu ve
// sağ üst profil simgesinin (`ProfileAvatarButton`) açılış durumunu doğrular.
// ============================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weave/models/user_profile.dart';
import 'package:weave/screens/auth_screen.dart';
import 'package:weave/screens/compose_screen.dart';
import 'package:weave/state/auth_controller.dart';
import 'package:weave/state/plan_controller.dart';
import 'package:weave/widgets/profile_avatar_button.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('tr_TR');
  });

  test('UserProfile baş harf, isim ve Firestore verisini doğru üretir', () {
    final now = DateTime(2026, 12, 13, 15, 30);
    final p = UserProfile(
      uid: 'u123',
      displayName: 'Muhsin Yılmaz',
      email: 'muhsin@example.com',
      photoUrl: '',
      provider: 'password',
      createdAt: now,
      updatedAt: now,
    );

    expect(p.effectiveName, 'Muhsin Yılmaz');
    expect(p.initials, 'MY');
    expect(p.providerLabel, 'E-posta & Şifre');

    final map = p.toFirestoreCreate();
    expect(map['uid'], 'u123');
    expect(map['provider'], 'password');
    expect(map['createdAt'], isA<Timestamp>());
    expect(map.keys.toSet(), {
      'uid',
      'displayName',
      'email',
      'photoUrl',
      'provider',
      'createdAt',
      'updatedAt',
    });
  });

  testWidgets('Sağ üst profil simgesine basılınca Giriş / Kayıt ekranı açılır',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final planCtrl = PlanController();
    await planCtrl.load();
    final authCtrl = AuthController(enabled: false, planController: planCtrl);
    await authCtrl.init(ready: false);

    await tester.pumpWidget(
      MaterialApp(
        home: ComposeScreen(controller: planCtrl, auth: authCtrl),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final avatarBtn = find.byType(ProfileAvatarButton);
    expect(avatarBtn, findsOneWidget);

    await tester.tap(avatarBtn);
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Giriş Yap'), findsOneWidget);
    expect(find.text('Kayıt Ol'), findsOneWidget);
    expect(find.text('Google ile devam et'), findsOneWidget);
  });
}
