"""بيجيب تفاسير كاملة من quran.com (API v4) ويحفظ كل تفسير ملف مضغوط.

الصيغة زي ملفات Tanzil: سطر لكل آية "سورة|آية|نص"، والفقرات جوه النص
مفصولة بـ "\\n" (حرفين). الآيات اللي التفسير بيشرحها مع آية قبلها بيبقى
نصها "@<رقم الآية>" (يعني: شوف تفسير الآية دي).

الاستخدام: python3 tool/fetch_tafsir.py <id> <slug> <out_dir>
"""
import gzip
import hashlib
import html
import json
import re
import sys
import time
import urllib.error
import urllib.request

API = "https://api.quran.com/api/v4"
COUNTS = None


def get(url, allow_404=False):
    for attempt in range(6):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AlSalah-App (open source)", "Accept": "application/json"})
            with urllib.request.urlopen(req, timeout=120) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code == 404 and allow_404:
                return None
            print("retry", url, e, file=sys.stderr)
            time.sleep(3 * (attempt + 1))
        except Exception as e:  # noqa: BLE001
            print("retry", url, e, file=sys.stderr)
            time.sleep(3 * (attempt + 1))
    raise SystemExit(f"failed: {url}")


def clean(h):
    h = re.sub(r"(?i)<\s*br\s*/?>", "\n", h)
    h = re.sub(r"(?i)</\s*(p|div|h\d|li)\s*>", "\n", h)
    h = re.sub(r"<[^>]+>", "", h)
    h = html.unescape(h).replace("\r", "")
    lines = [re.sub(r"[ \t\u00a0]+", " ", l).strip() for l in h.split("\n")]
    return "\\n".join(l for l in lines if l)


def counts():
    d = get(f"{API}/chapters")
    return [c["verses_count"] for c in d["chapters"]]


def main():
    tid, slug, out = sys.argv[1], sys.argv[2], sys.argv[3]
    c = counts()
    assert len(c) == 114 and sum(c) == 6236
    rows = {}
    for s in range(1, 115):
        page = 1
        while True:
            d = get(f"{API}/tafsirs/{tid}/by_chapter/{s}?per_page=50&page={page}")
            for t in d["tafsirs"]:
                ss, aa = map(int, t["verse_key"].split(":"))
                rows[(ss, aa)] = clean(t.get("text") or "")
            nxt = (d.get("pagination") or {}).get("next_page")
            if not nxt:
                break
            page = nxt
        print("sura", s, "ok", file=sys.stderr)
    # الآيات اللي ما رجعتش مع السورة (التفسير بيشرحها مع آيات قبلها):
    # بنسأل عنها لوحدها، ولو نصها هو نفس نص آية قبلها بنشاور عليها.
    filled = 0
    for s in range(1, 115):
        for a in range(1, c[s - 1] + 1):
            if (s, a) in rows:
                continue
            d = get(f"{API}/tafsirs/{tid}/by_ayah/{s}:{a}", allow_404=True) or {}
            t = clean((d.get("tafsir") or {}).get("text") or "")
            same = next((b for b in range(a - 1, 0, -1) if t and rows.get((s, b)) == t), None)
            rows[(s, a)] = "" if same else t
            filled += 1
    print("filled", filled, file=sys.stderr)
    lines, empty, missing = [], 0, 0
    for s in range(1, 115):
        last = None
        for a in range(1, c[s - 1] + 1):
            t = rows.get((s, a))
            if t is None:
                missing += 1
                t = ""
            if not t:
                empty += 1
                t = f"@{last}" if last else ""
            else:
                last = a
            lines.append(f"{s}|{a}|{t}")
    raw = ("\n".join(lines) + "\n").encode("utf-8")
    gz = gzip.compress(raw, 9, mtime=0)
    path = f"{out}/{slug}.txt.gz"
    open(path, "wb").write(gz)
    info = {
        "id": slug,
        "quran_com_id": int(tid),
        "file": f"{slug}.txt.gz",
        "bytes": len(gz),
        "text_bytes": len(raw),
        "sha256": hashlib.sha256(gz).hexdigest(),
        "empty": empty,
        "missing": missing,
    }
    json.dump(info, open(f"{out}/{slug}.json", "w"), ensure_ascii=False)
    print(json.dumps(info, ensure_ascii=False))


if __name__ == "__main__":
    main()
