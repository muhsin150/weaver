# Weaver — Düşünen To-Do Uygulaması

**Geliştirici:** Abdulmuhsin Güner (`2303022011`)

Weaver, klasik yapılacaklar listelerinden farklı olarak yalnızca görevleri sıralamakla kalmayan; doğal dilde yazılan hedefleri gerçekçi, saatli ve dengeli bir takvime dönüştüren yapay zekâ destekli bir planlama uygulamasıdır.

---

## Öne Çıkan Özellikler

- **Doğal Dille Plan Örme:** Yapmak istediklerini serbest metin olarak yaz, süre (*Bugün, 3 gün, 1 hafta, 1 ay, Özel*) ve tempo (*Sakin, Dengeli, Yoğun*) seç; Weaver senin için saat saat plan oluştursun.
- **Etkileşimli Sinir Haritası (`MindMapView`):** Tüm haftayı soldan sağa akan görsel bir düğüm ağı olarak gösterir. Yay fiziği tabanlı sürükleme, yakınlaştırma seviyesiyle açılan etiketler ve bekleyen / tamamlanan görev renk ayrımı sunar.
- **Günlük Özet Halkası & Odaklan Zamanlayıcısı:** İlerleme yüzdesini Apple Health tarzı halkada takip et, sıradaki göreve tek dokunuşla odaklan ve süreyi geriye say.
- **Yaşayan Takvim ve Hızlı Müdahale:** Mevcut güne tek dokunuşla görev ekle, kartları kaydırarak tamamla veya yarına ertele; yetişmeyen görevleri tek tuşla kalan günlere yeniden dağıt.
- **Aylık Takvim & Çoklu Plan Yönetimi:** Profil ekranından tüm kayıtlı planlarını isimlendir, aktifleştir veya aktiflikten çıkar; aylık takvim üzerinden geçmiş/aktif plan görevlerini incele.
- **Firebase Auth & Cloud Firestore:** E-posta ve Google ile giriş desteği, çoklu planların bulut senkronizasyonu ve `firestore.rules` güvenlik kuralları.
- **Çevrimdışı `DemoPlanner` Desteği:** Gemini API anahtarı verilmediğinde dahili kural tabanlı planlama motoru ile eksiksiz çalışır.

---

## Teknoloji Yığını

- **Arayüz & Çerçeve:** Flutter & Dart (Android + Web)
- **Yapay Zekâ:** Google Gemini API (`responseSchema` ile yapılandırılmış JSON üretimi) + dahili `DemoPlanner`
- **Özel Çizim & Fizik:** `CustomPainter` ile yay fiziği tabanlı sinir haritası ve çizgi animasyonları
- **Arka Uç & Depolama:** Firebase Authentication, Cloud Firestore, `shared_preferences`

---

## Kurulum ve Çalıştırma

### Gereksinimler
- Flutter SDK (`^3.13.5` Dart SDK uyumlu)

### 1. Bağımlılıkları Yükle
```bash
flutter pub get
```

### 2. Uygulamayı Çalıştır
- **Dahili `DemoPlanner` motoruyla (API anahtarı gerekmeden):**
  ```bash
  flutter run
  ```
- **Canlı Gemini API anahtarıyla:**
  ```bash
  flutter run --dart-define=GEMINI_API_KEY=ANAHTARINIZ
  ```

### 3. Testleri Çalıştır
```bash
flutter test
```
