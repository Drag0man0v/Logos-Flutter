"""Книги: id = порядковий номер = номер книги у JSON-файлах UBIO/UTT/HOM (1–66 канон, 67–77 другоканонічні)."""
BOOKS = [
 ("GEN","Буття","Genesis","OT"),("EXO","Вихід","Exodus","OT"),("LEV","Левіт","Leviticus","OT"),
 ("NUM","Числа","Numbers","OT"),("DEU","Второзаконня","Deuteronomy","OT"),
 ("JOS","Ісуса Навина","Joshua","OT"),("JDG","Суддів","Judges","OT"),("RUT","Рути","Ruth","OT"),
 ("1SA","1 Самуїла","1 Samuel","OT"),("2SA","2 Самуїла","2 Samuel","OT"),
 ("1KI","1 Царів","1 Kings","OT"),("2KI","2 Царів","2 Kings","OT"),
 ("1CH","1 Хроніка","1 Chronicles","OT"),("2CH","2 Хроніка","2 Chronicles","OT"),
 ("EZR","Езри","Ezra","OT"),("NEH","Неємії","Nehemiah","OT"),("EST","Естери","Esther","OT"),
 ("JOB","Іова","Job","OT"),("PSA","Псалми","Psalms","OT"),("PRO","Приповідки","Proverbs","OT"),
 ("ECC","Проповідник","Ecclesiastes","OT"),("SNG","Пісня Пісень","Song of Solomon","OT"),
 ("ISA","Ісаї","Isaiah","OT"),("JER","Єремії","Jeremiah","OT"),("LAM","Плач Єремії","Lamentations","OT"),
 ("EZK","Єзекиїла","Ezekiel","OT"),("DAN","Даниїла","Daniel","OT"),("HOS","Осії","Hosea","OT"),
 ("JOL","Йоіла","Joel","OT"),("AMO","Амоса","Amos","OT"),("OBA","Авдія","Obadiah","OT"),
 ("JON","Йони","Jonah","OT"),("MIC","Міхея","Micah","OT"),("NAM","Наума","Nahum","OT"),
 ("HAB","Авакума","Habakkuk","OT"),("ZEP","Софонії","Zephaniah","OT"),("HAG","Аггея","Haggai","OT"),
 ("ZEC","Захарії","Zechariah","OT"),("MAL","Малахії","Malachi","OT"),
 ("MAT","Від Матея","Matthew","NT"),("MRK","Від Марка","Mark","NT"),("LUK","Від Луки","Luke","NT"),
 ("JHN","Від Йоана","John","NT"),("ACT","Діяння","Acts","NT"),("ROM","До Римлян","Romans","NT"),
 ("1CO","1 до Корінтян","1 Corinthians","NT"),("2CO","2 до Корінтян","2 Corinthians","NT"),
 ("GAL","До Галатів","Galatians","NT"),("EPH","До Ефесян","Ephesians","NT"),
 ("PHP","До Филип’ян","Philippians","NT"),("COL","До Колосян","Colossians","NT"),
 ("1TH","1 до Солунян","1 Thessalonians","NT"),("2TH","2 до Солунян","2 Thessalonians","NT"),
 ("1TI","1 до Тимотея","1 Timothy","NT"),("2TI","2 до Тимотея","2 Timothy","NT"),
 ("TIT","До Тита","Titus","NT"),("PHM","До Филимона","Philemon","NT"),("HEB","До Євреїв","Hebrews","NT"),
 ("JAS","Якова","James","NT"),("1PE","1 Петра","1 Peter","NT"),("2PE","2 Петра","2 Peter","NT"),
 ("1JN","1 Йоана","1 John","NT"),("2JN","2 Йоана","2 John","NT"),("3JN","3 Йоана","3 John","NT"),
 ("JUD","Юди","Jude","NT"),("REV","Об’явлення","Revelation","NT"),
 ("1ES","1 Ездри (3 Ездри)","1 Esdras","DC"),("TOB","Товита","Tobit","DC"),("JDT","Юдити","Judith","DC"),
 ("WIS","Мудрости","Wisdom","DC"),("SIR","Сираха","Sirach","DC"),("LJE","Лист Єремії","Letter of Jeremiah","DC"),
 ("BAR","Варуха","Baruch","DC"),("1MA","1 Макавеїв","1 Maccabees","DC"),("2MA","2 Макавеїв","2 Maccabees","DC"),
 ("3MA","3 Макавеїв","3 Maccabees","DC"),("2ES","2 Ездри (4 Ездри)","2 Esdras","DC"),
]
ID = {b[0]: i + 1 for i, b in enumerate(BOOKS)}

# Порядок показу в застосунку: другоканонічні книги всередині Старого Завіту
# (за порядком Септуагінти, як у виданні Ральфса). id книги не змінюється.
DISPLAY_ORDER = [
 "GEN","EXO","LEV","NUM","DEU","JOS","JDG","RUT","1SA","2SA","1KI","2KI","1CH","2CH",
 "1ES","EZR","NEH","EST","JDT","TOB","1MA","2MA","3MA",
 "PSA","JOB","PRO","ECC","SNG","WIS","SIR",
 "HOS","JOL","AMO","OBA","JON","MIC","NAM","HAB","ZEP","HAG","ZEC","MAL",
 "ISA","JER","BAR","LAM","LJE","EZK","DAN","2ES",
 "MAT","MRK","LUK","JHN","ACT","ROM","1CO","2CO","GAL","EPH","PHP","COL","1TH","2TH",
 "1TI","2TI","TIT","PHM","HEB","JAS","1PE","2PE","1JN","2JN","3JN","JUD","REV",
]
assert sorted(DISPLAY_ORDER) == sorted(b[0] for b in BOOKS), "DISPLAY_ORDER має містити всі книги"
SORT = {code: i + 1 for i, code in enumerate(DISPLAY_ORDER)}
