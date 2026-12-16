// ============================================================================
// API AYARLARI
// ----------------------------------------------------------------------------
// Gemini ile ilgili tüm ayarlar bu dosyada durur.
// Canlı Gemini API kullanmak için uygulamayı çalıştırırken veya derlerken
// aşağıdaki parametreyi ekleyebilirsin:
//   flutter run --dart-define=GEMINI_API_KEY=SENIN_ANAHTARIN
//
// Anahtar verilmezse uygulama dahili akıllı planlama motoru (DemoPlanner)
// ile çevrimdışı ve sorunsuz çalışmaya devam eder.
// ============================================================================

class ApiConfig {
  /// Gemini API anahtarı (`--dart-define=GEMINI_API_KEY=...` ile verilir).
  /// Boş bırakıldığında uygulama dahili `DemoPlanner` motoruna geçer.
  static const String geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );

  /// Kullanılan birincil model. Google yeni model çıkarırsa sadece bu satırı değiştir.
  static const String geminiModel = 'gemini-4-hydrogen';

  /// Birincil model yoğunluk (503) veya zaman aşımı verirse otomatik denenecek yedekler.
  static const List<String> fallbackModels = [
    'gemini-3.8-flash',
    'gemini-3.5-flash-lite',
  ];

  /// Her model denemesi için beklenecek en uzun süre; yoğunlukta takılmayı önler.
  static const Duration requestTimeout = Duration(seconds: 25);

  /// Anahtar girilmiş mi? (Varsayılan metin duruyorsa girilmemiş sayılır.)
  static bool get hasApiKey =>
      geminiApiKey.isNotEmpty && geminiApiKey != 'BURAYA_API_ANAHTARINI_YAZ';
}
