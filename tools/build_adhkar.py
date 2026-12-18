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


if __name__ == "__main__":
    main()
