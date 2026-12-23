"""assets/district_photos.json dosyasını üretir: her ilçe için birkaç fotoğraf.

Kaynaklar (hepsi Wikimedia; yalnızca serbest lisanslı görseller):
  * seçilmiş simge yer maddesinin ana görseli (lib/data/district_highlights.dart)
  * ilçe maddesinin Wikidata görseli (P18) ve maddede kullanılan görseller
  * ilçenin Commons kategorisi ve meydan / manzara / simge alt kategorileri

Görseller meydan, genel manzara ve en bilinen yer öne gelecek şekilde
puanlanır; harita, portre, okul, tabela vb. elenir.

Kullanım:  python tool/build_district_photos.py [--only "Söke,Tonya"] [--out dosya]
"""

import argparse
import hashlib
import html
import json
import re
import socket
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_PHOTOS = 6
UA = "SkycastPhotoIndex/1.0 (offline asset builder)"

TR = str.maketrans("çğıöşüâîûÇĞİÖŞÜÂÎÛI", "cgiosuaiucgiosuaiui")


def norm(s):
    # "panoramio" yükleme sitesinin adıdır, "panorama" sanılmasın; BitişikYazım ayrılır.
    s = re.sub(r"panoramio", " ", s, flags=re.I)
    s = re.sub(r"(?<=[a-zçğıöşü])(?=[A-ZÇĞİÖŞÜ])", " ", s)
    return re.sub(r"[^a-z0-9]+", " ", s.translate(TR).lower()).strip()


def words(*items):
    return re.compile(r"\b(?:" + "|".join(items) + r")")


SQUARE = words("meydan", "square", "saat kulesi", "clock tower", "carsi", "cumhuriyet cad")
VIEW = words("manzara", "panoram", "gorunum", "gorunus", "genel gor", "skyline", "view",
             "aerial", "havadan", "overview", "cityscape", "sehir merkez", "city cent", "town cent")
SIGHT = words("kale", "castle", "fortress", "plaj", "beach", "sahil", "liman", "harbo", "marina",
              "gol", "lake", "selale", "waterfall", "kanyon", "canyon", "antik", "ancient",
              "ruins", "theat", "tiyatro", "temple", "ulu cami", "kopru", "bridge", "yayla",
              "ada", "island", "kule", "tower", "manastir", "monaster", "saray", "palace",
              "konak", "evleri", "milli park", "national park", "kervansaray", "bedesten")
BAD = words(
    # çizim, belge, harita
    "map", "harita", "locat", "locator", "konum", "district", "ilceler", "flag", "bayra", "logo", "arma",
    "amblem", "seal", "coat of", "chart", "graph", "nufus", "diagram", "plan of", "stamp", "pul", "poster",
    "afis", "satellite", "uydu", "landsat", "sentinel", "nasa", "iss0", "postcard", "kartpostal",
    # kişi, nesne, canlı
    "portrait", "portre", "baskan", "mayor", "minist", "bakan", "milletvek", "footbal", "futbol", "takim",
    "team", "wedding", "dugun", "soldier", "asker", "coin", "sikke", "vase", "amphora", "inscription",
    "yazit", "relief", "sculpt", "heykel", "statue", "bust", "head of", "mosaic", "mozaik", "sarcoph",
    "museum", "muze", "tomb", "mezar", "cemetery", "grave", "flower", "cicek", "plant", "bitki", "insect",
    "bird", "kus ", "butterfly", "kelebek", "spider", "lizard", "kertenkele", "snake", "beetle", "orchid",
    "mushroom", "mantar", "fungi", "cat", "kedi", "dog", "kopek", "tortoise", "frog", "goat", "sheep", "tavuk",
    "yemek", "food", "kebap", "kebab", "peynir", "corba", "dish", "tatli", "ekmek",
    # sıradan yapı, araç, olay
    "school", "okul", "lise", "fakulte", "faculty", "universit", "hospital", "hastane", "kaymakam",
    "belediye bin", "adliye", "bus", "otobus", "truck", "tren", "train", "locomot", "lokomotif", "istasyon",
    "station", "metro", "tram", "airport", "havaliman", "airbus", "boeing", "aircraft", "ship", "gemi",
    "ferry", "vapur", "car", "otomobil", "sign", "tabela", "levha", "plaque", "stadium", "stad", "deprem",
    "earthquake", "enkaz", "fire", "yangin", "flood", "sel ", "miting", "protest", "secim", "avm", "mall",
    "interior", "inside", "detail", "detay", "door", "kapi ", "window", "ceiling", "mihrab", "minber",
    "nude", "samos", "hohlen", "male ", "female", "dragonfl", "juvenile", "larva", "moth", "species", "restoran", "restaurant", "hotel", "otel", "construction", "insaat", "factory", "fabrika",
    "termik", "trafo", "elektrik", "kabr", "turbe", "cop ", "boot tour", "gezi 20", "santral", "1[89]\\d\\d", "ottoman era", "pascal sebah", "abdullah freres",
)

