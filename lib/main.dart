// ============================================================================
// WEAVER — Başlangıç noktası
// ----------------------------------------------------------------------------
// Uygulama buradan başlar:
//   1. Türkçe tarih biçimlendirmesini hazırlar (ör. "14 Ekim Çarşamba"),
//   2. Telefonda kayıtlı bir plan var mı diye bakar,
//   3. Kayıtlı plan varsa doğrudan Plan ekranını, yoksa Yazma ekranını açar.
// ============================================================================

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'firebase_options.dart';
import 'screens/compose_screen.dart';
import 'screens/plan_screen.dart';
import 'state/auth_controller.dart';
import 'state/plan_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Üst durum çubuğu krem zeminle uyumlu görünsün.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // Türkçe gün ve ay isimlerini yükle.
  await initializeDateFormatting('tr_TR');

  // Firebase'i başlat (bağlantı veya test ortamında hata verirse misafir modda devam et).
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (_) {}

  final controller = PlanController();
  await controller.load();

  final auth = AuthController(planController: controller);
  await auth.init(ready: firebaseReady);

  runApp(WeaveApp(controller: controller, auth: auth));
}

class WeaveApp extends StatelessWidget {
  const WeaveApp({
    super.key,
    required this.controller,
    this.auth,
  });
  final PlanController controller;
  final AuthController? auth;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weaver',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) {
        return _MobileDeviceFrame(child: child ?? const SizedBox.shrink());
      },
      home: controller.hasPlan
          ? PlanScreen(controller: controller, auth: auth)
          : ComposeScreen(controller: controller, auth: auth),
    );
  }
}

/// Masaüstü / tarayıcı gibi geniş ekranlarda uygulamayı gerçek bir mobil telefon
/// kasası (396×852) içinde gösterir; gerçek telefonda ise tam ekran çalışır.
class _MobileDeviceFrame extends StatelessWidget {
  const _MobileDeviceFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Gerçek telefon veya dar pencere ise doğrudan tam ekran göster.
        if (constraints.maxWidth <= 500) {
          return child;
        }

        const phoneWidth = 396.0;
        final phoneHeight = (constraints.maxHeight - 40).clamp(680.0, 860.0);

        return Container(
          color: const Color(0xFFEAE3D9), // Sıcak taş rengi masaüstü arka planı
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Container(
            width: phoneWidth + 24,
            height: phoneHeight + 24,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1D1A), // Koyu sıcak antrasit telefon çerçevesi
              borderRadius: BorderRadius.circular(52),
              border: Border.all(
                color: const Color(0xFF3A3631),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 48,
                  offset: const Offset(0, 24),
                ),
                BoxShadow(
                  color: AppColors.clay.withValues(alpha: 0.08),
                  blurRadius: 32,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(40),
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: Size(phoneWidth, phoneHeight),
                  padding: const EdgeInsets.only(top: 36, bottom: 20),
                  viewPadding: const EdgeInsets.only(top: 36, bottom: 20),
                ),
                child: Stack(
                  children: [
                    // Uygulama ekranı
                    Positioned.fill(child: child),

                    // Üst telefon durum çubuğu ve kamera adası (Dynamic Island)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 34,
                      child: IgnorePointer(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                '09:41',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              Container(
                                width: 88,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F1D1A),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.signal_cellular_alt_rounded, size: 14, color: AppColors.ink),
                                  SizedBox(width: 4),
                                  Icon(Icons.wifi_rounded, size: 14, color: AppColors.ink),
                                  SizedBox(width: 4),
                                  Icon(Icons.battery_full_rounded, size: 15, color: AppColors.ink),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Alt mobil ana ekran çizgisi (Home Indicator)
                    Positioned(
                      bottom: 7,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            width: 124,
                            height: 4.5,
                            decoration: BoxDecoration(
                              color: AppColors.ink.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
