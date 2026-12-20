"""بيطلّع مساجد مصر من ملف OpenStreetMap (geojsonseq من osmium export) لملف صغير جوه التطبيق.

الناتج: content/mosques/egypt.json
  {"source":..., "license":"ODbL 1.0", "date":..., "count":N,
   "m": [[lat*1e5, lng*1e5, "الاسم"], ...]}  مترتبين بخط العرض.
"""
import json
import sys
from datetime import date


def centroid(geom):
    t = geom.get("type")
    c = geom.get("coordinates")
    if t == "Point":
        return c[1], c[0]
    if t == "Polygon":
        ring = c[0]
    elif t == "MultiPolygon":
        ring = c[0][0]
    elif t == "LineString":
        ring = c
    else:
        return None
    if not ring:
        return None
    xs = [p[0] for p in ring]
    ys = [p[1] for p in ring]
    return sum(ys) / len(ys), sum(xs) / len(xs)


MOSQUE_WORDS = ("مسجد", "جامع", "زاوية", "mosque", "masjid", "jami")


def is_mosque(tags):
    religion = tags.get("religion")
    if religion == "muslim":
        return True
    if religion not in (None, ""):
        return False  # كنيسة أو غيرها
    if tags.get("building") == "mosque":
        return True
    name = " ".join(str(tags.get(k, "")) for k in ("name", "name:ar", "name:en")).lower()
    return any(w in name for w in MOSQUE_WORDS)


def main(src, dst, pbf_date):
    seen = set()
    out = []
    stats = {"features": 0, "pow": 0, "religion": {}, "geom": {}}
    with open(src, encoding="utf-8") as f:
        for line in f:
            line = line.strip().lstrip("\x1e")
            if not line:
                continue
            feat = json.loads(line)
            tags = feat.get("properties") or {}
            stats["features"] += 1
            if tags.get("amenity") == "place_of_worship":
                stats["pow"] += 1
                r = tags.get("religion") or "(none)"
                stats["religion"][r] = stats["religion"].get(r, 0) + 1
                g = (feat.get("geometry") or {}).get("type")
                stats["geom"][g] = stats["geom"].get(g, 0) + 1
            if tags.get("amenity") != "place_of_worship" or not is_mosque(tags):
                continue
            ll = centroid(feat.get("geometry") or {})
            if not ll:
                continue
            lat, lng = ll
            if not (21.0 <= lat <= 32.5 and 24.0 <= lng <= 37.5):
                continue
            name = (tags.get("name:ar") or tags.get("name") or "").strip().replace("\n", " ")
            key = (round(lat, 4), round(lng, 4))
            if key in seen:
                continue
            seen.add(key)
            out.append([round(lat * 1e5), round(lng * 1e5), name])
    out.sort(key=lambda r: (r[0], r[1]))
    data = {
        "source": "OpenStreetMap (Geofabrik extract for Egypt)",
        "license": "ODbL 1.0, © OpenStreetMap contributors",
        "date": pbf_date or date.today().isoformat(),
        "count": len(out),
        "m": out,
    }
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    named = sum(1 for r in out if r[2])
    print(f"mosques={len(out)} named={named}")
    print("stats", json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