# Liste gözle incelendiğinde çıkan ilgisiz kareler. BAD'den ayrıdır çünkü yalnızca
# puanlamada kullanılır: buraya ekleme yapmak yeni istek gerektirmez.
REJECT = words(
    # çatışma, felaket, siyaset, tören
    "pkk", "curfew", "roadblock", "fighting", "bombing", "krieg", "guerre", "refugee", "delegation", "detachement", "kentpark",
    "demonstration", "election", "burning", "cleared ruins", "opening ceremony", "idam", "matem",
    # tarihî baskı, belge, çizim
    "dergisi", "serveti funun", "collection", "turquie afion", "turquie cassaba", "du caucase", "ressam", "beyligi",
    "koprusu plani", "infrared", "kitabe",
    # canlı, eşya, iç mekân, ticari
    "corvus", "chickens", "hayvanlari", "camellia", "juniperus", "munzen", "dignitary", "battaniye", "clothes",
    "icinden", "ev ici", "tunnel", "delfinarium", "mobilya", "mudurlugu", "tekel bayiri", "ruhsat", "jeep",
    "exkursion", "bursaspor", "tcdd", "air base", "cycle path", "adam ne yapiyor", "home dalaman", "a new house",
    "nokia", "branch", "cafe$", "eber son durum", "last water",
    "refuge camp", "refugiados", "barinma", "tanque", "checkpoint", "ottoman dominions", "antioch antakiyeh", "d antioche",
    "murat karayalcin", "gosterimi", "wanderarbeiter", "building a house", "waste container", "buldan bezi",
    "biberi", "elmasi$", "pirinci$", "zeytini", "kofte", "meatball", "etli dolma", "yer fistigi", "menba suyu", "knife",
    "unlu mamul", "et mangal", "inanilmaz etler", "et dinlen", "fruit market", "sucuk", "barana ekibi",
    "bar erkek", "bayan horon", "uc iklim", "macerasi", "grup fotografi", "mermer", "fimar", "maden cikaril", "kasirga",
    "murgul scan", "decke des", "horse love", "kent konseyi", "refit yard", "swimming pool", "opium", "jandarma",
    "crop fm", "genziana", "company building", "geoteknik", "pavements in", "manav$", "fasulye", "plowing",
    "balik tutan", "excavations", "human face", "gaziler gunu",
)
# Adı ilçeyle aynı ama başka yere ait kareler: (plaka, ilçe) → dosya adında geçen sözcükler.
MISPLACED = {
    (10, "Gömeç"): "gomec koprusu", (21, "Dicle"): "on gozlu", (22, "Meriç"): "meric koprusu",
    (25, "Hınıs"): "koprukoy", (26, "Seyitgazi"): "eskisehir plaji", (10, "Havran"): "salfit", (34, "Üsküdar"): "galata",
    (42, "Karapınar"): "alanya", (61, "Çarşıbaşı"): "tarsus", (72, "Kozluk"): "drina",
}


