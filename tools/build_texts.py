"""Збирає texts.db із data/translations/*.json (формат: docs/TRANSLATION_FORMAT.md).
Запуск: python tools/build_texts.py [вихід=app/assets/texts.db] [маска=data/translations/*.json]
Приклад демобази лише з вільним текстом (Куліш):
  python tools/build_texts.py app/assets/texts.db data/translations/ukr-kulish.json"""
import json, sqlite3, sys, glob, os
sys.path.insert(0, os.path.dirname(__file__))
from books import BOOKS, ID, SORT

SHORT = {'ukr-ohienko': 'Огієнко', 'ukr-khomenko': 'Хоменко', 'ukr-turkoniak': 'Турконяк', 'ukr-kulish': 'Куліш', 'web': 'WEB'}
out = sys.argv[1] if len(sys.argv) > 1 else "app/assets/texts.db"
os.makedirs(os.path.dirname(out), exist_ok=True)
if os.path.exists(out): os.remove(out)
db = sqlite3.connect(out)
db.executescript("""
CREATE TABLE books(id INTEGER PRIMARY KEY, usfm TEXT UNIQUE NOT NULL, name_uk TEXT NOT NULL,
                   name_en TEXT NOT NULL, section TEXT NOT NULL, sort INTEGER NOT NULL);
CREATE TABLE translations(id TEXT PRIMARY KEY, name TEXT NOT NULL, lang TEXT NOT NULL,
                          versification TEXT NOT NULL, license TEXT, short TEXT NOT NULL);
CREATE TABLE verses(translation_id TEXT NOT NULL REFERENCES translations(id),
                    book_id INTEGER NOT NULL REFERENCES books(id),
                    chapter INTEGER NOT NULL, verse INTEGER NOT NULL, text TEXT NOT NULL,
                    PRIMARY KEY(translation_id, book_id, chapter, verse)) WITHOUT ROWID;
""")
db.executemany("INSERT INTO books VALUES(?,?,?,?,?,?)",
               [(i + 1, *b, SORT[b[0]]) for i, b in enumerate(BOOKS)])
pattern = sys.argv[2] if len(sys.argv) > 2 else "data/translations/*.json"
files = sorted(glob.glob(pattern))
files = [f for f in files if not f.endswith(".report.json")]
for f in files:
    t = json.load(open(f, encoding="utf-8"))
    db.execute("INSERT INTO translations VALUES(?,?,?,?,?,?)",
               (t["id"], t["name"], t["lang"], t["versification"], t.get("license"),
                SHORT.get(t["id"], t["id"])))
    rows = []
    for code, chs in t["books"].items():
        if code not in ID: raise SystemExit(f"{f}: невідомий код книги {code}")
        for ch, vs in chs.items():
            for v, text in vs.items():
                rows.append((t["id"], ID[code], int(ch), int(v), text))
    db.executemany("INSERT INTO verses VALUES(?,?,?,?,?)", rows)
    print(f"{t['id']}: {len(rows)} віршів")
db.commit(); db.execute("VACUUM"); db.close()
print(out, round(os.path.getsize(out) / 1e6, 1), "МБ")
