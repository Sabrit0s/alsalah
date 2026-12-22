"""مدن ومراكز مصر لاختيار الموقع من غير GPS، من OpenStreetMap (ODbL).

المدخلات (من osmium export بصيغة geojsonseq):
  adm.geojsonseq: حدود المحافظات (boundary=administrative, admin_level=4)
  places.geojsonseq: الأماكن (place=city/town)
بنربط كل مكان بالمحافظة اللي هو جوه حدودها.

الاستخدام: python3 tool/build_places.py adm.geojsonseq places.geojsonseq out.json DATE
"""
import json
import re
import sys

from shapely.geometry import shape, Point
from shapely.strtree import STRtree

adm_path, places_path, out, date = sys.argv[1:5]
geonames_dir = sys.argv[5] if len(sys.argv) > 5 else None

GOV = {
    "Cairo": "القاهرة", "Giza": "الجيزة", "Alexandria": "الإسكندرية",
    "Qalyubia": "القليوبية", "Al Qalyubiyah": "القليوبية", "Sharqia": "الشرقية", "Ash Sharqiyah": "الشرقية",
    "Dakahlia": "الدقهلية", "Ad Daqahliyah": "الدقهلية", "Gharbia": "الغربية", "Al Gharbiyah": "الغربية",
    "Monufia": "المنوفية", "Al Minufiyah": "المنوفية", "Kafr el-Sheikh": "كفر الشيخ", "Kafr ash Shaykh": "كفر الشيخ",
    "Beheira": "البحيرة", "Al Buhayrah": "البحيرة", "Damietta": "دمياط", "Dumyat": "دمياط",
    "Port Said": "بورسعيد", "Bur Sa'id": "بورسعيد", "Ismailia": "الإسماعيلية", "Al Isma'iliyah": "الإسماعيلية",
    "Suez": "السويس", "As Suways": "السويس", "Faiyum": "الفيوم", "Al Fayyum": "الفيوم",
    "Beni Suweif": "بني سويف", "Bani Suwayf": "بني سويف", "Minya": "المنيا", "Al Minya": "المنيا",
    "Asyut": "أسيوط", "Sohag": "سوهاج", "Suhaj": "سوهاج", "Qena": "قنا", "Qina": "قنا",
    "Luxor": "الأقصر", "Al Uqsur": "الأقصر", "Aswan": "أسوان", "Red Sea": "البحر الأحمر", "Al Bahr al Ahmar": "البحر الأحمر",
    "New Valley": "الوادي الجديد", "Al Wadi al Jadid": "الوادي الجديد", "Matruh": "مطروح", "Matrouh": "مطروح",
    "North Sinai": "شمال سيناء", "Shamal Sina'": "شمال سيناء", "South Sinai": "جنوب سيناء", "Janub Sina'": "جنوب سيناء",
}

# تصحيح كتابة بعض الأسماء العربية في GeoNames.
FIX = {"منصورة": "المنصورة", "سويس": "السويس", "طود": "الطود", "السنطه": "السنطة",
       "سيدى برانى": "سيدي براني", "مدينة الإسماعيلية": "الإسماعيلية"}

FIX = {"منصورة": "المنصورة", "سويس": "السويس", "طود": "الطود", "السنطه": "السنطة",
       "سيدى برانى": "سيدي براني", "مدينة الإسكندرية": "الإسكندرية", "مدينة الإسماعيلية": "الإسماعيلية",
       "محلة الكبرى": "المحلة الكبرى", "ناصر-بوش سابقا": "ناصر", "سيدى عبد الرحمن": "سيدي عبد الرحمن",
       "بنى مزار": "بني مزار", "الباويطى": "الباويطي", "فوه": "فوة"}


def geonames(d):
    """أماكن GeoNames (CC BY 4.0) اللي ليها اسم عربي، مربوطة بالمحافظة."""
    admin = {}
    for l in open(f"{d}/admin1CodesASCII.txt", encoding="utf-8"):
        code, name, ascii_name, _ = l.rstrip("\n").split("\t")
        if code.startswith("EG."):
            admin[code.split(".")[1]] = GOV.get(name) or GOV.get(ascii_name)
    ar, pref = {}, set()
    for l in open(f"{d}/alt/EG.txt", encoding="utf-8"):
        p = l.rstrip("\n").split("\t")
        if len(p) < 4 or p[2] != "ar":
            continue
        is_pref = len(p) > 4 and p[4] == "1"
        if p[1] not in ar or (is_pref and p[1] not in pref):
            ar[p[1]] = p[3]
            if is_pref:
                pref.add(p[1])
    res = []
    for l in open(f"{d}/EG.txt", encoding="utf-8"):
        p = l.rstrip("\n").split("\t")
        gid, name, lat, lng, fcl, fcode, a1, pop = p[0], p[1], float(p[4]), float(p[5]), p[6], p[7], p[10], int(p[14] or 0)
        if fcl != "P" or not (fcode in ("PPLC", "PPLA", "PPLA2", "PPLA3") or pop >= 8000):
            continue
        gov = admin.get(a1)
        if gov and gid in ar:
            res.append((gov, ar[gid], name, lat, lng, pop, fcode in ("PPLC", "PPLA")))
    return res