class Api:
    """Sıralı, aralıklı istekler. Yanıtlar diske yazılır: yarıda kesilirse
    betik yeniden çalıştırıldığında kaldığı yerden sürer."""

    CACHE = ROOT / ".dart_tool/district_photo_cache"
    # Wikimedia bu istemciye dakikada ~10 istek veriyor; daha hızlısı 429 döndürür.
    PAUSE = 6.5

    def __init__(self):
        self.calls = 0
        self.CACHE.mkdir(parents=True, exist_ok=True)

    def get(self, host, **params):
        params |= {"format": "json", "formatversion": "2"}
        data = urllib.parse.urlencode(params)
        hit = self.CACHE / (hashlib.sha1(f"{host}?{data}".encode()).hexdigest() + ".json")
        if hit.exists():
            return json.loads(hit.read_text(encoding="utf-8"))
        url = f"https://{host}/w/api.php"
        # Kısa sorgular GET (sunucu önbelleği), uzun başlık listeleri POST.
        short = len(data) < 6000
        attempt = 0
        # Bağlantı kopması geçici olabilir: art arda ~30 dakika sürerse vazgeçilir.
        while attempt < 35:
            time.sleep(self.PAUSE)
            try:
                req = urllib.request.Request(f"{url}?{data}" if short else url, data=None if short else data.encode(),
                                             headers={"User-Agent": UA})
                with urllib.request.urlopen(req, timeout=20) as r:
                    j = json.load(r)
                self.calls += 1
                if "error" in j:
                    raise OSError(j["error"].get("code"))
                hit.write_text(json.dumps(j, ensure_ascii=False), encoding="utf-8")
                return j
            except (OSError, ValueError) as e:
                if isinstance(e, urllib.error.HTTPError) and e.code == 429:
                    # Hız sınırı arıza değildir: istenen süre beklenir, deneme hakkı harcanmaz.
                    wait = int(e.headers.get("Retry-After") or 60) + 1
                else:
                    wait = min(2 ** attempt, 60)
                    attempt += 1
                print(f"  yeniden ({wait} sn): {host} {params.get('prop') or params.get('list')}: {e}", file=sys.stderr,
                      flush=True)
                time.sleep(wait)
        raise SystemExit(f"{host} yanıt vermiyor")

    def query(self, host, **params):
        """action=query, devam (continue) sayfalarıyla."""
        cont = {}
        while True:
            j = self.get(host, action="query", **params, **cont)
            yield j.get("query", {})
            cont = j.get("continue")
            if not cont:
                return


def chunks(seq, n):
    seq = list(seq)
    for i in range(0, len(seq), n):
        yield seq[i:i + n]


def bare(title):
    return title.split(":", 1)[1].replace("_", " ") if ":" in title else title.replace("_", " ")


def resolve(api, lang, titles, prop, **extra):
    """istenen başlık → sayfa (yönlendirmeler çözülmüş, devam sayfaları birleşik)."""
    out = {}
    for part in chunks(dict.fromkeys(titles), 50):
        alias, pages = {}, {}
        for q in api.query(f"{lang}.wikipedia.org", prop=prop, redirects="1", titles="|".join(part), **extra):
            for k in ("normalized", "redirects"):
                for x in q.get(k, []):
                    alias[x["from"]] = x["to"]
            for p in q.get("pages", []):
                old = pages.setdefault(p["title"], {})
                imgs = old.get("images", []) + p.get("images", [])
                old.update(p)
                old["images"] = imgs
        for t in part:
            r = t
            while r in alias:
                r = alias[r]
            p = pages.get(r)
            if p and not p.get("missing"):
                out[t] = p
    return out


def read_sources():
    districts = json.loads((ROOT / "assets/turkey_districts.json").read_text(encoding="utf-8"))
    names = {int(a): b for a, b in re.findall(
        r"Province\(\s*(\d+),\s*'([^']+)'", (ROOT / "lib/data/provinces.dart").read_text(encoding="utf-8"))}
    src = (ROOT / "lib/data/district_highlights.dart").read_text(encoding="utf-8")
    src = src[src.index("const districtLandmarks"):]
    marks, plate = {}, None
    for m in re.finditer(
            r"^  (\d+): \{|'([^']+)':\s*DistrictLandmark\(\s*'([^']+)',\s*'([^']+)'(?:,\s*lang: '(\w+)')?", src, re.M):
        if m[1]:
            plate = int(m[1])
        else:
            marks[plate, m[2]] = (m[3], m[4], m[5] or "tr")
    items = [(int(p), names[int(p)], d[0]) for p, ds in districts.items() for d in ds]
    return items, marks


