import '../models/weather_models.dart';
import 'provinces.dart';

/// İl haritasında yakınlaştırmadan da her zaman adıyla gösterilen ilçeler
/// (plaka → ilçe adları). İl merkezine en yakın ilçe ayrıca hep gösterilir.
const majorDistricts = <int, Set<String>>{
  6: {'Çankaya', 'Keçiören', 'Polatlı', 'Beypazarı'},
  7: {'Muratpaşa', 'Alanya', 'Manavgat', 'Kaş', 'Kemer'},
  9: {'Efeler', 'Söke', 'Didim', 'Kuşadası', 'Nazilli'},
  16: {'Osmangazi', 'Nilüfer', 'İnegöl', 'Mudanya'},
  17: {'Gelibolu', 'Eceabat', 'Ayvacık', 'Bozcaada', 'Gökçeada'},
  20: {'Pamukkale', 'Merkezefendi', 'Çivril'},
  34: {'Fatih', 'Beşiktaş', 'Kadıköy', 'Üsküdar', 'Beyoğlu', 'Şile'},
  35: {'Konak', 'Bergama', 'Çeşme', 'Ödemiş', 'Selçuk'},
  48: {'Menteşe', 'Bodrum', 'Fethiye', 'Marmaris', 'Datça'},
  50: {'Ürgüp', 'Avanos', 'Derinkuyu'},
  61: {'Ortahisar', 'Akçaabat', 'Maçka', 'Çaykara'},
  63: {'Eyyübiye', 'Haliliye', 'Harran', 'Siverek'},
};

/// İlçenin simgesi olan yer: hero görselinde il fotoğrafının yerine geçer.
class DistrictLandmark {
  const DistrictLandmark(this.title, this.article, {this.lang = 'tr'});

  /// Ekranda gösterilen ad.
  final String title;

  /// Görselin alındığı Vikipedi maddesi.
  final String article;
  final String lang;
}

