"""مدن ومراكز مصر لاختيار الموقع من غير GPS، من GeoNames (CC BY 4.0).

الملفات: EG.txt (الأماكن)، وalternatenames/EG.txt (الأسماء بالعربي)،
وadmin1CodesASCII.txt (المحافظات). بناخد عاصمة كل محافظة ومركز (PPLA/PPLA2/PPLC)
وأي مدينة سكانها 15 ألف أو أكتر، وبنربطهم بالمحافظة.

الاستخدام: python3 tool/build_places.py <dir> content/places/egypt.json
"""
import json
import sys

d, out = sys.argv[1], sys.argv[2]

# اسم المحافظة بالعربي زي ما هو في egypt_cities.dart (اللي الإعدادات بتحفظه).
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

admin = {}
for l in open(f"{d}/admin1CodesASCII.txt", encoding="utf-8"):
    code, name, ascii_name, _ = l.rstrip("\n").split("\t")
    if code.startswith("EG."):
        admin[code.split(".")[1]] = GOV.get(name) or GOV.get(ascii_name)
missing = {k for k, v in admin.items() if v is None}
print("admin1", len(admin), "unmapped", missing)
assert not missing, missing

ar = {}
pref = set()
for l in open(f"{d}/alt/EG.txt", encoding="utf-8"):
    p = l.rstrip("\n").split("\t")
    if len(p) < 4 or p[2] != "ar":
        continue
    gid, name = p[1], p[3]
    is_pref = len(p) > 4 and p[4] == "1"
    if gid not in ar or (is_pref and gid not in pref):
        ar[gid] = name
        if is_pref:
            pref.add(gid)

places = {}
for l in open(f"{d}/EG.txt", encoding="utf-8"):
    p = l.rstrip("\n").split("\t")
    gid, name, lat, lng, fclass, fcode, a1, pop = p[0], p[1], float(p[4]), float(p[5]), p[6], p[7], p[10], int(p[14] or 0)
    if fclass != "P":
        continue
    if not (fcode in ("PPLC", "PPLA", "PPLA2", "PPLA3") or pop >= 8000):
        continue
    gov = admin.get(a1)
    if not gov or gid not in ar:
        continue
    n = FIX.get(ar[gid], ar[gid]).strip()
    if not any("\u0621" <= ch <= "\u064a" for ch in n):
        continue
    cap = fcode in ("PPLC", "PPLA")
    places.setdefault(gov, []).append({"n": n, "en": name, "lat": round(lat, 4), "lng": round(lng, 4), "pop": pop, "cap": cap})

res = []
for gov in sorted(places):
    # العاصمة الأول، وبعدها الأكبر سكانًا، بحد أقصى 40 مكان للمحافظة.
    items = sorted(places[gov], key=lambda x: (not x["cap"], -x["pop"]))
    seen, uniq = set(), []
    for x in items:
        if x["n"] in seen:
            continue
        seen.add(x["n"])
        uniq.append({k: x[k] for k in ("n", "en", "lat", "lng")})
    uniq = uniq[:40]
    res.append({"gov": gov, "places": uniq})
total = sum(len(g["places"]) for g in res)
print("governorates", len(res), "places", total)
for g in res:
    print(g["gov"], len(g["places"]), [x["n"] for x in g["places"][:6]])
assert len(res) >= 27 and total > 250
json.dump({"source": "GeoNames (CC BY 4.0) — geonames.org", "governorates": res},
          open(out, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
