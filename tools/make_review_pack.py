#!/usr/bin/env python3
"""يطلّع ملف HTML للمراجعة الشرعية فيه كل النصوص الدينية في التطبيق، منقولة حرفيًا
من ملفات المحتوى (مفيش نص مكتوب هنا). اطبعه أو افتحه في المتصفح وابعته للشيخ.

التشغيل: python3 tools/make_review_pack.py  ← docs/review/review_pack.html
"""
import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "review" / "review_pack.html"


def esc(s):
    return html.escape(str(s or ""))


def quran():
    verses = {}
    for line in (ROOT / "content/quran/quran-uthmani.txt").read_text(encoding="utf-8").splitlines():
        parts = line.split("|", 2)
        if len(parts) == 3 and parts[0].isdigit():
            verses[(int(parts[0]), int(parts[1]))] = parts[2]
    names = re.findall(r'<sura [^>]*index="(\d+)"[^>]*name="([^"]+)"',
                       (ROOT / "content/quran/quran-data.xml").read_text(encoding="utf-8"))
    return verses, {int(i): n for i, n in names}


def table(headers, rows):
    head = "".join(f"<th>{h}</th>" for h in headers + ["سليم؟", "ملاحظة"])
    body = "".join(
        "<tr>" + "".join(f"<td>{c}</td>" for c in r) + "<td class=box>☐</td><td class=note></td></tr>"
        for r in rows
    )
    return f"<table><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table>"


