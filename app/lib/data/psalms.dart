// номер псалма з масоретської нумерації (огієнко, хоменко) в нумерацію септуагінти (турконяк). в них псалми зсунуті на один
/// Нумерація псалмів: масоретська (Огієнко, Хоменко) і Септуагінта (Турконяк).
/// Відповідність на рівні глав (для розбіжних місць — найближча глава).
///
///   MT 1–8      = LXX 1–8
///   MT 9–10     = LXX 9
///   MT 11–113   = LXX 10–112
///   MT 114–115  = LXX 113
///   MT 116      = LXX 114–115
///   MT 117–146  = LXX 116–145
///   MT 147      = LXX 146–147
///   MT 148–150  = LXX 148–150   (LXX 151 — додатковий)
int mtToLxx(int mt) {
  if (mt <= 8) return mt;
  if (mt <= 10) return 9;
  if (mt <= 113) return mt - 1;
  if (mt <= 115) return 113;
  if (mt == 116) return 114;
  if (mt <= 146) return mt - 1;
  if (mt == 147) return 146;
  return mt;
}

// навпаки: з септуагінти в масоретську
int lxxToMt(int lxx) {
  if (lxx <= 8) return lxx;
  if (lxx == 9) return 9;
  if (lxx <= 112) return lxx + 1;
  if (lxx == 113) return 114;
  if (lxx <= 115) return 116;
  if (lxx <= 145) return lxx + 1;
  if (lxx <= 147) return 147;
  if (lxx == 151) return 150;
  return lxx;
}

// назви двох нумерацій, вони ж лежать в полі versification перекладу
const kMasoretic = 'masoretic';
const kLxx = 'lxx';
const kPsalmsUsfm = 'PSA';

// міняє номер глави тільки для псалмів і тільки якщо нумерації різні. для інших книг повертає як було. тому посилання на псалом з json можна показати в будь-якому перекладі
/// Номер глави книги [usfm] у нумерації перекладу з versification [to],
/// якщо вихідний номер [chapter] заданий у нумерації [from].
int convertChapter(String usfm, int chapter, String from, String to) {
  if (usfm != kPsalmsUsfm || from == to) return chapter;
  return to == kLxx ? mtToLxx(chapter) : lxxToMt(chapter);
}

// ---------- вірші всередині псалма ----------
// у шести місцях нумерація віршів зсунута не лише між главами, а й усередині них: один псалом MT = частина псалма LXX або навпаки.
// тому окремо від номера глави потрібна відповідність на рівні віршів. межі звірено з texts.db (кількість віршів у кожному перекладі).
class _Seg {
  const _Seg(this.mtCh, this.mtFrom, this.mtTo, this.lxxCh, this.lxxFrom);
  final int mtCh; // глава в масоретській нумерації
  final int mtFrom; // перший вірш відрізка (MT)
  final int mtTo; // останній вірш відрізка (MT)
  final int lxxCh; // глава в Септуагінті
  final int lxxFrom; // вірш Септуагінти, що відповідає mtFrom
  int get lxxTo => lxxFrom + (mtTo - mtFrom);
}

const _segs = [
  _Seg(9, 1, 21, 9, 1), //     MT 9      = LXX 9:1-21
  _Seg(10, 1, 18, 9, 22), //   MT 10     = LXX 9:22-39
  _Seg(114, 1, 8, 113, 1), //  MT 114    = LXX 113:1-8
  _Seg(115, 1, 18, 113, 9), // MT 115    = LXX 113:9-26
  _Seg(116, 1, 9, 114, 1), //  MT 116:1-9   = LXX 114
  _Seg(116, 10, 19, 115, 1), // MT 116:10-19 = LXX 115
  _Seg(147, 1, 11, 146, 1), // MT 147:1-11  = LXX 146
  _Seg(147, 12, 20, 147, 1), // MT 147:12-20 = LXX 147
];

/// Чи є для глави [chapter] (у нумерації [from]) зсув віршів, тобто чи не збігаються
/// вірші другого перекладу за номером. Для решти псалмів вірші мають однакові номери.
bool hasVerseShift(String usfm, int chapter, String from, String to) {
  if (usfm != kPsalmsUsfm || from == to) return false;
  return _segs.any((s) => (from == kMasoretic ? s.mtCh : s.lxxCh) == chapter);
}

/// Переводить пару (глава, вірш) з нумерації [from] у нумерацію [to].
/// Для псалмів із таблиці відрізків міняє і главу, і вірш; для решти псалмів
/// міняє лише главу (як [convertChapter]), а вірш лишає. Для інших книг повертає як було.
(int, int) convertVerse(String usfm, int chapter, int verse, String from, String to) {
  if (usfm != kPsalmsUsfm || from == to) return (chapter, verse);
  for (final s in _segs) {
    if (from == kMasoretic) {
      if (s.mtCh == chapter && verse >= s.mtFrom && verse <= s.mtTo) {
        return (s.lxxCh, s.lxxFrom + verse - s.mtFrom);
      }
    } else {
      if (s.lxxCh == chapter && verse >= s.lxxFrom && verse <= s.lxxTo) {
        return (s.mtCh, s.mtFrom + verse - s.lxxFrom);
      }
    }
  }
  return (convertChapter(usfm, chapter, from, to), verse);
}
