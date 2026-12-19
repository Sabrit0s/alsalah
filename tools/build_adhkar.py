"""
يبني ملفات الأذكار في content/adhkar/ من مصادر مفتوحة موثّقة.

المصادر (راجع content/SOURCES.md):
  1. أذكار الصباح والمساء: Seen-Arabic/Morning-And-Evening-Adhkar-DB (رخصة MIT)
     https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB  — commit 39d422f
  2. أذكار النوم وبعد الصلاة: kosratdev/muslim-data-android (رخصة Apache 2.0)
     https://github.com/kosratdev/muslim-data-android — commit f7968b8
     (الفصل 25: الأذكار بعد السلام من الصلاة، الفصل 29: أذكار النوم)
  كلاهما منقول من كتاب "حصن المسلم" للشيخ سعيد بن علي بن وهف القحطاني رحمه الله.

الاستخدام:
  git clone https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB /tmp/seen
  git clone https://github.com/kosratdev/muslim-data-android /tmp/md
  python3 tools/build_adhkar.py /tmp/seen /tmp/md

قاعدة: النصوص تُنقل كما هي حرفيًا، بدون أي تعديل.
"""
import json
import sqlite3
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "content" / "adhkar"
SEEN_REF = "Seen-Arabic/Morning-And-Evening-Adhkar-DB@39d422f (MIT)"
MD_REF = "kosratdev/muslim-data-android@f7968b8 (Apache-2.0)"


def build_morning_evening(seen_dir: Path):
    data = json.loads((seen_dir / "ar.json").read_text(encoding="utf-8"))
    morning, evening = [], []
    for x in data:
        if x["order"] == 1:
            # المقدمة ("الحمد لله وحده...") ليست ذكرًا يُكرر.
            continue
        item = {
            "id": f"me-{x['order']}",
            "text": x["content"].strip(),
            "count": int(x["count"]),
            "virtue": (x.get("fadl") or "").strip() or None,
            "source": x["source"].strip(),
        }
        if x["type"] in (0, 1):
            morning.append(item)
        if x["type"] in (0, 2):
            evening.append(item)
    return morning, evening


def build_chapter(db_path: Path, chapter_id: int, prefix: str):
    c = sqlite3.connect(db_path)
    items = []
    for iid, text in c.execute(
        "select _id, item from azkar_item where chapter_id=? order by _id",
        (chapter_id,),
    ):
        refs = [
            r[0].strip()
            for r in c.execute(
                "select t.reference from azkar_reference r "
                "join azkar_reference_translation t on t.reference_id = r._id "
                "where r.item_id=? and t.language='ar'",
                (iid,),
            )
        ]
        items.append({
            "id": f"{prefix}-{iid}",
            "text": text.strip(),
            # عدد التكرار مذكور داخل النص نفسه (مثل: ثلاثاً وثلاثين)، فالعداد هنا مرة واحدة.
            "count": 1,
            "virtue": None,
            "source": " ".join(refs),
        })
    return items


# فصول موجودة في ملفات لوحدها (الصباح والمساء من مصدر تاني، والنوم وبعد الصلاة).
SKIP_IN_DUAS = {25, 27, 28, 29}


def build_duas(db_path: Path):
    """حصن المسلم كامل مقسّم لأقسام وفصول (غير الفصول اللي في SKIP_IN_DUAS)."""
    c = sqlite3.connect(db_path)
    cats = []
    for cid, cname in c.execute(
        "select category_id, category_name from azkar_category_translation "
        "where language='ar' order by category_id"
    ).fetchall():
        chapters = []
        for chid, chname in c.execute(
            "select ch._id, t.chapter_name from azkar_chapter ch "
            "join azkar_chapter_translation t on t.chapter_id = ch._id and t.language='ar' "
            "where ch.category_id=? order by ch._id",
            (cid,),
        ).fetchall():
            if chid in SKIP_IN_DUAS:
                continue
            items = build_chapter(db_path, chid, f"d{chid}")
            if items:
                chapters.append({"id": chid, "title": chname.strip(), "items": items})
        if chapters:
            cats.append({"id": cid, "title": cname.strip(), "chapters": chapters})
    return cats


def build_names(db_path: Path):
    """أسماء الله الحسنى (99) بالترتيب اللي في قاعدة البيانات."""
    c = sqlite3.connect(db_path)
    return [
        {"id": i, "name": n.strip()}
        for i, n in c.execute("select _id, name from name order by _id")
    ]


def write(name: str, title: str, items, origin: str):
    OUT.mkdir(parents=True, exist_ok=True)
    payload = {"id": name, "title": title, "origin": origin, "items": items}
    (OUT / f"{name}.json").write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"{name}: {len(items)} items")


def main():
    seen_dir, md_dir = Path(sys.argv[1]), Path(sys.argv[2])
    db = md_dir / "muslim-data/src/main/assets/database/muslim_db_v2.5.1.db"
    morning, evening = build_morning_evening(seen_dir)
    write("morning", "أذكار الصباح", morning, SEEN_REF)
    write("evening", "أذكار المساء", evening, SEEN_REF)
    write("after_prayer", "الأذكار بعد الصلاة", build_chapter(db, 25, "ap"), MD_REF)
    write("sleep", "أذكار النوم", build_chapter(db, 29, "sl"), MD_REF)
    duas = build_duas(db)
    (OUT / "duas.json").write_text(json.dumps(
        {"id": "duas", "title": "الأدعية (حصن المسلم)", "origin": MD_REF,
         "skipped_chapters": sorted(SKIP_IN_DUAS), "categories": duas},
        ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("duas:", len(duas), "categories,",
          sum(len(x["chapters"]) for x in duas), "chapters,",
          sum(len(ch["items"]) for x in duas for ch in x["chapters"]), "items")
    names = build_names(db)
    assert len(names) == 99, len(names)
    (OUT / "names.json").write_text(json.dumps(
        {"id": "names", "title": "أسماء الله الحسنى", "origin": MD_REF, "names": names},
        ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("names:", len(names))


if __name__ == "__main__":
    main()