def single_instance():
    """İki kopya aynı istek kotasını paylaşıp birbirini 429'a düşürür."""
    lock = socket.socket()
    try:
        lock.bind(("127.0.0.1", 47613))
    except OSError:
        raise SystemExit("Betik zaten çalışıyor; ikinci kopya başlatılmadı.")
    return lock


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=str(ROOT / "assets/district_photos.json"))
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    lock = single_instance()  # noqa: F841 - süreç bitene dek tutulur
    api = Api()
    items, marks = read_sources()
    if args.only:
        keep = set(args.only.split(","))
        items = [i for i in items if i[2] in keep]

    # aday: (plaka, ilçe) → {dosya adı: (taban puan, etiket)}
    cand = {(pl, d): {} for pl, _, d in items}

    def add(key, file, score, label=None):
        file = file.replace("_", " ")
        old = cand[key].get(file)
        if old is None or score > old[0]:
            cand[key][file] = (score, label or (old and old[1]))

    # 1. simge maddeleri
    for lang in ("tr", "en"):
        ks = {k: v for k, v in marks.items() if k in cand and v[2] == lang}
        pages = resolve(api, lang, [v[1] for v in ks.values()], "pageimages", piprop="name", pilimit="50")
        for k, (title, art, _) in ks.items():
            if f := pages.get(art, {}).get("pageimage"):
                add(k, f, 30, title)

    # 2. ilçe maddeleri
    title_of = {(pl, d): (f"{d}, {p}" if d != p else d) for pl, p, d in items}
    pages = resolve(api, "tr", title_of.values(), "pageprops|images", ppprop="wikibase_item", imlimit="500")
    qid = {}
    for k, t in title_of.items():
        p = pages.get(t)
        if not p:
            continue
        for im in p["images"]:
            add(k, bare(im["title"]), 3)
        if q := p.get("pageprops", {}).get("wikibase_item"):
            qid[k] = q
    print("madde:", len(pages), "/", len(items))

    # 3. Wikidata
    cats = {}
    by_q = {}
    for part in chunks(dict.fromkeys(qid.values()), 50):
        j = api.get("www.wikidata.org", action="wbgetentities", ids="|".join(part), props="claims")
        for q, e in j["entities"].items():
            by_q[q] = {p: [c["mainsnak"]["datavalue"]["value"] for c in e.get("claims", {}).get(p, [])
                           if "datavalue" in c["mainsnak"]] for p in ("P18", "P373")}
    for k, q in qid.items():
        for f in by_q[q]["P18"]:
            add(k, f, 8)
        if by_q[q]["P373"]:
            cats[k] = by_q[q]["P373"][0]

    # 4. Commons kategorisi ve meydan/manzara/simge alt kategorileri
    def members(cat):
        j = api.get("commons.wikimedia.org", action="query", list="categorymembers", cmtitle="Category:" + cat,
                    cmtype="file|subcat", cmlimit="200", cmprop="title|type")
        ms = j.get("query", {}).get("categorymembers", [])
        return ([bare(m["title"]) for m in ms if m["type"] == "file"],
                [bare(m["title"]) for m in ms if m["type"] == "subcat"])

    print("kategori:", len(cats), "/", len(items))
    for n, (pl, p, d) in enumerate(items):
        k = (pl, d)
        if n % 50 == 0:
            print("tarama", n, "/", len(items), flush=True)
        if k not in cats:
            continue
        files, subs = members(cats[k])
        for f in files:
            add(k, f, 2)
        ranked = []
        for c in subs:
            t = norm(c)
            if BAD.search(t):
                continue
            rank = 0 if SQUARE.search(t) else 1 if VIEW.search(t) else 2 if SIGHT.search(t) else 9
            if rank < 9:
                ranked.append((rank, c))
        for rank, c in sorted(ranked)[:4]:
            for f in members(c)[0]:
                add(k, f, (11, 10, 6)[rank])

    # 5. görsel bilgisi
    info = {}
    def promise(d, f, base):
        n = norm(f)
        return (base + 9 * bool(SQUARE.search(n)) + 8 * bool(VIEW.search(n)) + 5 * bool(SIGHT.search(n))
                + 3 * (norm(d) in n))

    # İstek sayısını sınırla: ilçe başına yalnızca en umut veren adaylar.
    files = set()
    for (_, d), c in cand.items():
        ok = [f for f in c if re.search(r"\.jpe?g$", f, re.I) and not BAD.search(norm(f[:-4]))]
        files |= set(sorted(ok, key=lambda f: (-promise(d, f, c[f][0]), f))[:24])
    print("aday görsel:", len(files), flush=True)
    for part in chunks(sorted(files), 50):
        for q in api.query("commons.wikimedia.org", prop="imageinfo|globalusage", titles="|".join("File:" + f for f in part),
                           iiprop="size|extmetadata", gulimit="500", guprop="",
                           iiextmetadatafilter="Artist|LicenseShortName|Categories"):
            for p in q.get("pages", []):
                e = info.setdefault(bare(p["title"]), {"use": 0})
                e["use"] += len(p.get("globalusage", []))
                if p.get("imageinfo"):
                    e |= p["imageinfo"][0]

    # 6. puanla, çeşitlendir
    result = {}
    others = {norm(p) for _, p, _ in read_sources()[0]} - {"ordu", "van", "agri", "mus", "batman", "usak"}
    for pl, p, d in items:
        scored = []
        nd = norm(d)
        for f, (base, label) in cand[pl, d].items():
            i = info.get(f)
            if not i or "width" not in i:
                continue
            w, h = i["width"], i["height"]
            if w < 1000 or not 1.15 <= w / h <= 2.6:
                continue
            meta = {a: re.sub(r"<[^>]+>", " ", html.unescape(str(b.get("value", ""))))
                    for a, b in i.get("extmetadata", {}).items()}
            lic = meta.get("LicenseShortName", "")
            if not re.match(r"(CC|Public domain|PD|No restrictions|GFDL|FAL|Attribution)", lic, re.I):
                continue
            # Latince tür adı parantezde: canlı fotoğrafı.
            if re.search(r"\([A-Z][a-z]+ [a-z]{4,}( [a-z]+)?\)", f):
                continue
            name = norm(f[:-4])
            if REJECT.search(name) or (m := MISPLACED.get((pl, d))) and m in name:
                continue
            catt = norm(meta.get("Categories", "").replace("|", " . "))
            if BAD.search(catt_clean(catt)) and base < 8:
                continue
            kind, s = "", base + min(i["use"], 6)
            if SQUARE.search(name) or re.search(r"\b(squares in|meydan)", catt):
                kind, s = "meydan", s + 9
            elif VIEW.search(name) or re.search(r"\b(views of|panoramics|aerial photographs|skylines)", catt):
                kind, s = "manzara", s + 8
            elif SIGHT.search(name):
                kind, s = "yer", s + 5
            named = re.search(rf"\b{re.escape(nd)}", name)
            if named:
                s += 3
            # Adından ne olduğu anlaşılmayan kareler ("IMG 12", "S A M O S").
            if not kind and not named and base < 8:
                continue
            # Komşu ilin karesi ya da köy fotoğrafı ilçeyi temsil etmez.
            if any(re.search(rf"\b{o}\b", name) for o in others if o not in (norm(p), nd)):
                continue
            if re.search(r"\bkoyu?\b", name):
                s -= 4
            if w >= 1800:
                s += 1
            if base >= 30:
                kind = "simge"
            scored.append((s, kind, f, label, meta.get("Artist", ""), lic))
        scored.sort(key=lambda x: (-x[0], x[2]))
        # Önce her türden en iyisi, sonra kalanlar puan sırasıyla; benzer adlar tekrarlanmaz.
        order = []
        for kind in ("simge", "meydan", "manzara", "yer"):
            order += [x for x in scored if x[1] == kind][:1]
        order += [x for x in scored if x not in order and x[0] >= 5]
        picked, stems = [], []
        for x in order:
            stem = re.sub(r"\d+|\b(img|dsc|panoramio|jpg|tr|turkey|turkiye)\b", " ", norm(x[2][:-4])).split()
            if any(len(set(stem) & set(o)) >= 0.75 * max(1, min(len(set(stem)), len(set(o)))) and len(stem) > 1
                   for o in stems):
                continue
            stems.append(stem)
            picked.append(x)
            if len(picked) == MAX_PHOTOS:
                break
        if picked:
            result.setdefault(str(pl), {})[d] = [
                [f, credit(artist, lic)] + ([c] if (c := label or caption(d, kind, f)) else [])
                for _, kind, f, label, artist, lic in picked]

    Path(args.out).write_text(json.dumps(result, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    counts = [len(result.get(str(pl), {}).get(d, [])) for pl, _, d in items]
    print("ilçe", len(items), "fotoğraflı", sum(c > 0 for c in counts), "2+", sum(c > 1 for c in counts),
          "toplam", sum(counts), "çağrı", api.calls)


def caption(district, kind, file):
    """Etiket yalnızca dosya adı açıkça söylüyorsa; yoksa uygulama ilçe adını yazar."""
    if kind == "meydan" and "meydan" in norm(file):
        return f"{district} · Meydan"
    if kind == "manzara" and VIEW.search(norm(file)):
        return f"{district} · Manzara"
    return None


def catt_clean(c):
    """Bakım kategorileri (yükleyen, lisans, harita koordinatı) eleme ölçütü değildir."""
    keep = [x for x in c.split("  ") if x]
    c = " ".join(keep)
    return re.sub(r"(self published work|media with locations|pages with maps|files with coordinates|"
                  r"photographs taken on [\d ]+|\d{4}[ \d]*|cc by[ a-z0-9]*|license[ a-z]*|districts? of|"
                  r"\w+ district|taken with [a-z0-9 ]+|location)", " ", c)


def credit(artist, lic):
    artist = re.sub(r"\s+", " ", artist).strip()
    if len(artist) > 40:
        artist = artist[:39].rstrip() + "…"
    return f"{artist or 'Wikimedia Commons'} · {lic}"


if __name__ == "__main__":
    main()
