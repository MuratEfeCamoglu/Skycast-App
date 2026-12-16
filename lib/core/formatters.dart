/// Ekranlarda ve serviste ortak kullanılan Türkçe biçimlendiriciler.
abstract final class Fmt {
  static const _months = [
    'Oca',
    'Şub',
    'Mar',
    'Nis',
    'May',
    'Haz',
    'Tem',
    'Ağu',
    'Eyl',
    'Eki',
    'Kas',
    'Ara',
  ];
  static const _days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  static String month(int month) => _months[month - 1];

  static String weekday(int weekday) => _days[(weekday - 1) % 7];

  /// `14 Ara`
  static String dayMonth(DateTime d) => '${d.day} ${month(d.month)}';

  /// `BUGÜN • 14 ARA`
  static String todayLabel([DateTime? now]) {
    final d = now ?? DateTime.now();
    // Dart'ın toUpperCase'i Türkçe değil: önce i → İ.
    return 'BUGÜN • ${dayMonth(d).replaceAll('i', 'İ').toUpperCase()}';
  }

  static String uvLabel(int uv) {
    if (uv <= 2) return 'Düşük';
    if (uv <= 5) return 'Orta';
    if (uv <= 7) return 'Yüksek';
    if (uv <= 10) return 'Çok Yüksek';
    return 'Aşırı';
  }

  /// Rüzgarın geldiği yön (derece → Türkçe pusula yönü).
  static String windDirection(int deg) {
    const names = [
      'Kuzey',
      'Kuzeydoğu',
      'Doğu',
      'Güneydoğu',
      'Güney',
      'Güneybatı',
      'Batı',
      'Kuzeybatı',
    ];
    return names[((deg % 360 + 22.5) ~/ 45) % 8];
  }

  /// `2026-12-14`
  static String isoDate(DateTime d) => d.toIso8601String().substring(0, 10);

  /// `07:05`
  static String hourMinute(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// `9 sa 46 dk`, `25 dk`
  static String duration(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    return h == 0 ? '$m dk' : '$h sa $m dk';
  }

  static String windSpeed(double kmh) => '${kmh.round()} km/sa';

  static String visibility(double? km) {
    if (km == null) return '—';
    return km >= 10 ? '${km.round()} km' : '${km.toStringAsFixed(1)} km';
  }

  // --- Değere göre alt metinler (sabit yorum yerine) ---

  static String dewPointNote(double dew) {
    final feel = dew < 10
        ? 'kuru hava'
        : dew < 16
        ? 'rahat'
        : dew < 20
        ? 'biraz nemli'
        : dew < 24
        ? 'bunaltıcı'
        : 'çok bunaltıcı';
    return 'Çiğ noktası ${dew.round()}° · $feel';
  }

  static String windNote(double kmh, String direction) {
    final strength = kmh < 12
        ? 'hafif'
        : kmh < 29
        ? 'orta'
        : kmh < 50
        ? 'kuvvetli'
        : 'fırtına şiddetinde';
    return '$direction yönünden, $strength';
  }

  static String uvNote(int? uv) {
    if (uv == null) return 'UV verisi alınamadı';
    if (uv <= 2) return 'Koruma gerekmez';
    if (uv <= 5) return 'Öğle saatlerinde gölgede kalın';
    if (uv <= 7) return 'Güneş kremi ve şapka kullanın';
    return 'Öğle güneşinden kaçının';
  }

  static String pressureNote(int hPa) {
    if (hPa < 1000) return 'Alçak basınç, yağış olası';
    if (hPa > 1020) return 'Yüksek basınç, açık hava';
    return 'Normal seviyede';
  }

  static String visibilityNote(double? km) {
    if (km == null) return 'Veri yok';
    if (km >= 10) return 'Açık görüş';
    if (km >= 5) return 'İyi görüş';
    if (km >= 1) return 'Puslu';
    return 'Sisli, görüş zayıf';
  }

  static String feelsLikeNote(int temp, int feelsLike) {
    final diff = feelsLike - temp;
    if (diff >= 2) return 'Nem nedeniyle daha sıcak';
    if (diff <= -2) return 'Rüzgar nedeniyle daha soğuk';
    return 'Gerçek sıcaklığa yakın';
  }
}
