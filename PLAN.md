# Skycast — Geliştirme Planı

> Hazırlanma: 13 Aralık 2026 · Kapsam: `lib/` altındaki 4 ekran, servis ve modeller
> Mevcut durum: `flutter analyze` → 35 uyarı (33'ü `withOpacity` deprecation, 2'si private tip), `flutter test` → geçiyor.

---

## 1. Tespitler

### 1.1 Sayfalar birbirinin kopyası

Dört sekmenin üçü (Bugün, Tahmin, Detaylar) aynı bilgiyi aynı düzende tekrar gösteriyor: büyük sıcaklık + durum + en yüksek/en düşük, ardından metrik kartları.

| Tekrarlanan parça | Nerede |
|---|---|
| `DetailCard` sınıfı (3 ayrı kopya) | `weatherscreen.dart:713`, `forecast.dart:377`, `details.dart:277` |
| Sıcaklık "hero" kartı (3 farklı versiyon) | `WeatherHero`, `_TodayHeroCard`, `_TemperatureHeader` |
| Şehir adı + spinner AppBar | `weatherscreen.dart:21`, `forecast.dart:20`, `details.dart:22` |
| `_todayLabel()` | 3 dosya |
| `_uvLabel()` | 2 dosya |
| Durum → ikon / renk / emoji / arka plan eşlemesi (string `contains` ile) | 5 yerde, birbirinden farklı kurallarla |
| Harita kartı (Yandex statik harita) | `_MapCard` ve `_MapDetailCard` |
| Rüzgar / nem / UV / görüş kartları | Hem Bugün hem Detaylar sekmesinde |
| Günlük tahmin satırı | Tahmin (`ForecastItem`) ve Detaylar (`_DayForecastRow`) |

Konumlar sekmesinde de dolgu var: "Hava Durumu İçgörüleri" kartı veri içermiyor, "Yeni şehir ekleyin" paneli üstteki arama kutusunun ikinci kopyası.

### 1.2 Veri hataları