# أسماء المحافظات زي ما هي في egypt_cities.dart (اللي الإعدادات بتحفظه).
OURS = ["القاهرة", "الجيزة", "الإسكندرية", "القليوبية", "الشرقية", "الدقهلية", "الغربية",
        "المنوفية", "كفر الشيخ", "البحيرة", "دمياط", "بورسعيد", "الإسماعيلية", "السويس",
        "الفيوم", "بني سويف", "المنيا", "أسيوط", "سوهاج", "قنا", "الأقصر", "أسوان",
        "البحر الأحمر", "الوادي الجديد", "مطروح", "شمال سيناء", "جنوب سيناء"]


def norm(s):
    s = re.sub(r"^محافظة\s*", "", s.strip())
    s = re.sub("[إأآا]", "ا", s).replace("ة", "ه").replace("ى", "ي")
    return s.replace(" ", "")


OURS_N = {norm(x): x for x in OURS}
ALIASES = {norm("بور سعيد"): "بورسعيد", norm("الاقصر"): "الأقصر", norm("الإسكندريه"): "الإسكندرية",
           norm("القليوبيه"): "القليوبية", norm("المنوفيه"): "المنوفية", norm("الدقهليه"): "الدقهلية"}

def seq(path):
    for line in open(path, encoding="utf-8"):
        line = line.strip().lstrip("\x1e")
        if line:
            yield json.loads(line)

govs, polys = [], []
for f in seq(adm_path):
    p = f["properties"]
    if p.get("admin_level") != "4" or f["geometry"]["type"] not in ("Polygon", "MultiPolygon"):
        continue
    names = [p.get("name:ar"), p.get("name"), p.get("official_name:ar")]
    gov = None
    for n in names:
        if n:
            k = norm(n)
            gov = OURS_N.get(k) or ALIASES.get(k)
            if gov:
                break
    print("boundary", p.get("name:ar") or p.get("name"), p.get("name:en"), "->", gov)
    if gov:
        govs.append(gov)
        polys.append(shape(f["geometry"]))
missing = set(OURS) - set(govs)
print("governorates", len(set(govs)), "missing", missing)
assert not missing, missing
tree = STRtree(polys)

RANK = {"city": 0, "town": 1}
places = {}
for f in seq(places_path):
    p = f["properties"]
    if f["geometry"]["type"] != "Point" or p.get("place") not in RANK:
        continue
    n = (p.get("name:ar") or p.get("name") or "").strip()
    if not any("\u0621" <= ch <= "\u064a" for ch in n):
        continue
    lng, lat = f["geometry"]["coordinates"]
    pt = Point(lng, lat)
    gov = None
    for i in tree.query(pt):
        if polys[i].contains(pt):
            gov = govs[i]
            break
    if not gov:
        continue
    try:
        pop = int(re.sub(r"\D", "", p.get("population", "") or "0") or 0)
    except ValueError:
        pop = 0
    cap = p.get("capital") in ("yes", "2", "4") or n == gov
    places.setdefault(gov, []).append({"n": n, "en": p.get("name:en", ""), "lat": round(lat, 4),
                                       "lng": round(lng, 4), "pop": pop, "cap": cap,
                                       "rank": RANK[p["place"]]})

def add(gov, n, en, lat, lng, pop, cap, rank):
    n = n.replace("\u0640", "").strip()
    n = FIX.get(n, n)
    if not any("\u0621" <= ch <= "\u064a" for ch in n):
        return
    lst = places.setdefault(gov, [])
    # نفس المكان من المصدرين (أو اسمين لنفس المدينة): بنسيب الأول.
    for x in lst:
        if x["n"] == n or (abs(x["lat"] - lat) < 0.03 and abs(x["lng"] - lng) < 0.03):
            x["cap"] = x["cap"] or cap
            return
    lst.append({"n": n, "en": en, "lat": round(lat, 4), "lng": round(lng, 4), "pop": pop,
                "cap": cap, "rank": rank})


osm = places
places = {}
for gov, lst in osm.items():
    for x in lst:
        add(gov, x["n"], x["en"], x["lat"], x["lng"], x["pop"], x["cap"], x["rank"])
if geonames_dir:
    gn = geonames(geonames_dir)
    print("geonames", len(gn))
    for gov, n, en, lat, lng, pop, cap in gn:
        add(gov, n, en, lat, lng, pop, cap, 1 if pop >= 50000 else 2)

res = []
for gov in OURS:
    items = sorted(places.get(gov, []), key=lambda x: (not x["cap"], x["rank"], -x["pop"], x["n"]))
    seen, uniq = set(), []
    for x in items:
        if x["n"] in seen:
            continue
        seen.add(x["n"])
        uniq.append({k: x[k] for k in ("n", "en", "lat", "lng")})
    res.append({"gov": gov, "places": uniq[:60]})
total = sum(len(g["places"]) for g in res)
print("places", total)
for g in res:
    print(g["gov"], len(g["places"]), [x["n"] for x in g["places"][:8]])
assert total > 250, total
json.dump({"source": "OpenStreetMap contributors (ODbL) + GeoNames (CC BY 4.0)", "date": date, "governorates": res},
          open(out, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
