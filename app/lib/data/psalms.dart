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