| # | Sorun | Yer | Etki |
|---|---|---|---|
| V1 | Rüzgar birimi `km/s` (kilometre/**saniye**) | `weather_service.dart:157` | Yanlış birim; doğrusu `km/sa` |
| V2 | UV indeksi sabit `3` | `weather_service.dart:158` | Her şehirde aynı UV; Detaylar'da "Bugün normal seviyede" metni de sabit |
| V3 | Çiğ noktası `feelsLike - 12` | `weatherscreen.dart:130`, `details.dart:113` | Uydurma değer; sıcaklık + nemden Magnus formülüyle hesaplanmalı |
| V4 | Sabit alt metinler: "Net görüş", "Mükemmel görünürlük", "İstikrarlı koşullar", "Nem nedeniyle daha sıcak" | `details.dart:115-118`, `weatherscreen.dart:132` | Veri ne olursa olsun aynı yorum |
| V5 | Detaylar'daki "Yakın Tahmin" ilk satırı `Yarın` yazıyor ama `daily[0]` bugün | `details.dart:495` | Yanlış gün etiketi |
| V6 | Günlük durum, günün **ilk** 3 saatlik kaydından alınıyor (yorum "öğle saati" diyor) | `weather_service.dart:95-101` | Gündüz güneşli bir gün gece kaydına göre etiketlenebilir |
| V7 | "7-Günlük Tahmin" başlığı, API ise 5 gün (+ kısmi 6. gün) veriyor | `forecast.dart:67` | Yanıltıcı başlık |
| V8 | Bugünün en yüksek/en düşüğü sadece kalan saatlerden hesaplanıyor | `weather_service.dart:162` | Akşam bakınca "En Y." anlık sıcaklıktan düşük çıkabiliyor |
| V9 | Saatler cihaz saat dilimiyle hesaplanıyor; API'nin `timezone` alanı kullanılmıyor | `weather_service.dart:64, 86` | Yurt dışı şehirlerde saat ve gün adları yanlış |
| V10 | "Saatlik tahmin" aslında 3 saatlik; "Şimdi" etiketi ilk tahmin dilimi (3 saate kadar ileri) | `weather_service.dart:73` | Etiket yanlış |
| V11 | Saatlik `condition` ham API açıklaması, günlük ise normalize edilmiş Türkçe | `weather_service.dart:75` vs `:118` | İkon eşlemeleri tutarsız |
| V12 | Konum eklerken **her** hata (404 dahil) şehri `20°, Bilinmiyor` ile ekliyor | `main.dart:107-123` | Olmayan şehirler sahte veriyle listeye giriyor |
| V13 | Kayıtlı konumların sıcaklığı hiç yenilenmiyor, uygulama kapanınca liste kayboluyor | `main.dart`, `SavedLocation` | Bayat veri, kalıcılık yok |
| V14 | Gece/gündüz bilgisi (`icon` sonundaki `d`/`n`) atılıyor | `_conditionFromIcon` | Gece güneş ikonu dönüyor |
| V15 | Hata türü, exception mesajında string arayarak tespit ediliyor; `http.get` timeout'suz | `main.dart:66-77`, servis | Kırılgan; ağ takılırsa sonsuz yükleme |
| V16 | Mock veri tarihleri sabit (`24 Eki`) | `weather_models.dart` | API key yokken eski tarih görünüyor |
| V17 | Model alanları string (`windSpeed`, `pressure`, `visibility`) | `WeatherData` | Hesap/biçim yapılamıyor, birim hataları buradan çıkıyor |
| V18 | Konum silme, parent'ın listesini child içinde `removeAt` ile değiştiriyor; `Dismissible` anahtarı index içeriyor | `locatins.dart:105, 265` | State sahipliği karışık, silmede yanlış öğe riski |

### 1.3 Görsellik ve animasyon

| # | Sorun |
|---|---|
| G1 | Sekme geçişinde geçiş animasyonu yok; her geçişte sayfa sıfırdan kuruluyor, giriş animasyonları her seferinde baştan oynuyor, scroll konumu kayboluyor (`pages[_currentIndex]`). |
| G2 | Şehir değişince içerik anında değişiyor; yükleme sırasında eski şehrin verisi yeni şehrin başlığıyla görünüyor. İskelet (skeleton) yükleme yok. |
| G3 | Arka plan görselleri hava durumuna göre seçilen rastgele Unsplash fotoğrafları; şehirle ilgisi yok, önbellek yok, her açılışta yeniden iniyor. |
| G4 | Güneş ikonu 4 saniyede bir tam tur dönüyor: dikkat dağıtıcı. Sistemdeki "animasyonları azalt" ayarı (`MediaQuery.disableAnimations`) dikkate alınmıyor. |
| G5 | Gece temasının olmaması: gece de mavi gökyüzü + dönen güneş. |
| G6 | "Yağış Haritasını Keşfet" butonu OpenStreetMap'i açıyor; orada yağış katmanı yok. Yandex statik haritası anahtarsız ve bölgeye göre yüklenmiyor. |
| G7 | Renk, yarıçap, gölge değerleri dosyalara dağılmış (20/22/24/28/36 radius, 4 farklı gölge). Tema yok; `fontFamily: 'Inter'` tanımlı ama font paketlenmemiş. |
| G8 | Grafik: x ekseninde sadece 3 etiket elle yazılmış, dokunma tooltip'i varsayılan, yağış ihtimali grafikte yok. |
| G9 | `withOpacity` deprecated (33 yer). |

---

## 2. Hedef ekran yapısı

Her sekmenin **tek bir işi** olsun:

| Sekme | Tek işi | İçerik |
|---|---|---|
| **Bugün** | "Şu an dışarısı nasıl?" | İl görseli üzerine hero (sıcaklık, durum, hissedilen), 24 saatlik sıcaklık + yağış grafiği, 4 öne çıkan metrik |
| **Tahmin** | "Önümüzdeki günler nasıl?" | 5 günlük liste; her satırda sıcaklık aralığını gösteren çubuk (min–max bandı); satıra dokununca o günün 3 saatlik dökümü açılır |
| **Konumlar** | "Diğer şehirler nasıl?" | Arama (öneri listesiyle), kayıtlı şehirler kart olarak, her kartın arka planında ilin görseli + güncel sıcaklık |
| **Detaylar** | "Rakamların ayrıntısı" | Hero yok. Gauge'lar: UV, nem + çiğ noktası, basınç, rüzgar pusulası, görüş, gün doğumu/batımı yayı |

Bugün ve Detaylar arasındaki metrik tekrarını kaldırıyoruz: Bugün sadece özet, Detaylar görselleştirilmiş ayrıntı.

---

## 3. Yeni özellik: İl görüntüsü

**İstek:** Bir ilin hava durumuna bakılınca o il görünsün.

### 3.1 Karar: iki katman

1. **İl fotoğrafı:** Bugün sekmesindeki hero'nun ve Konumlar kartlarının arka planı.
2. **Türkiye haritasında il silüeti:** Hero'nun köşesinde veya Detaylar'da, seçili il vurgulanmış küçük Türkiye haritası.

> ✅ **Karar (13 Ara 2026):** İkisi birden: il fotoğrafı **ve** Türkiye haritasında il silüeti.

### 3.2 Veri kaynağı

| Seçenek | Artı | Eksi |
|---|---|---|
| **A. 81 il fotoğrafı `assets/provinces/` içinde** (Wikimedia Commons, CC lisanslı, ~600px WebP) | Offline çalışır, hızlı, tutarlı kalite, lisans kontrol altında | APK'ya ~4–6 MB ekler; 81 görsel toplanmalı |
| **B. Wikipedia REST API** `tr.wikipedia.org/api/rest_v1/page/summary/{İl}` → `originalimage` | Anahtar gerekmez, dünyadaki her şehir için çalışır | Ağ gerekir; bazen harita/arma döner, kalite değişken |
| C. Unsplash API | Güzel fotoğraflar | API key + rate limit, ilgisiz sonuç riski |

**Öneri:** Türkiye illeri için **A**, yurt dışı/ilçe aramalarında yedek olarak **B**, ikisi de yoksa mevcut duruma göre gradyan. Görseller `cached_network_image` ile önbelleğe alınır.

İl silüeti için: 81 ilin sadeleştirilmiş SVG path'leri tek bir `assets/turkey_provinces.svg` dosyasında (açık kaynak, ~150 KB), `flutter_svg` ile çizilip seçili il renklendirilir.

### 3.3 Şehri ile eşleme

OpenWeatherMap `name` alanı bazen ilçe ("Kadıköy"), bazen ASCII ("Istanbul") dönüyor. Bu yüzden:

1. Aramayı **Geocoding API** (`/geo/1.0/direct?q=...&limit=5`) üzerinden yap. Dönen `state` alanı ilçe aramalarında ili veriyor, `country` alanı TR mi diye bakılıyor.
2. `lib/data/provinces.dart`: 81 il için `plaka`, `ad`, `asciiAd`, `lat`, `lon`, `assetPath`.
3. Türkçe karakter normalizasyonu (`İ→i`, `ı→i`, `ş→s`…) ile `state`/`name` ↔ il eşleşmesi.
4. Hava durumu çağrıları şehir adı yerine `lat/lon` ile yapılır (isim belirsizliği biter).

### 3.4 Görünüm

- Hero arka planı: il fotoğrafı + hava durumuna göre renk katmanı (yağmurda koyu mavi, karda soğuk beyaz, gecede lacivert, açık havada sıcak ton). Böylece fotoğraf ilin kendisi, atmosfer hava durumunun.
- Şehir değişince fotoğraf çapraz geçişle (`AnimatedSwitcher`, 400 ms) değişir; hafif yakınlaşma (Ken Burns, 1.0 → 1.06, 20 sn) sadece animasyon azaltma kapalıyken.
- Fotoğraf yüklenirken bulanık küçük önizleme veya gradyan.
- Altta küçük atıf satırı (Wikimedia lisansı gereği).

---

## 4. Uygulama fazları

Her faz kendi başına çalışan, test edilen bir adım.

### Faz 0 — Temizlik (küçük, risksiz)
- [x] `withOpacity` → `withValues(alpha:)` (G9)
- [x] Rüzgar birimi `km/sa` (V1)
- [x] Detaylar "Yarın" hatası (V5)
- [x] "7-Günlük" → "5 Günlük" (V7)
- [x] Konum eklemede sahte veri eklemeyi kaldır; 404'te hata göster (V12)
- [x] `locatins.dart` → `locations.dart` dosya adı, `deneme1` → `skycast` Dart paket adı (Android `applicationId` ve iOS bundle id hâlâ `com.example.deneme1`)
- [x] `http.get` çağrılarına timeout

### Faz 1 — Ortak bileşenler ve tema
- [x] `lib/theme/app_theme.dart`: renkler, radius (16/24), gölgeler, tipografi ölçeği; paketlenmemiş Inter `fontFamily` kaldırıldı
- [x] `lib/widgets/`: tek `MetricCard` (+ `MetricGrid`), tek `CityAppBar`, tek `DayForecastTile`; 3 `DetailCard` kopyası, `ForecastItem`, `_DayForecastRow` silindi
- [x] `lib/core/weather_condition.dart`: `enum WeatherCondition { clear, partlyCloudy, cloudy, rain, storm, snow, fog }` + `isNight`; ikon, renk, gradyan, Türkçe etiket hep buradan. String `contains` eşlemelerinin hepsi silinir (V11, V14)
- [x] `lib/core/formatters.dart`: tarih etiketleri, UV etiketi, rüzgar yönü (`Fmt`)

### Faz 2 — Veri katmanı
- [x] Model alanlarını sayısal yap: `windKmh`, `windDeg`, `pressureHpa`, `visibilityKm`, `sunrise`, `sunset`, `timezoneOffset`, `conditionCode` (V17) — `conditionCode` yerine `WeatherCondition` enum'u
- [x] Geocoding + `lat/lon` ile sorgu (Bölüm 3.3)
- [x] UV için Open-Meteo (`api.open-meteo.com/v1/forecast?...&daily=uv_index_max`, anahtarsız) veya OWM One Call 3.0 (V2) — Open-Meteo seçildi; düşerse UV "—"
- [x] Çiğ noktası Magnus formülü (V3); dinamik alt metinler: nem/görüş/basınç değerine göre kurallar (V4)
- [x] Günlük durum: öğlene en yakın kayıt; günlük min/max'a bugünün anlık değerini dahil et (V6, V8)
- [x] Saatleri şehrin `timezone` offset'iyle hesapla (V9); "Şimdi" = anlık veri, ardından 3 saatlik dilimler (V10)
- [x] Hata tipleri: `WeatherException` alt sınıfları (`NoApiKey`, `CityNotFound`, `Network`, `Unauthorized`, `Server`) (V15) — `lib/core/weather_exception.dart`; `.vscode/launch.json` key'i otomatik geçirir
- [x] Mock veriyi bugünün tarihine göre üret (V16)
- [x] Kayıtlı konumları `shared_preferences` ile sakla, açılışta toplu yenile (V13)
- [x] State'i `main.dart`'tan `WeatherController` (`ChangeNotifier`) içine taşı; konum silme parent üzerinden (V18)
- [x] Servis için birim testleri: JSON fixture → model (günlük gruplama, timezone, birimler)

### Faz 3 — İl görüntüsü
- [x] `provinces.dart` (81 il) + normalizasyon + eşleme testleri — eski adlar (Afyon, Antep, Urfa…), "ili/Province" eki, ilçe aramasında geocoding `state`, Türkiye içinde en yakın il merkezi; yurt dışı → il yok
- [x] 81 il görseli (asset) + `ATTRIBUTION.md` — Wikimedia Commons, her birinin lisansı kontrol edildi (CC BY / BY-SA / CC0 / PD); 720 px WebP, toplam ~5 MB; kısa atıf `lib/data/province_photo_credits.dart`, fotoğrafın köşesinde gösteriliyor
- [x] Wikipedia yedeği + `cached_network_image` — il dışı konumlarda tr→en Wikipedia özet görseli (harita/bayrak atlanır); ağ yoksa hava durumu gradyanı kalır
- [x] Hero ve Konumlar kartlarında il fotoğrafı + hava durumu katmanı (`PlaceBackdrop`; azaltılmış hareket açıkken yavaş zoom kapalı)
- [x] ~~Türkiye haritasında il silüeti~~ → yerine il haritası: Bugün ekranında ilçe sınırları ve her ilçenin üstünde hareketli hava simgesi (15 Ara 2026, kullanıcı isteği)
  - *Not:* `flutter_svg` yerine Natural Earth (kamu malı) il sınırlarından üretilmiş sade JSON (`assets/turkey_provinces.json`, 26 KB) + `CustomPainter` kullanıldı: ek bağımlılık yok, vurgu rengi doğrudan boyanıyor.

### Faz 4 — Ekranları yeniden tasarla (Bölüm 2)
- [x] Bugün: il hero + birleşik sıcaklık/yağış grafiği (çubuk = yağış %, çizgi = sıcaklık) + 4 metrik — saatlik kart şeridi grafiğin altındaki saat + ikon etiketlerine taşındı (`HourlyChart`)
- [x] Tahmin: sıcaklık aralığı çubuklu 5 günlük liste, açılır gün detayı — `DailyForecast.hours` (o günün 3 saatlik dilimleri; bugün geçmiş saatler atlanır); hero ve alt metrik kartları kaldırıldı
- [x] Konumlar: arama önerileri (geocoding, 350 ms bekleme), il görselli kartlar, sürükle-sırala (kalıcı); dolgu kartları kaldırıldı
- [x] Detaylar: UV/nem/basınç/görüş yay göstergeleri, rüzgar pusulası, gün doğumu/batımı yayı (`lib/widgets/gauges.dart`); hero, harita ve "Yakın Tahmin" kaldırıldı
- [x] Harita: buton kaldırıldı (G6). OWM yağış katmanı anahtar + harita paketi gerektiriyordu; `url_launcher` bağımlılığı da gitti

### Faz 5 — Animasyon ve cila
- [x] Sekmeler `IndexedStack` + belirme geçişi (G1); scroll konumu korunur, gizli sekmelerin animasyonları `TickerMode` ile durur
- [x] İlk veri gelene kadar iskelet (shimmer) — açılışta artık örnek veri görünmez; iskeletten içeriğe çapraz geçiş (G2). Şehir değişiminde fotoğraf çapraz geçer, sıcaklık sayar, grafik yeniden çizilir
- [x] Sıcaklık sayısı eski değerden yeniye sayarak geçer (`TweenAnimationBuilder`)
- [x] Hava durumu ikonları: güneş dönmek yerine nabız atar; yağmur damlası, kar, gece ay + yıldız zaten `AnimatedWeatherIcon`'da. Hero da artık bu ikonu kullanıyor (G4, G5)
- [x] `MediaQuery.disableAnimations` açıkken tekrar eden animasyonlar durur (G4) — hero'nun eski sonsuz `rotate`'i bunu yok sayıyordu, kaldırıldı
- [x] Grafik: çizgi soldan sağa çizilir (G8)
- [x] Pull-to-refresh (dört sekme)
- [x] Gece/gündüz hero gradyanları (`gradient(isNight:)`, Faz 3'ten). Karanlık tema yapılmadı (isteğe bağlıydı)
- Not: hero sabit 340 px yerine en az 340 px; küçük ekranda taşmak yerine uzar

### Faz 6 — Karanlık tema
- [x] Açık/karanlık `AppPalette` (iOS sistem renkleri); `AppColors`/`AppText` geçerli paleti okur
- [x] Sistem ayarını izler (`ThemeMode.system`); değişimde sayfa ağacı yeniden kurulur — veri ve seçili sekme korunur, scroll başa döner
- [x] Harita dolgusu/sınırları, yüzen sekme çubuğu ve rozetler palete bağlandı
- Uygulama içi tema seçici yok (yalnız sistem)

---

## 5. Eklenecek paketler

| Paket | Neden |
|---|---|
| `cached_network_image` | İl fotoğrafları ve yedek görseller için önbellek |
| `shared_preferences` | Kayıtlı konumlar |
| ~~`flutter_svg`~~ | Gerek kalmadı: harita `CustomPainter` ile çiziliyor (Faz 3) |
| `shimmer` | İskelet yükleme (isteğe bağlı; `flutter_animate` ile de yapılabilir) |

---

## 6. Doğrulama

- Her fazdan sonra `flutter analyze` 0 uyarı, `flutter test` yeşil.
- Faz 2: servis için fixture tabanlı birim testleri; çiğ noktası, birim dönüşümü, günlük gruplama, timezone.
- Faz 3: 81 ilin her biri için eşleme testi (ASCII ve Türkçe yazım, ilçe → il).
- Görsel kontrol: İstanbul (gündüz), Erzurum (kar), Rize (yağmur), gece saatinde bir şehir, yurt dışı bir şehir (Tokyo — timezone), API key'siz açılış.
