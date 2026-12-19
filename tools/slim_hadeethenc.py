"""بيشيل من ملف الموسوعة الحقول اللي التطبيق مش بيعرضها (الترجمات ومعاني الكلمات)،
من غير ما يغيّر أي نص. نفس اللي بيعمله workflow "Fetch hadith with explanation".
التشغيل: python3 tools/slim_hadeethenc.py content/hadith/hadeethenc-ar.json
"""
import hashlib
import json
import sys

KEEP = ['id', 'title', 'hadeeth_intro', 'hadeeth', 'attribution', 'grade',
        'explanation', 'hints', 'reference', 'categories']

path = sys.argv[1]
doc = json.load(open(path, encoding='utf-8'))
before = {h['id']: h for h in doc['hadeeths']}
doc['hadeeths'] = [{k: h[k] for k in KEEP if k in h} for h in doc['hadeeths']]
for h in doc['hadeeths']:
    for k, v in h.items():
        assert before[h['id']][k] == v  # النص زي ما هو
json.dump(doc, open(path, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
sha = hashlib.sha256(open(path, 'rb').read()).hexdigest()
open(path + '.sha256', 'w').write(f'{sha}  {path.split("/")[-1]}\n')
print(len(doc['hadeeths']), 'hadeeths', sha)
