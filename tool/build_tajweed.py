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

# الفروق المسموح بيها: التشكيل وعلامات الضبط والوقف (U+064B..U+065F وU+0670
# وU+06D6..U+06ED)، والمسافات والعلامات الخفية والتطويل، وأشكال الألف والياء
# والهمزة. الحروف الأساسية لازم تبقى هي هي.
SOFT = (
    {chr(c) for c in range(0x064B, 0x0660)}
    | {chr(c) for c in range(0x06D6, 0x06EE)}
    | set("\u0670 \u200c\u200d\u200b\u00a0ـ")
    | set("اٱٲٳإأآءئؤىٮۧۦ")
)
SOFT |= set("<>")
NORM = str.maketrans({"ؤ": "و", "ٮ": "ى", "ي": "ى"})


def base(x):
    """الحروف الأساسية بس (من غير تشكيل ولا علامات)، علشان نتأكد إن النصين نفس الحروف."""
    return "".join(c for c in x.translate(NORM) if c not in SOFT)


def basmala_len(mine, plain):
    """Tanzil بيحط البسملة (4 كلمات) في أول آية من كل سورة، وquran.com لأ."""
    b = base("بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ")
    if base(plain).startswith(b) or not base(mine).startswith(b):
        return 0
    pos = -1
    for _ in range(4):
        pos = mine.find(" ", pos + 1)
        if pos < 0:
            return 0
    return pos + 1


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


TOKEN = re.compile(r"<span class=end>.*?</span>|<tajweed class=([a-z_]+)>|</tajweed>|<[^>]+>|[^<]+", re.S)


def parse(tagged):
    """بيرجع (النص من غير علامات، [(من، لحد، الحكم)]). العلامات ممكن تتداخل."""
    out, spans, stack, n = [], [], [], 0
    for m in TOKEN.finditer(tagged):
        tok = m.group(0)
        if m.group(1):
            stack.append((n, m.group(1)))
        elif tok == "</tajweed>":
            if stack:
                start, rule = stack.pop()
                if n > start:
                    spans.append((start, n, rule))
        elif tok.startswith("<"):
            continue
        else:
            out.append(tok)
            n += len(tok)
    text = "".join(out)
    lead = len(text) - len(text.lstrip())
    return text.strip(), [(a - lead, b - lead, r) for a, b, r in spans]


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
        full = text[key]
        skip = basmala_len(full, plain)
        mine = full[skip:]
        if base(plain) != base(mine):
            bad.append((key, base(plain)[:40], base(mine)[:40]))
            continue
        sm = difflib.SequenceMatcher(None, plain, mine, autojunk=False)
        mp = [None] * (len(plain) + 1)
        for op, i1, i2, j1, j2 in sm.get_opcodes():
            if op != "equal":
                kinds[(plain[i1:i2], mine[j1:j2])] += 1
            if op == "equal":
                for k in range(i2 - i1):
                    mp[i1 + k] = skip + j1 + k
            elif op == "replace":
                for k in range(i2 - i1):
                    mp[i1 + k] = skip + j1 + min(k, j2 - j1 - 1)
        mp[len(plain)] = len(full)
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
    print("lost spans", lost, "bad", len(bad), bad[:20])
    if bad:
        raise SystemExit("the letters differ from the Tanzil text")
    json.dump({"source": "quran.com text_uthmani_tajweed", "rules": rules, "ayat": result},
              open(sys.argv[2], "w", encoding="utf-8"), separators=(",", ":"), ensure_ascii=False)


if __name__ == "__main__":
    main()
