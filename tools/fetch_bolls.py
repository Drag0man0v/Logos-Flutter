"""Завантажує переклад з bolls.life по главах і зберігає плоским JSON
(формат як у /static/translations/<КОД>.json: book, chapter, verse, text).
Запуск: python tools/fetch_bolls.py <КОД> <вихід.json>
Приклад: python tools/fetch_bolls.py UKRK data/raw/UKRK.json
Потім: python tools/convert_flat.py ... (див. README)."""
import json, os, sys, time, urllib.request

code, out = sys.argv[1], sys.argv[2]
os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
rows = []


def get(url):
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url, timeout=30) as r:
                return json.loads(r.read().decode("utf-8"))
        except Exception as e:
            if attempt == 3:
                raise
            time.sleep(1.5 * (attempt + 1))


for book in range(1, 67):
    chapter = 1
    while True:
        data = get(f"https://bolls.life/get-text/{code}/{book}/{chapter}/")
        if not data:
            break
        for v in data:
            rows.append({"book": book, "chapter": chapter,
                         "verse": v["verse"], "text": v["text"]})
        chapter += 1
        time.sleep(0.15)
    print("книга", book, "глав:", chapter - 1, "усього віршів:", len(rows), flush=True)

json.dump(rows, open(out, "w", encoding="utf-8"), ensure_ascii=False)
print("готово:", out, len(rows), "віршів")
