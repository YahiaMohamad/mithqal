import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// One opportunity: what to do, when, and the narration about its reward.
class Forsa {
  const Forsa(
    this.section,
    this.title,
    this.when,
    this.text,
    this.source,
    this.number,
    this.grade,
  );

  final String section, title, when, text, source, number, grade;

  String get id => '$section|$title';
  String get reference => '$source $number · $grade';
  String get shareText => '$title\n\n«$text»\n$reference\n\nمن تطبيق مِثقال';

  static List<Forsa> parse(String raw) => [
    for (final j in json.decode(raw) as List)
      Forsa(
        j['section'],
        j['title'],
        j['when'],
        j['text'],
        j['source'],
        j['number'],
        j['grade'],
      ),
  ];

  static Future<List<Forsa>> load() async =>
      parse(await rootBundle.loadString('assets/data/furas.json'));
}

/// What suits this hour and weekday, most fitting first.
List<String> titlesFor(DateTime now, {DateTime? fajr, DateTime? asr}) {
  // A sunnah prayed between the adhan and the iqama shows only then.
  bool justAfter(DateTime? adhan) =>
      adhan != null &&
      !now.isBefore(adhan) &&
      now.isBefore(adhan.add(const Duration(minutes: 30)));
  final h = now.hour;
  // Before 3am still belongs to the evening before.
  final weekday = h < 3
      ? now.subtract(const Duration(days: 1)).weekday
      : now.weekday;
  final evening = h >= 17 || h < 3;
  return [
    if (h >= 3 && h < 12) 'أذكار الصباح',
    if (h >= 15 && h < 21) 'أذكار المساء',
    if (justAfter(asr)) 'أربع قبل العصر',
    if (justAfter(fajr)) 'ركعتا الفجر',
    if (weekday == DateTime.friday && h >= 3 && h < 13) 'بكّر للجمعة',
    if (weekday == DateTime.friday) 'الصلاة على النبي ﷺ',
    if (weekday == DateTime.friday && h >= 3 && h < 17) 'سورة الكهف يوم الجمعة',
    if (evening &&
        (weekday == DateTime.sunday || weekday == DateTime.wednesday))
      'صيام الاثنين والخميس',
    if (h >= 3 && h < 7) ...[
      'أول ما تصحى',
      'الفجر والعشاء في جماعة',
      'الجلوس بعد الفجر',
      'سيد الاستغفار',
    ] else if (h >= 7 && h < 12) ...[
      'صلاة الضحى',
      'جدّد نيتك',
      'التهليل ١٠٠',
      'سبحان الله وبحمده ١٠٠',
    ] else if (h >= 12 && h < 17) ...[
      'السنن الرواتب',
      'كلمتان خفيفتان',
      'ابتسم',
    ] else if (h >= 17 && h < 21) ...[
      'المعوذات الصبح والمغرب',
      'بسم الله الذي لا يضر',
      'سيد الاستغفار',
      'صلة الرحم',
    ] else ...[
      'الوتر',
      'نام على وضوء',
      'آخر آيتين من البقرة',
      'آية الكرسي',
    ],
  ];
}

/// The opportunities for now: those not yet done come first.
List<Forsa> pickNow(
  List<Forsa> all,
  DateTime now,
  Set<String> done, {
  DateTime? fajr,
  DateTime? asr,
}) {
  final picked = [
    for (final t in titlesFor(now, fajr: fajr, asr: asr))
      // The first match: «آية الكرسي» by night is the bedtime one.
      all.firstWhere((f) => f.title == t),
  ];
  return [
    ...picked.where((f) => !done.contains(f.id)),
    ...picked.where((f) => done.contains(f.id)),
  ];
}

/// «داخل على إيه؟»: a situation and the titles that serve it.
const situations = <(String, String, List<String>)>[
  ('خارج من البيت', 'ذكر ونية', ['خارج من البيت', 'جدّد نيتك', 'أفشِ السلام']),
  ('داخل البيت', 'ذكر', ['داخل البيت', 'أفشِ السلام']),
  (
    'رايح المسجد',
    'المشي والدخول',
    ['امشي للمسجد', 'داخل وخارج المسجد', 'بعد الأذان', 'بدّر وخد الصف الأول'],
  ),
  ('توضّيت', 'دعاء بعد الوضوء', ['بعد الوضوء', 'السواك']),
  ('داخل السوق', 'سماحة في البيع', ['السوق والبيع والشرا']),
  ('نازل الشغل', 'جدّد نيتك', ['جدّد نيتك', 'نفقة البيت', 'ابتسم']),
  ('باكل', 'الحمد بعدها', ['الحمد بعد الأكل']),
  ('داخل الحمام', 'ذكر الدخول', ['داخل الحمام']),
  (
    'هنام',
    'وتر ووضوء',
    [
      'الوتر',
      'نام على وضوء',
      'آية الكرسي',
      'آخر آيتين من البقرة',
      'قلقت من النوم',
    ],
  ),
  ('متضايق', 'دعاء الكرب', ['دعاء الكرب', 'سيد الاستغفار']),
  ('حد تعبان', 'زيارة ومواساة', ['زيارة مريض', 'فرّج عن حد']),
  ('فرح', 'التهنئة', ['مبروك الجواز']),
];
