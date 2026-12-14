/// Hava durumu servisinin fırlatabileceği hata türleri.
/// Kullanıcıya gösterilecek metin her alt sınıfın [message] alanındadır.
sealed class WeatherException implements Exception {
  const WeatherException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Derlemede `OWM_API_KEY` verilmedi (veya örnek değer bırakıldı).
class NoApiKeyException extends WeatherException {
  const NoApiKeyException()
    : super(
        '⚠️ API key tanımlı değil. Örnek veri gösteriliyor. '
        '(dart_defines.json oluşturup --dart-define-from-file ile çalıştırın)',
      );
}

/// Sunucu 401 döndü: key geçersiz ya da henüz aktif değil.
class UnauthorizedException extends WeatherException {
  const UnauthorizedException()
    : super(
        '⚠️ API key geçersiz veya henüz aktif değil. Yeni key\'ler 1-2 saat içinde aktif olur.',
      );
}

class CityNotFoundException extends WeatherException {
  CityNotFoundException(String city)
    : super('❌ "$city" şehri bulunamadı. Şehir adını kontrol edin.');
}

class NetworkException extends WeatherException {
  const NetworkException()
    : super('📡 Sunucuya ulaşılamadı. İnternet bağlantınızı kontrol edin.');
}

class ServerException extends WeatherException {
  ServerException(int statusCode)
    : super('⚠️ Veri alınamadı (HTTP $statusCode).');
}