/// Plaka → ilçe adı → seçilmiş simge yer. Listede olmayan ilçeler için
/// ilçenin kendi Vikipedi maddesi denenir ([landmarkFor]).
const districtLandmarks = <int, Map<String, DistrictLandmark>>{
  2: {'Kâhta': DistrictLandmark('Nemrut Dağı', 'Nemrut Dağı')},
  4: {
    'Doğubayazıt': DistrictLandmark('İshak Paşa Sarayı', 'İshak Paşa Sarayı'),
  },
  6: {
    'Çankaya': DistrictLandmark('Anıtkabir', 'Anıtkabir'),
    'Altındağ': DistrictLandmark('Ankara Kalesi', 'Ankara Kalesi'),
    'Polatlı': DistrictLandmark('Gordion', 'Gordion'),
    'Beypazarı': DistrictLandmark('Beypazarı', 'Beypazarı'),
    'Kızılcahamam': DistrictLandmark(
      'Soğuksu Millî Parkı',
      'Soğuksu Millî Parkı',
    ),
  },
  7: {
    'Muratpaşa': DistrictLandmark('Kaleiçi', 'Kaleiçi, Antalya'),
    'Konyaaltı': DistrictLandmark('Konyaaltı Plajı', 'Konyaaltı Plajı'),
    'Alanya': DistrictLandmark('Alanya Kalesi', 'Alanya Kalesi'),
    'Manavgat': DistrictLandmark('Side Antik Kenti', 'Side'),
    'Kaş': DistrictLandmark('Kaputaş Plajı', 'Kaputaş Plajı'),
    'Kemer': DistrictLandmark('Phaselis', 'Phaselis'),
    'Serik': DistrictLandmark('Aspendos', 'Aspendos'),
    'Demre': DistrictLandmark('Myra', 'Myra'),
    'Kumluca': DistrictLandmark('Olimpos', 'Olimpos, Kumluca'),
    'Aksu': DistrictLandmark('Perge', 'Perge'),
    'Döşemealtı': DistrictLandmark('Termessos', 'Termessos'),
    'Finike': DistrictLandmark('Limyra', 'Limyra'),
  },
  8: {'Şavşat': DistrictLandmark('Karagöl', 'Karagöl-Sahara Millî Parkı')},
  9: {
    'Kuşadası': DistrictLandmark('Güvercinada Kalesi', 'Güvercinada Kalesi'),
    'Didim': DistrictLandmark('Altınkum Plajı', 'Altınkum, Didim'),
    'Efeler': DistrictLandmark('Tralleis Antik Kenti', 'Tralleis'),
    'Nazilli': DistrictLandmark('Mastaura Antik Kenti', 'Mastaura'),
    'Söke': DistrictLandmark('Priene Antik Kenti', 'Priene'),
    'Karacasu': DistrictLandmark('Afrodisias', 'Afrodisias'),
    'Karpuzlu': DistrictLandmark('Alinda Antik Kenti', 'Alinda'),
    'Germencik': DistrictLandmark('Magnesia Antik Kenti', 'Magnesia (Aydın)'),
    'Bozdoğan': DistrictLandmark(
      'Kemer Barajı',
      'Kemer Barajı ve Hidroelektrik Santrali',
    ),
    'Sultanhisar': DistrictLandmark(
      'Nysa Antik Kenti',
      'Nysa on the Maeander',
      lang: 'en',
    ),
    'Çine': DistrictLandmark('Çine', 'Çine'),
    'Köşk': DistrictLandmark('Köşk', 'Köşk, Aydın'),
  },
  10: {
    'Ayvalık': DistrictLandmark('Cunda Adası', 'Cunda Adası'),
    'Marmara': DistrictLandmark('Marmara Adası', 'Marmara Adası'),
  },
  15: {
    'Yeşilova': DistrictLandmark('Salda Gölü', 'Salda Gölü'),
    'Ağlasun': DistrictLandmark('Sagalassos', 'Sagalassos'),
  },
  16: {
    'Osmangazi': DistrictLandmark('Bursa Ulu Camii', 'Bursa Ulu Camii'),
    'Yıldırım': DistrictLandmark('Yeşil Camii', 'Yeşil Camii (Bursa)'),
    'İznik': DistrictLandmark('Ayasofya Camii', 'İznik Ayasofya Camii'),
    'Mudanya': DistrictLandmark('Tirilye', 'Tirilye'),
  },
  17: {
    'Ayvacık': DistrictLandmark('Assos', 'Assos'),
    'Bozcaada': DistrictLandmark('Bozcaada', 'Bozcaada'),
    'Gökçeada': DistrictLandmark('Gökçeada', 'Gökçeada'),
    'Eceabat': DistrictLandmark(
      'Çanakkale Şehitler Abidesi',
      'Çanakkale Şehitler Abidesi',
    ),
    'Gelibolu': DistrictLandmark('Gelibolu', 'Gelibolu'),
  },
  20: {'Pamukkale': DistrictLandmark('Pamukkale Travertenleri', 'Pamukkale')},
  21: {'Sur': DistrictLandmark('Diyarbakır Surları', 'Diyarbakır Surları')},
  26: {
    'Odunpazarı': DistrictLandmark('Odunpazarı Evleri', 'Odunpazarı'),
    'Seyitgazi': DistrictLandmark(
      'Seyit Battal Gazi Külliyesi',
      'Seyit Battal Gazi Külliyesi',
    ),
  },
  27: {
    'Şahinbey': DistrictLandmark('Gaziantep Kalesi', 'Gaziantep Kalesi'),
    'Nizip': DistrictLandmark('Zeugma', 'Zeugma'),
  },
  31: {
    'Antakya': DistrictLandmark('St. Pierre Kilisesi', 'Sen Piyer Kilisesi'),
  },
  32: {'Eğirdir': DistrictLandmark('Eğirdir Gölü', 'Eğirdir Gölü')},
  33: {'Erdemli': DistrictLandmark('Kız Kalesi', 'Kızkalesi')},
  34: {
    'Fatih': DistrictLandmark('Ayasofya', 'Ayasofya'),
    'Beşiktaş': DistrictLandmark('Dolmabahçe Sarayı', 'Dolmabahçe Sarayı'),
    'Beyoğlu': DistrictLandmark('Galata Kulesi', 'Galata Kulesi'),
    'Üsküdar': DistrictLandmark('Kız Kulesi', 'Kız Kulesi'),
    'Sarıyer': DistrictLandmark('Rumeli Hisarı', 'Rumeli Hisarı'),
    'Adalar': DistrictLandmark('Büyükada', 'Büyükada'),
    'Kadıköy': DistrictLandmark('Haydarpaşa Garı', 'Haydarpaşa Garı'),
    'Eyüpsultan': DistrictLandmark('Eyüp Sultan Camii', 'Eyüp Sultan Camii'),
    'Şile': DistrictLandmark('Şile Feneri', 'Şile Feneri'),
  },
  35: {
    'Konak': DistrictLandmark('Saat Kulesi', 'İzmir Saat Kulesi'),
    'Selçuk': DistrictLandmark('Efes Antik Kenti', 'Efes'),
    'Bergama': DistrictLandmark('Pergamon', 'Pergamon'),
    'Çeşme': DistrictLandmark('Çeşme Kalesi', 'Çeşme Kalesi'),
    'Foça': DistrictLandmark('Foça', 'Foça'),
    'Urla': DistrictLandmark('Urla İskelesi', 'Urla'),
    'Ödemiş': DistrictLandmark('Birgi', 'Birgi, Ödemiş'),
    'Seferihisar': DistrictLandmark('Sığacık', 'Sığacık'),
  },
  38: {
    'Yahyalı': DistrictLandmark('Kapuzbaşı Şelaleleri', 'Kapuzbaşı Şelaleleri'),
  },
  42: {
    'Karatay': DistrictLandmark('Mevlânâ Müzesi', 'Mevlânâ Müzesi'),
    'Çumra': DistrictLandmark('Çatalhöyük', 'Çatalhöyük'),
  },
  43: {'Çavdarhisar': DistrictLandmark('Aizanoi', 'Aizanoi')},
  44: {'Battalgazi': DistrictLandmark('Arslantepe', 'Arslantepe')},
  45: {'Salihli': DistrictLandmark('Sardes', 'Sardes')},
  47: {
    'Artuklu': DistrictLandmark('Mardin Ulu Camii', 'Mardin Ulu Camii'),
    'Midyat': DistrictLandmark('Midyat', 'Midyat'),
  },
  48: {
    'Bodrum': DistrictLandmark('Bodrum Kalesi', 'Bodrum Kalesi'),
    'Fethiye': DistrictLandmark('Ölüdeniz', 'Ölüdeniz, Fethiye'),
    'Marmaris': DistrictLandmark('Marmaris Kalesi', 'Marmaris Kalesi'),
    'Datça': DistrictLandmark('Knidos', 'Knidos'),
    'Ortaca': DistrictLandmark('Dalyan', 'Dalyan, Ortaca'),
    'Köyceğiz': DistrictLandmark('Köyceğiz Gölü', 'Köyceğiz Gölü'),
    'Seydikemer': DistrictLandmark(
      'Saklıkent Kanyonu',
      'Saklıkent Millî Parkı',
    ),
    'Milas': DistrictLandmark('Euromos', 'Euromos'),
  },
  50: {
    'Ürgüp': DistrictLandmark('Ürgüp', 'Ürgüp'),
    'Avanos': DistrictLandmark('Avanos', 'Avanos'),
    'Derinkuyu': DistrictLandmark(
      'Derinkuyu Yeraltı Şehri',
      'Derinkuyu Yeraltı Şehri',
    ),
  },
  53: {'Çamlıhemşin': DistrictLandmark('Ayder Yaylası', 'Ayder')},
  54: {'Sapanca': DistrictLandmark('Sapanca Gölü', 'Sapanca Gölü')},
  61: {
    'Maçka': DistrictLandmark(
      'Sümela Manastırı',
      'Sumela Monastery',
      lang: 'en',
    ),
    'Ortahisar': DistrictLandmark('Ayasofya', 'Ayasofya (Trabzon)'),
    'Çaykara': DistrictLandmark('Uzungöl', 'Uzungöl'),
  },
  63: {
    'Eyyübiye': DistrictLandmark('Balıklıgöl', 'Balıklıgöl'),
    'Haliliye': DistrictLandmark('Göbeklitepe', 'Göbeklitepe'),
    'Harran': DistrictLandmark('Harran', 'Harran'),
  },
  65: {
    'Tuşba': DistrictLandmark('Van Kalesi', 'Van Kalesi'),
    'Gevaş': DistrictLandmark('Akdamar Kilisesi', 'Akdamar Kilisesi'),
  },
  78: {'Safranbolu': DistrictLandmark('Safranbolu', 'Safranbolu')},
};

/// [place] bir ilçeyse görseli alınacak yer: seçilmiş simge, yoksa ilçenin
/// kendi maddesi ("Maçka, Trabzon"). İl ya da il merkezi seçiliyse null:
/// gömülü il fotoğrafı kalır.
DistrictLandmark? landmarkFor(GeoPlace place) {
  final province = provinceFor(place);
  if (province == null) return null;
  final name = normalizeTr(place.name);
  if (name.isEmpty || name == normalizeTr(province.name)) return null;
  for (final e in (districtLandmarks[province.plate] ?? const {}).entries) {
    if (normalizeTr(e.key) == name) return e.value;
  }
  return DistrictLandmark(place.name, '${place.name}, ${province.name}');
}