def main():
    parts = []
    verses, names = quran()

    # 1) الأذكار
    for f, title in [("morning", "أذكار الصباح"), ("evening", "أذكار المساء"),
                     ("after_prayer", "الأذكار بعد الصلاة"), ("sleep", "أذكار النوم")]:
        d = json.loads((ROOT / f"content/adhkar/{f}.json").read_text(encoding="utf-8"))
        rows = [[esc(i["id"]), f"<span class=ar>{esc(i['text'])}</span>", esc(i.get("count")),
                 esc(i.get("virtue")), esc(i.get("source"))] for i in d["items"]]
        parts.append(f"<h2>{title} ({len(rows)})</h2><p class=src>المصدر: {esc(d.get('origin'))}</p>")
        parts.append(table(["#", "النص", "العدد", "الفضل", "التخريج"], rows))

    # 1.5) الأدعية (حصن المسلم) وأسماء الله الحسنى
    d = json.loads((ROOT / "content/adhkar/duas.json").read_text(encoding="utf-8"))
    rows = [[esc(ch["title"]), f"<span class=ar>{esc(i['text'])}</span>", esc(i.get("source"))]
            for c in d["categories"] for ch in c["chapters"] for i in ch["items"]]
    parts.append(f"<h2>الأدعية من حصن المسلم ({len(rows)})</h2><p class=src>المصدر: {esc(d.get('origin'))}</p>")
    parts.append(table(["الباب", "الدعاء", "التخريج"], rows))
    n = json.loads((ROOT / "content/adhkar/names.json").read_text(encoding="utf-8"))["names"]
    parts.append(f"<h2>أسماء الله الحسنى ({len(n)})</h2>"
                 "<p class=src>المطلوب: مراجعة الأسماء، والتعليق على عدّها بالترتيب ده (رواية الترمذي).</p>")
    parts.append(table(["#", "الاسم"], [[x["id"], f"<span class=ar>{esc(x['name'])}</span>"] for x in n]))

    # 2) ألفاظ السبحة وتذكير الذكر
    dart = (ROOT / "lib/features/adhkar/domain/short_dhikr.dart").read_text(encoding="utf-8")
    block = dart[dart.index("kShortDhikr"):]
    short = re.findall(r"'([^']+)'", block[: block.index("];")])
    parts.append(f"<h2>ألفاظ السبحة وتذكير الذكر ({len(short)})</h2>")
    parts.append(table(["#", "اللفظ"], [[i + 1, f"<span class=ar>{esc(t)}</span>"] for i, t in enumerate(short)]))

    # 3) الآيات المختارة
    sel = json.loads((ROOT / "content/quran/selected_ayat.json").read_text(encoding="utf-8"))["ayat"]
    rows = []
    for ref in sel:
        s, a = ref.split(":")
        s = int(s)
        a1, a2 = (int(x) for x in (a.split("-") if "-" in a else (a, a)))
        text = " ".join(f"{verses[(s, k)]} ({k})" for k in range(a1, a2 + 1))
        rows.append([esc(ref), esc(names.get(s)), f"<span class=ar>{esc(text)}</span>"])
    parts.append(f"<h2>الآيات المختارة لآية اليوم والتذكير ({len(rows)})</h2>"
                 "<p class=src>النص من مصحف Tanzil (الرسم العثماني)، والمطلوب مراجعة الاختيار نفسه.</p>")
    parts.append(table(["المرجع", "السورة", "النص"], rows))

    # 3.5) الأحاديث
    for f, title in [("ara-nawawi", "الأربعون النووية"), ("ara-qudsi", "الأربعون القدسية")]:
        d = json.loads((ROOT / f"content/hadith/{f}.json").read_text(encoding="utf-8"))
        rows = [[esc(h["hadithnumber"]),
                 "<span class=ar>" + esc(h["text"]).replace("&lt;br&gt;", "<br>") + "</span>"]
                for h in d["hadiths"] if h.get("text", "").strip()]
        parts.append(f"<h2>{title} ({len(rows)})</h2>"
                     "<p class=src>المصدر: مشروع fawazahmed0/hadith-api (Unlicense). "
                     "المطلوب: صحة النص، والتأكد من الدرجة والتخريج المكتوبين في آخر كل حديث.</p>")
        parts.append(table(["#", "الحديث"], rows))

    # 4) الإهداء والأذان
    ded = json.loads((ROOT / "content/dedication.json").read_text(encoding="utf-8"))
    rows = [[f"<span class=ar>{esc(d['text'])}</span>", esc(d.get("source") or "بدون مصدر")] for d in ded["duas"]]
    rows += [[esc(ded["friday_reminder"]["text_male"]), "تذكير الجمعة (رسالة)"]]
    parts.append("<h2>الإهداء والدعاء</h2>")
    parts.append(table(["النص", "المصدر"], rows))
    sounds = json.loads((ROOT / "content/adhan/sounds.json").read_text(encoding="utf-8"))["sounds"]
    parts.append("<h2>تسجيلات الأذان (تتسمع كاملة)</h2>")
    parts.append(table(["الاسم", "الملف"], [[esc(s["name"]), esc(s.get("file") or "-")]
                                             for s in sounds if s["kind"] == "recording"]))

    # 5) القراء
    rec = json.loads((ROOT / "content/audio/reciters.json").read_text(encoding="utf-8"))["reciters"]
    parts.append(f"<h2>القراء ({len(rec)}): التأكد إن كلهم برواية حفص، وسماع عيّنة</h2>")
    parts.append(table(["الشيخ", "النوع"], [[esc(r["name"]), esc(r["style"])] for r in rec]))

    css = """
    body{font-family:'Amiri','Tajawal',serif;direction:rtl;margin:24px;color:#111}
    h1{color:#0F3D2E}h2{color:#0F3D2E;margin-top:32px;border-bottom:2px solid #C9A227}
    table{border-collapse:collapse;width:100%;font-size:14px}
    th,td{border:1px solid #999;padding:6px;vertical-align:top}
    th{background:#eef3ef}.ar{font-size:18px;line-height:1.9}
    .box{text-align:center;font-size:20px;width:40px}.note{width:140px}.src{color:#555}
    @media print{h2{page-break-before:always}h2:first-of-type{page-break-before:auto}}
    """
    doc = (f"<!DOCTYPE html><html lang=ar dir=rtl><head><meta charset=utf-8>"
           f"<title>تطبيق الصلاح: ملف المراجعة الشرعية</title><style>{css}</style></head><body>"
           "<h1>تطبيق الصلاح: ملف المراجعة الشرعية</h1>"
           "<p>كل النصوص الدينية اللي في التطبيق، منقولة حرفيًا من ملفاته. "
           "المطلوب: علامة ✓ قدام كل نص سليم، وملاحظة قدام أي نص محتاج تعديل أو حذف "
           "(خصوصًا درجة الأحاديث في الفضل والتخريج).</p>"
           + "".join(parts) + "</body></html>")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(doc, encoding="utf-8")
    print("wrote", OUT, len(doc) // 1024, "KB")


if __name__ == "__main__":
    main()
