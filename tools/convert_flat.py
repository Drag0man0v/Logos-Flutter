"""Плоский JSON ({book, chapter, verse, text}) -> формат docs/TRANSLATION_FORMAT.md.
Запуск: python tools/convert_flat.py <вхід.json> <вихід.json> <id> "<назва>" <masoretic|lxx> [джерело] [ліцензія]
Ліцензія за замовчуванням unconfirmed-demo-only; для вільного тексту вкажи public-domain.
Прибирає HTML (<i>, <b>, <br/>), уніфікує апостроф, пропускає порожні вірші."""
import json, re, sys, os, collections
sys.path.insert(0, os.path.dirname(__file__))
from books import BOOKS

src, dst, tid, name, vers = sys.argv[1:6]
source = sys.argv[6] if len(sys.argv) > 6 else os.path.basename(src)
license_ = sys.argv[7] if len(sys.argv) > 7 else "unconfirmed-demo-only"
rows = json.load(open(src, encoding="utf-8"))
books = collections.defaultdict(lambda: collections.defaultdict(dict))
skipped = []
for r in rows:
    text = re.sub(r"<\s*/?\s*br\s*/?\s*>", " ", r["text"])
    text = re.sub(r"</?[ib]>", "", text)
    text = re.sub(r"\s+", " ", text.replace("'", "’")).strip()
    if not text:
        skipped.append((r["book"], r["chapter"], r["verse"])); continue
    books[BOOKS[r["book"] - 1][0]][str(r["chapter"])][str(r["verse"])] = text
out = {"id": tid, "name": name, "lang": "uk", "versification": vers,
       "license": license_, "source": source, "books": books}
json.dump(out, open(dst, "w", encoding="utf-8"), ensure_ascii=False)
print(tid, len(books), "книг", sum(len(v) for c in books.values() for v in c.values()),
      "віршів; порожніх пропущено:", skipped)
