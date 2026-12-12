"""Витягує читання дня (Апостол, Євангеліє) з офіційного церковного календаря УГКЦ.

Джерело: https://ugcc.ua/data/tserkovnyy-kalendar-ugkts-na-2026-rik-8059/
(сторінку зберігають як HTML; календар укладено Патріаршою літургійною комісією УГКЦ).
Зберігаються лише адреси уривків (наприклад LUK.12.32-40), без текстів і назв свят.

Запуск (з кореня репозиторію):
    python tools/build_ugcc_readings.py data/ugcc_calendar_2026.html app/assets/readings_ugcc.json

Для кожного дня береться пара «Апостол + Євангеліє» Літургії: перша пара після слова
«Літургія/Літургією» (якщо є), інакше перша пара дня. Дні без Апостола й Євангелія
(Великий піст: читання Часів і Вечірні) пропускаються: там застосунок бере інше джерело.
"""
import html
import json
import re
import sqlite3
import sys
from pathlib import Path

MONTHS = {'Січень': 1, 'Лютий': 2, 'Березень': 3, 'Квітень': 4, 'Травень': 5, 'Червень': 6,
          'Липень': 7, 'Серпень': 8, 'Вересень': 9, 'Жовтень': 10, 'Листопад': 11, 'Грудень': 12}

# Кількість глав (для розрізнення «глава, вірш» і «вірш, вірш»).
MAXCH = {'MAT': 28, 'MRK': 16, 'LUK': 24, 'JHN': 21, 'ACT': 28, 'ROM': 16, '1CO': 16, '2CO': 13,
         'GAL': 6, 'EPH': 6, 'PHP': 4, 'COL': 4, '1TH': 5, '2TH': 3, '1TI': 6, '2TI': 4,
         'TIT': 3, 'PHM': 1, 'HEB': 13, 'JAS': 5, '1PE': 5, '2PE': 3, '1JN': 5, '2JN': 1,
         '3JN': 1, 'JUD': 1}

GOSPELS = {'Мт': 'MAT', 'Мр': 'MRK', 'Мк': 'MRK', 'Лк': 'LUK', 'Ів': 'JHN'}
# Книги, що мають номер (І, ІІ, ІІІ): база -> USFM-суфікс
NUMBERED = {'Кор': 'CO', 'Сол': 'TH', 'Тим': 'TI', 'Пт': 'PE', 'Ів': 'JN'}
PLAIN = {'Ді': 'ACT', 'Рим': 'ROM', 'Гал': 'GAL', 'Еф': 'EPH', 'Флп': 'PHP', 'Кол': 'COL',
         'Тит': 'TIT', 'Флм': 'PHM', 'Євр': 'HEB', 'Як': 'JAS', 'Юд': 'JUD'}


def clean_text(fragment):
    s = re.sub(r'<br\s*/?>', '\n', fragment)
    s = re.sub(r'<[^>]+>', '', s)
    s = html.unescape(s).replace('\xa0', ' ')
    return s.replace('\u2013', '-').replace('\u2014', '-')


def parse_calendar(page):
    """-> [(month, day, readings_text)]"""
    out = []
    for block in page.split('<h4>')[1:]:
        name = block.split('</h4>')[0].strip()
        month = MONTHS.get(name)
        if not month:
            continue
        for row in re.findall(r'<tr>(.*?)</tr>', block, re.S):
            tds = re.findall(r'<td[^>]*>(.*?)</td>', row, re.S)
            if len(tds) < 3:
                continue
            day = clean_text(tds[0]).strip()
            if not day.isdigit():
                continue
            smalls = re.findall(r'<small>(.*?)</small>', tds[2], re.S)
            out.append((month, int(day), '\n'.join(clean_text(x) for x in smalls)))
    return out


def tokens(s):
    return [int(t) if t.isdigit() else t for t in re.findall(r'\d+|[-,.;]', s)]


def parse_verses(vs, usfm, last_verse):
    """'1, 5-2, 1' -> [(1,5,N),(2,1,1)]; повертає список (глава, від, до)."""
    tk = tokens(vs)
    maxch = MAXCH[usfm]
    isnum = lambda x: isinstance(x, int)
    i, ch, out = 0, None, []
    while i < len(tk):
        if not isnum(tk[i]):
            i += 1
            continue
        n = tk[i]
        is_chapter = (i + 2 < len(tk) and tk[i + 1] == ',' and isnum(tk[i + 2])
                      and n <= maxch and (ch is None or n > ch))
        if is_chapter:
            ch = n
            i += 2
            v1 = tk[i]
        else:
            if ch is None:
                raise ValueError('немає глави: ' + vs)
            v1 = n
        i += 1
        if i < len(tk) and tk[i] == '-' and i + 1 < len(tk) and isnum(tk[i + 1]):
            n2 = tk[i + 1]
            cross = (i + 3 < len(tk) and tk[i + 2] == ',' and isnum(tk[i + 3])
                     and n2 > ch and n2 <= maxch
                     and not (i + 4 < len(tk) and tk[i + 4] == '-'))  # «9, 8-10, 15-23» = друкарська помилка
            if cross:
                out.append((ch, v1, last_verse(usfm, ch)))
                for mid in range(ch + 1, n2):
                    out.append((mid, 1, last_verse(usfm, mid)))
                out.append((n2, 1, tk[i + 3]))
                ch = n2
                i += 4
            else:
                out.append((ch, v1, n2))
                i += 2
        else:
            out.append((ch, v1, v1))
    if not out:
        raise ValueError('порожньо: ' + vs)
    return out


