// ============================================================================
// TEMA: Renkler, yazı tipleri ve genel görünüm
// ----------------------------------------------------------------------------
// Uygulamanın tüm renkleri burada tanımlı. Bir rengi değiştirmek istersen
// sadece buradan değiştir; her ekran bu değerleri kullanır.
// Tasarım dili: Claude uygulamasından esinlenen krem zemin, kil turuncusu
// vurgu, pastel sarı ve bol beyaz alan.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // --- Zemin ve yüzeyler ---
  static const Color background = Color(0xFFF6F1E8); // sıcak keten zemin
  static const Color surface = Color(0xFFFDFBF7); // sıcak fildişi kartlar
  static const Color surfaceSoft = Color(0xFFEDE6DA); // yulaf dokunuş kutular
  static const Color border = Color(0xFFE5DDD0); // çok ince çizgiler

  // --- Vurgu renkleri ---
  static const Color clay = Color(0xFFCC6B49); // terakota kil
  static const Color clayLight = Color(0xFFECC5B2); // açık şeftali
  static const Color peach = Color(0xFFF9EBE3); // çok açık şeftali zemin
  static const Color butter = Color(0xFFECC878); // pastel sarı
  static const Color butterLight = Color(0xFFFBF2D8); // çok açık sarı

  // --- Yazı renkleri ---
  static const Color ink = Color(0xFF26211D); // ana metin (sıcak espresso)
  static const Color inkSoft = Color(0xFF746B61); // ikincil metin
  static const Color inkFaint = Color(0xFFB0A79B); // pasif metin

  // --- Durum renkleri (pastel tutuldu, sert kırmızı/yeşil yok) ---
  static const Color done = clay; // tamamlanan görev
  static const Color missed = Color(0xFFB87A6D); // yapılamayan görev (soluk gül)
  static const Color missedLight = Color(0xFFF5E3DF);
}

/// Görev kategorileri için pastel renkler.
/// Gemini her göreve bir kategori verir; kartlardaki küçük nokta bu renkte olur.
class CategoryColors {
  static const Map<String, Color> map = {
    'is': Color(0xFFD97757), // iş
    'okul': Color(0xFFE6A456), // ders / okul
    'saglik': Color(0xFF9DB89A), // spor / sağlık (pastel adaçayı)
    'ev': Color(0xFFE8C26A), // ev işleri
    'sosyal': Color(0xFFD99A9A), // arkadaş / aile
    'kisisel': Color(0xFFB9A3C9), // hobi / kişisel gelişim
    'diger': Color(0xFFBDB5A8),
  };

  static const Map<String, String> labels = {
    'is': 'İş',
    'okul': 'Okul',
    'saglik': 'Sağlık',
    'ev': 'Ev',
    'sosyal': 'Sosyal',
    'kisisel': 'Kişisel',
    'diger': 'Diğer',
  };

  static Color of(String category) => map[category] ?? map['diger']!;
  static String labelOf(String category) => labels[category] ?? 'Diğer';
}

class AppTheme {
  /// Başlıklar için serif yazı tipi (zarif, kitap gibi).
  static TextStyle serif({
    double size = 28,
    FontWeight weight = FontWeight.w500,
    Color color = AppColors.ink,
    double height = 1.2,
  }) {
    return GoogleFonts.lora(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  /// Kartlar için yumuşak gölgeli, çerçevesiz yüzey dekorasyonu.
  static BoxDecoration cardDecoration({
    Color color = AppColors.surface,
    double radius = 20,
    bool bordered = false,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: bordered ? Border.all(color: AppColors.border) : null,
      boxShadow: [
        BoxShadow(
          color: AppColors.ink.withValues(alpha: 0.045),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: AppColors.ink.withValues(alpha: 0.02),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ],
    );
  }

  /// Küçük, büyük harfli editöryal etiket stili ("PAZARTESİ · 3 GÖREV", "SÜRE").
  static TextStyle eyebrowStyle({Color color = AppColors.inkSoft}) {
    return TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.0,
      color: color,
    );
  }

  /// Uygulamanın genel teması.
  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.clay,
        brightness: Brightness.light,
        surface: AppColors.surface,
        primary: AppColors.clay,
      ),
    );

    // Gövde yazıları için sade, okunaklı bir sans-serif.
    final textTheme = base.textTheme.apply(
      fontFamily: GoogleFonts.dmSans().fontFamily,
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );

    return base.copyWith(
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.background,
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }
}

/// Örgü imzasını taşıyan sade bölüm ayırıcı: ince yatay çizgi ve ortada minik kil düğümü.
class WeaveDivider extends StatelessWidget {
  const WeaveDivider({super.key, this.verticalPadding = 20});

  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: Row(
        children: [
          const Expanded(child: Divider(height: 1, color: AppColors.border)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Container(
              width: 5,
              height: 5,
              decoration: const BoxDecoration(
                color: AppColors.clayLight,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const Expanded(child: Divider(height: 1, color: AppColors.border)),
        ],
      ),
    );
  }
}
