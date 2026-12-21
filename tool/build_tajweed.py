"""ألوان التجويد على نص Tanzil اللي في التطبيق، من غير ما نغيّر النص.

بنجيب نص التجويد من quran.com (text_uthmani_tajweed: النص وجواه علامات
<tajweed class=...>)، وبنطابق حروفه على نص Tanzil حرف بحرف، وبنحفظ لكل
آية أماكن الحروف (من/لحد) ونوع الحكم. النص نفسه بيفضل من Tanzil زي ما هو.

الفروق المسموح بيها بين النصين: علامات الوقف والمسافات والعلامات الخفية
وشكل الهمزة على الكرسي. لو فيه فرق تاني الأداة بتقف.

الاستخدام: python3 tool/build_tajweed.py content/quran/quran-uthmani.txt out.json
"""
import collections
import difflib
import json
import re
import sys
import time
import urllib.request

URL = "https://api.quran.com/api/v4/quran/verses/uthmani_tajweed"

# علامات الوقف، والمسافة، والعلامات الخفية، والتطويل، وأشكال الهمزة.
SOFT = set("ۖۗۘۙۚۛۜ۞۩ \u200c\u200d\u200b\u00a0ـ") | set("ٔءۧۦ")


def get(url):
    for attempt in range(6):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AlSalah-App (open source)", "Accept": "application/json"})
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.load(r)
        except Exception as e:  # noqa: BLE001
            print("retry", e, file=sys.stderr)
            time.sleep(5 * (attempt + 1))
    raise SystemExit("failed")


TAG = re.compile(r"<tajweed class=([a-z_]+)>(.*?)</tajweed>|<span class=end>.*?</span>|<[^>]+>", re.S)


def parse(tagged):
    """بيرجع (النص من غير علامات، [(من، لحد، الحكم)])."""
    out, spans, pos = [], [], 0
    for m in TAG.finditer(tagged):
        out.append(tagged[pos:m.start()])
        if m.group(1):
            start = sum(map(len, out))
            out.append(m.group(2))
            spans.append((start, start + len(m.group(2)), m.group(1)))
        pos = m.end()
    out.append(tagged[pos:])
    return "".join(out).strip(), spans


def ours(path):
    t = {}
    for l in open(path, encoding="utf-8"):
        l = l.rstrip("\n")
        if not l or l.startswith("#"):
            continue
        s, a, x = l.split("|", 2)
        t[f"{s}:{a}"] = x
    return t


def main():
    text = ours(sys.argv[1])
    verses = get(URL)["verses"]
    assert len(verses) == 6236, len(verses)
    rules = []
    result, bad, lost, kinds = {}, [], 0, collections.Counter()
    for v in verses:
        key = v["verse_key"]
        plain, spans = parse(v["text_uthmani_tajweed"])
        mine = text[key]
        sm = difflib.SequenceMatcher(None, plain, mine, autojunk=False)
        mp = [None] * (len(plain) + 1)
        for op, i1, i2, j1, j2 in sm.get_opcodes():
            if op != "equal":
                diff = set(plain[i1:i2]) | set(mine[j1:j2])
                if not diff <= SOFT:
                    bad.append((key, plain[i1:i2], mine[j1:j2]))
                kinds[(plain[i1:i2], mine[j1:j2])] += 1
            if op == "equal":
                for k in range(i2 - i1):
                    mp[i1 + k] = j1 + k
            elif op == "replace":
                for k in range(i2 - i1):
                    mp[i1 + k] = j1 + min(k, j2 - j1 - 1)
        mp[len(plain)] = len(mine)
        out = []
        for a, b, r in spans:
            idx = [mp[k] for k in range(a, b) if mp[k] is not None]
            if not idx:
                lost += 1
                continue
            if r not in rules:
                rules.append(r)
            out.append([min(idx), max(idx) + 1, rules.index(r)])
        result[key] = out
    print("rules", rules)
    print("diff kinds", kinds.most_common(25))
    print("lost spans", lost, "bad diffs", len(bad), bad[:20])
    if bad:
        raise SystemExit("text differs beyond pause marks and hamza forms")
    json.dump({"source": "quran.com text_uthmani_tajweed", "rules": rules, "ayat": result},
              open(sys.argv[2], "w", encoding="utf-8"), separators=(",", ":"), ensure_ascii=False)


if __name__ == "__main__":
    main()
