// ============================================================================
// ÇİZGİ ÇİZME YARDIMCISI
// ----------------------------------------------------------------------------
// Uygulamadaki tüm "çizgi uzayarak şekil oluşturma" animasyonlarının temeli.
//
// Fikir: Bir Path (yol) düşün. Biz bu yolun sadece ilk %X'ini çiziyoruz.
// X değeri 0'dan 1'e animasyonla artınca çizgi kalemle çiziliyormuş gibi uzar.
// Flutter'da bunu Path.computeMetrics() ve extractPath() ile yapıyoruz.
// ============================================================================

import 'dart:ui';

/// [source] yolunun baştan itibaren [progress] (0.0 - 1.0) kadarını döndürür.
/// Yol birden fazla parçadan oluşuyorsa (ör. çarpı işaretinin iki çizgisi)
/// parçalar sırayla çizilir.
Path partialPath(Path source, double progress) {
  final result = Path();
  if (progress <= 0) return result;

  final metrics = source.computeMetrics().toList();
  final total = metrics.fold<double>(0, (sum, m) => sum + m.length);
  var remaining = total * progress.clamp(0.0, 1.0);

  for (final m in metrics) {
    if (remaining <= 0) break;
    final len = remaining < m.length ? remaining : m.length;
    result.addPath(m.extractPath(0, len), Offset.zero);
    remaining -= len;
  }
  return result;
}

/// Yolun [progress] noktasındaki konumu (çizginin "kalem ucu").
/// Uçta parlayan küçük bir nokta çizmek için kullanıyoruz.
Offset? pathTip(Path source, double progress) {
  final metrics = source.computeMetrics().toList();
  final total = metrics.fold<double>(0, (sum, m) => sum + m.length);
  var remaining = total * progress.clamp(0.0, 1.0);

  for (final m in metrics) {
    if (remaining <= m.length) {
      return m.getTangentForOffset(remaining)?.position;
    }
    remaining -= m.length;
  }
  return null;
}
