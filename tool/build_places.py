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
assert total > 250
json.dump({"source": "OpenStreetMap contributors (ODbL)", "date": date, "governorates": res},
          open(out, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