def book_code(kind, prefix, base, zach):
    if kind == 'Єв':
        return GOSPELS.get(base)
    if base == 'Єв':            # помилка в джерелі: «Ап. Єв. 311 зач.» = Євр.
        return 'HEB'
    if base in NUMBERED:
        num = len(prefix) if prefix else None
        if num is None and base == 'Тим':   # «Ап. Тим. 292 зач.»: за номером зачала
            num = 1 if zach and zach < 290 else 2
        if num is None or num > 3:
            return None
        if base == 'Ів' and num == 0:
            return None
        return f'{num}{NUMBERED[base]}'
    return PLAIN.get(base)


def extract_items(text, last_verse):
    """Усі читання «Ап.»/«Єв.» у тексті дня: [(kind, pos, refs|None, error)]."""
    text = text.replace('Ап. Єв. ', 'Ап. Євр. ')   # помилка в джерелі
    marks = list(re.finditer(r'(Ап|Єв)\.', text))
    items = []
    for k, m in enumerate(marks):
        end = marks[k + 1].start() if k + 1 < len(marks) else len(text)
        body = text[m.end():end]
        bm = re.match(r'[\s:\-]*([IІ]{1,3})?\s*([А-ЯІЇЄҐ][а-яіїєґ]{1,4})\.?,?', body)
        if not bm:
            continue                       # напр. «Ап.:» — це підпис, а не читання
        prefix, base = bm.group(1), bm.group(2)
        rest = re.sub(r'\([^)]*\)', ' ', body[bm.end():])
        zm = re.search(r'(\d+)\s*зач|зач\.?\s*(\d+)', rest)
        if not zm:
            items.append((m.group(1), m.start(), None, 'немає зачала'))
            continue
        zach = int(zm.group(1) or zm.group(2))
        usfm = book_code(m.group(1), prefix, base, zach)
        if not usfm or usfm not in MAXCH:
            items.append((m.group(1), m.start(), None, f'невідома книга {base}'))
            continue
        after = rest[zm.end():].lstrip(' ;,.')
        vm = re.match(r'[\d\s,;.\-]+', after)
        try:
            if not vm:
                raise ValueError('немає віршів')
            segs = parse_verses(vm.group(0), usfm, last_verse)
            refs = [f'{usfm}.{c}.{a}-{b}' if a != b else f'{usfm}.{c}.{a}' for c, a, b in segs]
            items.append((m.group(1), m.start(), refs, None))
        except Exception as e:             # noqa: BLE001
            items.append((m.group(1), m.start(), None, f'{usfm}: {e}'))
    return items


def pick(items, text):
    start = 0
    lm = re.search(r'Літургі[юїяє]', text)
    if lm:
        start = lm.start()
    pool = [it for it in items if it[1] >= start] or items
    ap = next((it for it in pool if it[0] == 'Ап' and it[2]), None)
    if ap:
        ev = next((it for it in pool if it[0] == 'Єв' and it[2] and it[1] > ap[1]), None)
        return ap[2], (ev[2] if ev else None)
    # дні без Апостола: беремо Євангеліє, але не ранкове (Утр.)
    for it in pool:
        if it[0] == 'Єв' and it[2]:
            line_start = text.rfind('\n', 0, it[1]) + 1
            if not text[line_start:it[1]].strip().startswith('Утр'):
                return None, it[2]
    return None, None


def main(src, dst, db_path='app/assets/texts.db'):
    db = sqlite3.connect(db_path)

    def last_verse(usfm, ch):
        r = db.execute(
            "SELECT MAX(v.verse) FROM verses v JOIN books b ON b.id=v.book_id "
            "WHERE v.translation_id='ukr-ohienko' AND b.usfm=? AND v.chapter=?",
            (usfm, ch)).fetchone()
        if not r or r[0] is None:
            raise ValueError(f'у базі немає {usfm} {ch}')
        return r[0]

    page = Path(src).read_text(encoding='utf-8')
    result, problems, skipped = {}, [], []
    for month, day, text in parse_calendar(page):
        key = f'2026-{month:02d}-{day:02d}'
        items = extract_items(text, last_verse)
        epistle, gospel = pick(items, text)
        bad = [it for it in items if it[3]]
        if bad:
            problems.append((key, [it[3] for it in bad]))
        if not epistle and not gospel:
            skipped.append(key)
            continue
        entry = {}
        if gospel:
            entry['gospel'] = gospel
        if epistle:
            entry['epistle'] = epistle
        result[key] = entry
    Path(dst).parent.mkdir(parents=True, exist_ok=True)
    Path(dst).write_text(json.dumps(result, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'днів із читаннями: {len(result)}; без читань Літургії: {len(skipped)}')
    for key, errs in problems:
        print('  увага', key, errs)


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(*sys.argv[1:4])
