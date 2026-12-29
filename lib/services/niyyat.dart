import 'store.dart';

/// An intention for work, with what it rests on. Wording approved by Yahia
/// (project doc claude/mithqal-niyyat.md).
class Niyya {
  const Niyya(this.text, this.hadith, this.reference);

  final String text, hadith, reference;
}

/// Shown to everyone, whatever the job.
const generalNiyyat = [
  Niyya(
    'أصرف على أهل بيتي وأحتسبها',
    'إِذَا أَنْفَقَ الرَّجُلُ عَلَى أَهْلِهِ يَحْتَسِبُهَا فَهُوَ لَهُ صَدَقَةٌ',
    'البخاري 55',
  ),
  Niyya(
    'أبرّ أبويا وأمي، وأكفي ولادي، وأعفّ نفسي',
    'إن كان خرج يسعى على ولده صغارًا فهو في سبيل الله، وإن كان خرج يسعى على أبوين شيخين كبيرين فهو في سبيل الله، وإن كان خرج يسعى على نفسه يعفها فهو في سبيل الله',
    'الطبراني، ورجاله رجال الصحيح',
  ),
  Niyya(
    'آكل من عمل إيدي',
    'مَا أَكَلَ أَحَدٌ طَعَامًا قَطُّ خَيْرًا مِنْ أَنْ يَأْكُلَ مِنْ عَمَلِ يَدِهِ',
    'البخاري 2072',
  ),
  Niyya(
    'أساعد إخواتي يتعلموا، ويمكن أُرزق بسببهم',
    'لَعَلَّكَ تُرْزَقُ بِهِ',
    'الترمذي 2345',
  ),
  Niyya(
    'أقضي حاجة الناس، فيقضي ربنا حاجتي',
    'وَمَنْ كَانَ فِي حَاجَةِ أَخِيهِ كَانَ اللَّهُ فِي حَاجَتِهِ',
    'البخاري 2442',
  ),
];

/// (key, chip label, its intention). Anyone else simply picks nothing.
const jobNiyyat = [
  (
    'medical',
    'طب وتمريض وصيدلة',
    Niyya(
      'أفرّج كربة مريض',
      'مَنْ نَفَّسَ عَنْ مُؤْمِنٍ كُرْبَةً مِنْ كُرَبِ الدُّنْيَا نَفَّسَ اللَّهُ عَنْهُ كُرْبَةً مِنْ كُرَبِ يَوْمِ الْقِيَامَةِ',
      'مسلم 2699',
    ),
  ),
  (
    'teacher',
    'تدريس',
    Niyya(
      'أعلّم الناس الخير',
      'إن الله وملائكته وأهل السموات والأرضين حتى النملة في جحرها وحتى الحوت ليصلون على معلم الناس الخير',
      'الترمذي 2685',
    ),
  ),
  (
    'trade',
    'تجارة وبيع',
    Niyya(
      'أبقى سمح في البيع والشرا',
      'رَحِمَ اللَّهُ رَجُلاً سَمْحًا إِذَا بَاعَ، وَإِذَا اشْتَرَى، وَإِذَا اقْتَضَى',
      'البخاري 2076',
    ),
  ),
  (
    'farming',
    'زراعة',
    Niyya(
      'كل أكلة من زرعي تبقى ليا صدقة',
      'مَا مِنْ مُسْلِمٍ يَغْرِسُ غَرْسًا، أَوْ يَزْرَعُ زَرْعًا، فَيَأْكُلُ مِنْهُ طَيْرٌ أَوْ إِنْسَانٌ أَوْ بَهِيمَةٌ، إِلاَّ كَانَ لَهُ بِهِ صَدَقَةٌ',
      'البخاري 2320',
    ),
  ),
  (
    'student',
    'طالب',
    Niyya(
      'أمشي في طريق العلم',
      'وَمَنْ سَلَكَ طَرِيقًا يَلْتَمِسُ فِيهِ عِلْمًا سَهَّلَ اللَّهُ لَهُ بِهِ طَرِيقًا إِلَى الْجَنَّةِ',
      'مسلم 2699',
    ),
  ),
  (
    'home',
    'ست بيت',
    Niyya(
      'أطعم أهل بيتي وأحتسب',
      'إِذَا أَنْفَقَتِ الْمَرْأَةُ مِنْ طَعَامِ بَيْتِهَا غَيْرَ مُفْسِدَةٍ كَانَ لَهَا أَجْرُهَا بِمَا أَنْفَقَتْ',
      'البخاري 1425',
    ),
  ),
];

Niyya? niyyaOfJob(String? key) {
  for (final (k, _, n) in jobNiyyat) {
    if (k == key) return n;
  }
  return null;
}

/// A different one each day; with a job picked, every other day is its own.
Niyya todayNiyya(String? job) {
  final day = dayOf().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  final own = niyyaOfJob(job);
  if (own == null) return generalNiyyat[day % generalNiyyat.length];
  return day.isEven ? own : generalNiyyat[(day ~/ 2) % generalNiyyat.length];
}
